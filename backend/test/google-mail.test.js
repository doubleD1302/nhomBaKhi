const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const { randomBytes, createHmac } = require('node:crypto');
const { validateEnvironment, recoveryEnabled } = require('../src/config');
const { sendGoogleCode } = require('../src/google-mail');
const env = {
  NODE_ENV: 'production', APP_ENV: 'production', PASSWORD_RECOVERY: 'auto',
  JWT_SECRET: randomBytes(32).toString('hex'), DATABASE_URL: 'postgres://localhost/test',
  APPS_SCRIPT_URL: 'https://script.google.com/macros/s/example/exec',
  APPS_SCRIPT_SECRET: randomBytes(32).toString('hex'), SUPPORT_EMAIL: 'test@example.test',
};

function mockScript() {
  const messages = [];
  const properties = new Map([['APPS_SCRIPT_SECRET', env.APPS_SCRIPT_SECRET]]);
  const context = vm.createContext({
    MailApp: { getRemainingDailyQuota: () => 30, sendEmail: msg => messages.push(msg) },
    PropertiesService: { getScriptProperties: () => ({
      getProperty: name => properties.get(name), setProperty: (name, value) => properties.set(name, value),
    }) },
    Utilities: { Charset: { UTF_8: 'utf8' }, computeHmacSha256Signature: (body, key) =>
      Array.from(new Int8Array(createHmac('sha256', key).update(body).digest())) },
    ContentService: { MimeType: { JSON: 'json' }, createTextOutput: s => ({ setMimeType: () => JSON.parse(s) }) },
    LockService: { getScriptLock: () => ({ tryLock: () => true, releaseLock() {} }) },
  });
  const source = fs.readFileSync(path.join(__dirname, '../../tools/google-apps-script/Code.gs'), 'utf8');
  vm.runInContext(source, context);
  return { messages, properties, post: data => context.doPost({ postData: { contents: data } }) };
}

test('Apps Script configuration accepts only the deployed Google URL and a separate secret', () => {
  assert.equal(validateEnvironment(env).port, 3000);
  assert.ok(recoveryEnabled(env));
  for (const invalid of [
    { APPS_SCRIPT_URL: env.APPS_SCRIPT_URL.replace('/exec','/dev') },
    { APPS_SCRIPT_URL: 'https://example.test/exec' }, { APPS_SCRIPT_SECRET: '' },
    { SUPPORT_EMAIL: '' }, { APPS_SCRIPT_SECRET: env.JWT_SECRET }, { RESEND_API_KEY: 'unused' },
  ]) assert.throws(() => validateEnvironment({ ...env, ...invalid }));
});

test('Node issues one code via Code.gs and reads the reply without forwarding the OTP again', async t => {
  const script = mockScript();
  const { pool } = require('../src/db');
  const { issueCode } = require('../src/accounts');
  const old = { ...process.env };
  Object.assign(process.env, env);
  t.after(() => {
    for (const key of Object.keys(env)) {
      if (old[key] === undefined) delete process.env[key];
      else process.env[key] = old[key];
    }
  });
  t.mock.method(pool, 'query', async () => ({ rows: [{ nguoi_dung_id: 4 }] }));
  let body, result;
  const fetchMock = t.mock.method(globalThis, 'fetch', async (url, options) => {
    if (options.method === 'POST') {
      assert.equal(url, env.APPS_SCRIPT_URL);
      assert.equal(options.redirect, 'manual');
      body = options.body;
      assert.ok(!body.includes(env.APPS_SCRIPT_SECRET));
      result = script.post(body);
      return new Response(null, { status: 302, headers: { location: 'https://script.googleusercontent.com/result' } });
    }
    assert.equal(options.method, 'GET');
    assert.equal(options.body, undefined);
    return Response.json(result);
  });
  await issueCode('student@example.test');
  assert.equal(fetchMock.mock.callCount(), 2);
  assert.equal(script.messages.length, 1);
  assert.equal(script.messages[0].to, 'student@example.test');
  assert.match(script.messages[0].body, /\b\d{8}\b/);
  assert.equal(script.post(body).ok, false);
  assert.equal(script.post('{}').ok, false);
  assert.equal(script.messages.length, 1);
  assert.ok(!script.properties.get('RECENT_RESET_IDS').includes('student'));
});

test('A failed script response, expired deployment or login redirect is not mail delivery', async t => {
  const http = t.mock.method(globalThis, 'fetch', async () => Response.json({ ok: false }));
  const send = () => sendGoogleCode('student@example.test', '12345678', env);
  await assert.rejects(send(), /delivery failed/);
  http.mock.mockImplementation(async () => new Response(null, { status: 302,
    headers: { location: 'https://accounts.google.com/' } }));
  await assert.rejects(send(), /redirect/);
  assert.equal(http.mock.callCount(), 2);
});
