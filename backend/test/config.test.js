const test = require('node:test');
const assert = require('node:assert/strict');
const { validateEnvironment } = require('../src/config');
const valid = { JWT_SECRET: 'a-private-test-secret-32-characters-long', DATABASE_URL: 'postgresql://local:local@localhost/app' };
test('runtime accepts a real connection URL and private JWT secret', () => {
  assert.deepEqual(validateEnvironment(valid), { port: 3000 });
});
test('runtime rejects missing or public example JWT secrets', () => {
  for (const secret of ['', 'short', 'nhomBaKhi_DeTai25_SecretKey_INT4211_HK261_2026']) {
    assert.throws(() => validateEnvironment({ ...valid, JWT_SECRET: secret }), /JWT_SECRET/);
  }
});
test('runtime rejects missing, non-PostgreSQL and placeholder DB URLs without echoing them', () => {
  for (const url of ['', 'https://user:private@example.test', 'postgresql://user:YOUR_DB_PASSWORD@localhost/app']) {
    assert.throws(() => validateEnvironment({ ...valid, DATABASE_URL: url }), /DATABASE_URL/);
  }
});
test('runtime rejects invalid ports', () => {
  for (const port of ['0', '70000', 'abc', '1.2']) {
    assert.throws(() => validateEnvironment({ ...valid, PORT: port }), /PORT/);
  }
});

test('Production connections require database certificate verification even with conflicting URL options',async()=>{
  const {connectionOptions,pool}=require('../src/db');
  const options=connectionOptions({NODE_ENV:'production',DATABASE_URL:valid.DATABASE_URL+'?sslmode=require'});
  assert.equal(options.ssl.rejectUnauthorized,true);
  assert.doesNotMatch(options.connectionString,/sslmode/);
  await pool.end();
});

test('Email is optional only in classroom auto mode or if explicitly disabled', () => {
  const env = { ...valid, APP_ENV: 'production', NODE_ENV: 'production' };
  assert.throws(() => validateEnvironment(env), /RESEND_API_KEY/);
  assert.throws(() => validateEnvironment({ ...env, PASSWORD_RECOVERY: 'typo' }), /PASSWORD_RECOVERY/);
  const classroom = { ...env, PASSWORD_RECOVERY: 'disabled' };
  assert.equal(validateEnvironment(classroom).port, 3000);
  assert.throws(() => validateEnvironment({ ...classroom, CORS_ORIGIN: 'https://a.test, *' }), /CORS_ORIGIN/);
  const mail = { ...env, PASSWORD_RECOVERY: 'email', RESEND_API_KEY: 'test', MAIL_FROM: 'no-reply@example.test',
    SUPPORT_EMAIL: 'support@example.test' };
  assert.equal(validateEnvironment(mail).port, 3000);
  const { recoveryEnabled } = require('../src/config');
  const automatic = { ...env, PASSWORD_RECOVERY: 'auto' };
  assert.equal(validateEnvironment(automatic).port, 3000);
  assert.equal(recoveryEnabled(automatic), false);
  assert.throws(() => validateEnvironment({ ...automatic, MAIL_FROM: 'test@example.test' }), /RESEND_API_KEY/);
  assert.equal(recoveryEnabled({ ...mail, PASSWORD_RECOVERY: 'auto' }), true);
  assert.equal(recoveryEnabled(mail), true);
  assert.equal(recoveryEnabled({ ...mail, PASSWORD_RECOVERY: 'disabled' }), false);
});
