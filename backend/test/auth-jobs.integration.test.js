// HTTP routes + bcrypt/JWT + real PostgreSQL SQL in isolated PGlite memory.
// Only the pg transport is replaced. No Supabase/Render credentials or data are used.
process.env.JWT_SECRET = 'integration-test-private-secret-over-32-characters';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { createServer } = require('node:http');
const { PGlite } = require('@electric-sql/pglite');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { pool } = require('../src/db');
const app = require('../src/app');
const db = new PGlite();
let server, baseUrl, admin, employer, student, otherEmployer, employerId, categoryId, jobId;
const query = async (sql, params = []) => {
  const result = await db.query(sql, params);
  return { ...result, rowCount: /^\s*(SELECT|WITH)\b/i.test(sql) ? result.rows.length : (result.affectedRows ?? result.rows.length) };
};
pool.query = query;
pool.connect = async () => ({ query, release() {} });
async function request(method, endpoint, body, token) {
  const response = await fetch(baseUrl + endpoint, {
    method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
  return { status: response.status, data: await response.json() };
}
const registration = (email, role) => ({ email, role, password: 'TestPassword!123', fullName: 'Tài khoản kiểm thử' });
async function login(email) {
  const result = await request('POST', '/api/auth/login', { email, password: 'TestPassword!123' });
  assert.equal(result.status, 200, JSON.stringify(result.data));
  return result.data.token;
}
test.before(async () => {
  await db.exec(await fs.readFile(path.join(__dirname, '../database/api-v1/schema.sql'), 'utf8'));
  const hash = await bcrypt.hash('TestPassword!123', 12);
  await query("INSERT INTO nguoi_dung(email,mat_khau_hash,ho_ten,vai_tro) VALUES ($1,$2,$3,'QUAN_TRI')",
    ['admin@example.test', hash, 'Quản trị kiểm thử']);
  server = createServer(app);
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});
test.after(async () => {
  if (server) await new Promise(resolve => server.close(resolve));
  await db.close(); await pool.end();
});

test('T002 readiness verifies the application users table', async () => {
  assert.deepEqual(await request('GET', '/ready'), { status: 200, data: { status: 'ready', database: 'ok' } });
});
test('T002 registration creates student and employer profiles atomically', async () => {
  for (const [email, role] of [['student@example.test','SINH_VIEN'], ['employer@example.test','NHA_TUYEN_DUNG'], ['other@example.test','NHA_TUYEN_DUNG']]) {
    const result = await request('POST', '/api/auth/register', registration(email, role));
    assert.equal(result.status, 201, JSON.stringify(result.data));
    assert.equal(result.data.user.role, role);
    assert.equal(result.data.user.mat_khau_hash, undefined);
  }
  assert.equal((await query('SELECT * FROM ho_so_sinh_vien')).rowCount, 1);
  assert.equal((await query('SELECT * FROM nha_tuyen_dung')).rowCount, 2);
});
test('T002 stored password is bcrypt hashed and login normalizes email', async () => {
  const user = (await query("SELECT * FROM nguoi_dung WHERE email='student@example.test'")).rows[0];
  assert.notEqual(user.mat_khau_hash, 'TestPassword!123');
  assert.equal(await bcrypt.compare('TestPassword!123', user.mat_khau_hash), true);
  student = await login('  STUDENT@example.test  ');
  employer = await login('employer@example.test'); otherEmployer = await login('other@example.test');
  admin = await login('admin@example.test');
  assert.equal(jwt.verify(student, process.env.JWT_SECRET).vaiTro, 'SINH_VIEN');
});
test('T002 duplicate email returns 409 and leaves no extra profile', async () => {
  assert.equal((await request('POST', '/api/auth/register', registration(' STUDENT@example.test ', 'SINH_VIEN'))).status, 409);
  assert.equal((await query('SELECT * FROM ho_so_sinh_vien')).rowCount, 1);
});
test('T002 public registration cannot create administrators', async () => {
  assert.equal((await request('POST', '/api/auth/register', registration('intruder@example.test', 'QUAN_TRI'))).status, 400);
});
test('T002 bcrypt input over 72 UTF-8 bytes is rejected', async () => {
  assert.equal((await request('POST', '/api/auth/register', { ...registration('long@example.test','SINH_VIEN'), password: 'ệ'.repeat(25) })).status, 400);
});
test('T002 invalid login payload returns 400 and wrong password returns 401', async () => {
  assert.equal((await request('POST', '/api/auth/login', {})).status, 400);
  assert.equal((await request('POST', '/api/auth/login', { email: 'student@example.test', password: 'incorrect' })).status, 401);
});
test('T002 /me returns only public user data', async () => {
  const result = await request('GET', '/api/auth/me', undefined, student);
  assert.equal(result.status, 200);
  assert.deepEqual(Object.keys(result.data.user).sort(), ['email','fullName','id','role']);
});
test('T002 missing expired and wrongly signed JWTs are rejected', async () => {
  for (const token of [undefined, jwt.sign({id:2,vaiTro:'SINH_VIEN'},process.env.JWT_SECRET,{expiresIn:-1}), jwt.sign({id:2},'different-secret')]) {
    assert.equal((await request('GET', '/api/auth/me', undefined, token)).status, 401);
  }
});
test('T010 student cannot create categories or use admin review', async () => {
  assert.equal((await request('POST', '/api/admin/categories', { name:'Phục vụ' }, student)).status, 403);
  assert.equal((await request('PATCH', '/api/admin/employers/1/review', { decision:'APPROVE' }, student)).status, 403);
});
test('T010 admin creates categories from real SQL data', async () => {
  const result = await request('POST', '/api/admin/categories', { name:'Phục vụ' }, admin);
  assert.equal(result.status, 201); categoryId = result.data.id;
  const listed = await request('GET', '/api/jobs/categories');
  assert.deepEqual(listed.data, [{ id:categoryId, name:'Phục vụ' }]);
});
test('T010 employer completes profile and unverified employer cannot post jobs', async () => {
  const profile = { companyName:'Doanh nghiệp thử nghiệm',taxCode:'TEST0001',address:'TP HCM',licenseUrl:'https://example.test/license.png',contactName:'Người liên hệ' };
  assert.equal((await request('PATCH', '/api/employer/profile', profile, employer)).status, 200);
  const created = await request('POST', '/api/jobs', jobPayload(), employer);
  assert.equal(created.status, 403);
  const listed = await request('GET', '/api/admin/employers', undefined, admin);
  employerId = listed.data.employers.find(x => x.taxCode === 'TEST0001').id;
});
function jobPayload() {
  return { categoryId,title:'Việc phục vụ',description:'Công việc phục vụ bán thời gian',location:'TP HCM',latitude:10.77,longitude:106.69,hourlyWage:30000,headcount:2 };
}
test('T010 rejection requires a reason and persists employer review reason', async () => {
  assert.equal((await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision:'REJECT' }, admin)).status, 400);
  assert.equal((await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision:'REJECT',reason:'Thiếu giấy phép hợp lệ' }, admin)).status, 200);
  assert.equal((await query('SELECT ly_do_tu_choi FROM nha_tuyen_dung WHERE id=$1',[employerId])).rows[0].ly_do_tu_choi, 'Thiếu giấy phép hợp lệ');
  const profile = await request('GET', '/api/employer/profile', undefined, employer);
  assert.equal(profile.data.rejectionReason, 'Thiếu giấy phép hợp lệ');
});
test('T010 approved employer creates pending job hidden from public list', async () => {
  assert.equal((await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision:'APPROVE' }, admin)).status, 200);
  const created = await request('POST', '/api/jobs', jobPayload(), employer);
  assert.equal(created.status, 201, JSON.stringify(created.data)); jobId=created.data.id;
  assert.equal(created.data.status, 'CHO_DUYET');
  assert.deepEqual((await request('GET','/api/jobs')).data, []);
});
test('T010 employer list is scoped to its owner', async () => {
  assert.equal((await request('GET','/api/jobs/employer/mine',undefined,employer)).data.length, 1);
  assert.deepEqual((await request('GET','/api/jobs/employer/mine',undefined,otherEmployer)).data, []);
});
test('T010 rejected job has a reason and remains private', async () => {
  assert.equal((await request('PATCH',`/api/admin/jobs/${jobId}/review`,{decision:'REJECT'},admin)).status, 400);
  const result = await request('PATCH',`/api/admin/jobs/${jobId}/review`,{decision:'REJECT',reason:'Cần bổ sung mô tả'},admin);
  assert.equal(result.status, 200);
  const mine = await request('GET','/api/jobs/employer/mine',undefined,employer);
  assert.equal(mine.data[0].rejectionReason, 'Cần bổ sung mô tả');
  assert.equal((await request('GET',`/api/jobs/${jobId}`)).status, 404);
});
test('T010 approved job is visible publicly with current API fields', async () => {
  assert.equal((await request('PATCH',`/api/admin/jobs/${jobId}/review`,{decision:'APPROVE'},admin)).status, 200);
  const detail = await request('GET',`/api/jobs/${jobId}`);
  assert.equal(detail.status, 200); assert.equal(detail.data.company,'Doanh nghiệp thử nghiệm');
  assert.equal((await request('GET','/api/jobs?minWage=29000')).data.length, 1);
});
test('T010 malformed identifiers are reported as client errors', async () => {
  assert.equal((await request('GET','/api/jobs/not-a-number')).status, 400);
  assert.equal((await request('GET','/api/jobs?category=-1')).status, 400);
});
test('T009 blocking account invalidates its previously issued JWT', async () => {
  assert.equal((await request('PATCH',`/api/admin/employers/${employerId}/review`,{decision:'BLOCK',reason:'Kiểm thử khóa tài khoản'},admin)).status, 200);
  assert.equal((await request('GET','/api/employer/profile',undefined,employer)).status, 401);
  assert.equal((await request('POST','/api/auth/login',{email:'employer@example.test',password:'TestPassword!123'})).status, 401);
  assert.deepEqual((await request('GET','/api/jobs')).data, []);
  assert.equal((await request('GET',`/api/jobs/${jobId}`)).status, 404);
});
test('T009 readiness returns 503 without leaking connection details when DB fails', async () => {
  const original=pool.query;
  pool.query=async()=>{throw new Error('private connection details');};
  try { assert.deepEqual(await request('GET','/ready'),{status:503,data:{status:'not_ready',database:'unavailable'}}); }
  finally { pool.query=original; }
});
