process.env.JWT_SECRET = 'test-secret-with-at-least-thirty-two-characters';
process.env.CORS_ORIGIN = '*';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createServer } = require('node:http');
const jwt = require('jsonwebtoken');
const app = require('../src/app');
const { pool } = require('../src/db');
pool.query = async () => ({ rows: [{ vai_tro: 'QUAN_TRI', trang_thai: 'HOAT_DONG' }] });

let server;
let baseUrl;

test.before(async () => {
  server = createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

test.after(async () => {
  await new Promise((resolve, reject) => server.close((error) => error ? reject(error) : resolve()));
  const { pool } = require('../src/db');
  await pool.end();
});

test('health endpoint is public and returns success', async () => {
  const response = await fetch(`${baseUrl}/health`);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { status: 'ok' });
});

test('configured wildcard CORS allows mobile/web development origins', async () => {
  const response = await fetch(`${baseUrl}/health`, { headers: { Origin: 'https://example.test' } });
  assert.equal(response.headers.get('access-control-allow-origin'), 'https://example.test');
});

test('student endpoints reject requests without a token', async () => {
  const response = await fetch(`${baseUrl}/api/students/profile`);
  assert.equal(response.status, 401);
});

test('student endpoints reject authenticated users with another role', async () => {
  const token = jwt.sign({ id: 1, vaiTro: 'QUAN_TRI' }, process.env.JWT_SECRET);
  const response = await fetch(`${baseUrl}/api/students/profile`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  assert.equal(response.status, 403);
});

test('responses are returned as indented pretty-printed JSON blocks', async () => {
  const healthRes = await fetch(`${baseUrl}/health`, {
    headers: { Accept: 'text/html,application/xhtml+xml,application/json' },
  });
  const rawText = await healthRes.text();
  assert.equal(healthRes.status, 200);
  assert.match(healthRes.headers.get('content-type') || '', /application\/json/);
  assert.equal(rawText, '{\n  "status": "ok"\n}');
});

test('root endpoint lists available API paths in pretty JSON', async () => {
  const res = await fetch(`${baseUrl}/`);
  const rawText = await res.text();
  assert.equal(res.status, 200);
  assert.match(res.headers.get('content-type') || '', /application\/json/);
  assert.match(rawText, /\n  "endpoints": \{\n/);
  const summary = JSON.parse(rawText);
  assert.equal(summary.status, 'online');
  assert.equal(summary.endpoints.health, '/health');
});
