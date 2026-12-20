const test = require('node:test');
const assert = require('node:assert/strict');
const { pool } = require('../src/db');
const { issueCode } = require('../src/accounts');
const { recoveryEnabled, validateEnvironment } = require('../src/config');

test('Resend delivery uses the configured sender, a single recipient and a private eight-digit code', async t => {
  // Fully isolated. Never contact Resend or Supabase in this test.
  const env = { APP_ENV: 'production', NODE_ENV: 'production', PASSWORD_RECOVERY: 'auto',
    JWT_SECRET: 'a-private-test-secret-32-characters-long', DATABASE_URL: 'postgresql://test@localhost/app',
    RESEND_API_KEY: 'mock', MAIL_FROM: 'HakiJob <noreply@mail.example.test>', SUPPORT_EMAIL: 'team@example.test' };
  assert.equal(validateEnvironment(env).port, 3000);
  assert.equal(recoveryEnabled(env), true);
  const previous = { ...process.env };
  Object.assign(process.env, env);
  t.after(() => {
    for (const key of Object.keys(env)) {
      if (previous[key] === undefined) delete process.env[key];
      else process.env[key] = previous[key];
    }
  });
  const recipient = 'student@example.test';
  let stored;
  t.mock.method(pool, 'query', async (_sql, params) => {
    stored = params;
    return { rows: [{ nguoi_dung_id: 7 }] };
  });
  const send = t.mock.method(globalThis, 'fetch', async () => ({ ok: true }));
  await issueCode(recipient);
  assert.equal(send.mock.callCount(), 1);
  const [url, options] = send.mock.calls[0].arguments;
  assert.equal(url, 'https://api.resend.com/emails');
  assert.equal(options.headers.Authorization, 'Bearer mock');
  assert.equal(options.redirect, 'error');
  const body = JSON.parse(options.body);
  assert.equal(body.from, env.MAIL_FROM);
  assert.deepEqual(body.to, [recipient]);
  assert.match(body.text, /\b\d{8}\b/);
  assert.equal(stored[0], recipient);
  assert.match(stored[1], /^[a-f0-9]{64}$/);
  send.mock.mockImplementation(async () => ({ ok: false }));
  await assert.rejects(issueCode(recipient), /Mail delivery failed/);
});
