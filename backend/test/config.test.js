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
