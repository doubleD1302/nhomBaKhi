const { randomUUID, createHmac } = require('node:crypto');

function validScript(env) {
  return /^https:\/\/script\.google\.com\/macros\/s\/[A-Za-z0-9_-]+\/exec$/.test(env.APPS_SCRIPT_URL || '') &&
    /^[a-f0-9]{64}$/.test(env.APPS_SCRIPT_SECRET || '');
}

async function sendGoogleCode(email, code, env = process.env) {
  if (!validScript(env)) throw Error('Invalid Google mail configuration');
  const id = randomUUID();
  const time = Date.now();
  const payload = ['hakijob-reset-v1', time, id, email, code].join('\n');
  const signature = createHmac('sha256', env.APPS_SCRIPT_SECRET).update(payload).digest('hex');
  const signal = AbortSignal.timeout(25000);
  let response = await fetch(env.APPS_SCRIPT_URL, {
    signal, method: 'POST', redirect: 'manual',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ id, time, email, code, signature }),
  });
  // Apps Script ContentService returns a one-time URL. Fetch only its result,
  // never forward the email address or code to the redirect destination.
  if (response.status === 302 || response.status === 303) {
    const next = new URL(response.headers.get('location'));
    if (next.origin !== 'https://script.googleusercontent.com' || next.username || next.password) {
      throw Error('Unexpected Google mail redirect');
    }
    response = await fetch(next, { signal, method: 'GET', redirect: 'error' });
  }
  if (!response.ok || (await response.json())?.ok !== true) throw Error('Google mail delivery failed');
}

module.exports = { validScript, sendGoogleCode };
