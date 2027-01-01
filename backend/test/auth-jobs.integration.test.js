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
  await require('../src/environment').bindDatabase({query});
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
  const previous = process.env.RENDER_GIT_COMMIT;
  const expected = { status: 'ready', database: 'ok', environment: 'demo', version: require('../package.json').version, passwordRecovery: true };
  try {
    for (const commit of ['', 'invalid', 'a'.repeat(40)]) {
      process.env.RENDER_GIT_COMMIT = commit;
      const data = commit.length === 40 ? { ...expected, commit } : expected;
      assert.deepEqual(await request('GET', '/ready'), { status: 200, data });
    }
  } finally {
    if (previous === undefined) delete process.env.RENDER_GIT_COMMIT;
    else process.env.RENDER_GIT_COMMIT = previous;
  }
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
test('An empty registration cannot receive a verified employer badge', async () => {
  const list = await request('GET', '/api/admin/employers', undefined, admin);
  const id = list.data.employers[0].id;
  const review = await request('PATCH', `/api/admin/employers/${id}/review`, { decision: 'APPROVE' }, admin);
  assert.equal(review.status, 400);
  assert.equal((await query('SELECT da_xac_minh FROM nha_tuyen_dung WHERE id=$1', [id])).rows[0].da_xac_minh, false);
});
test('T010 employer completes profile and unverified employer cannot post jobs', async () => {
  const profile = { companyName:'Doanh nghiệp thử nghiệm',taxCode:'TEST0001',address:'TP HCM',licenseUrl:'https://example.test/license.png',contactName:'Người liên hệ' };
  assert.equal((await request('PATCH', '/api/employer/profile', profile, employer)).status, 200);
  const created = await request('POST', '/api/jobs', jobPayload(), employer);
  assert.equal(created.status, 403);
  const listed = await request('GET', '/api/admin/employers', undefined, admin);
  employerId = listed.data.employers.find(x => x.taxCode === 'TEST0001').id;
});
const tomorrow = new Date(Date.now() + 31 * 3600000).toISOString().slice(0, 10);
const shift = { workDate:tomorrow, startTime:'08:00', endTime:'12:00', neededWorkers:2 };
function jobPayload() {
  return { acceptTerms:true,shifts:[shift],categoryId,title:'Việc phục vụ',description:'Công việc phục vụ bán thời gian',location:'TP HCM',latitude:10.77,longitude:106.69,hourlyWage:30000,headcount:2 };
}
test('Employer profile rejects incomplete HTTPS links and malformed contacts', async () => {
  const profile = {companyName:'HR',taxCode:'TEST0001',address:'HCM',contactName:'HR',licenseUrl:'https://example.test/license'};
  for (const invalid of [{licenseUrl:'https://'}, {licenseUrl:'https://me:secret@example.test/'}, {phone:'12'}]) {
    assert.equal((await request('PATCH','/api/employer/profile',{...profile,...invalid},employer)).status,400);
  }
});
test('T010 rejection requires a reason and persists employer review reason', async () => {
  assert.equal((await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision:'REJECT' }, admin)).status, 400);
  assert.equal((await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision:'REJECT',reason:'Thiếu giấy phép hợp lệ' }, admin)).status, 200);
  assert.equal((await query('SELECT ly_do_tu_choi FROM nha_tuyen_dung WHERE id=$1',[employerId])).rows[0].ly_do_tu_choi, 'Thiếu giấy phép hợp lệ');
  const profile = await request('GET', '/api/employer/profile', undefined, employer);
  assert.equal(profile.data.rejectionReason, 'Thiếu giấy phép hợp lệ');
});
test('T010 approved employer creates pending job hidden from public list', async () => {
  assert.equal((await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision:'APPROVE' }, admin)).status, 200);
  for (const invalid of [{latitude:null},{longitude:''},{latitude:91},{hourlyWage:2147483648},{headcount:0},{longitude:true},
      {shifts:undefined},{shifts:[]},{shifts:[shift,shift]},{shifts:[{...shift,endTime:'07:00'}]},{shifts:[{...shift,workDate:'2020-01-01'}]}]) {
    assert.equal((await request('POST','/api/jobs',{...jobPayload(),...invalid},employer)).status,400);
  }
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
test('Employer must accept terms and admin can flag then clear a job',async()=>{
  const other=await request('POST','/api/jobs',{...jobPayload(),acceptTerms:false},employer);
  assert.equal(other.status,400);
  const path='/api/admin/jobs/'+jobId+'/flag';
  assert.equal((await request('PATCH',path,{reason:'Cần kiểm tra'},employer)).status,403);
  assert.equal((await request('PATCH',path,{reason:'Cần kiểm tra'},admin)).data.flagReason,'Cần kiểm tra');
  assert.equal((await request('PATCH',path,{reason:null},admin)).data.flagReason,null);
});
test('A block excludes company from discovery for one student only',async()=>{
  assert.equal((await request('POST','/api/students/blocked',{jobId},student)).status,200);
  assert.equal((await request('GET','/api/students/blocked',undefined,student)).data.length,1);
  assert.deepEqual((await request('GET','/api/jobs',undefined,student)).data,[]);
  assert.equal((await request('GET','/api/jobs/'+jobId,undefined,student)).status,404);
  assert.equal((await request('GET','/api/jobs')).data.length,1);
  assert.equal((await request('POST','/api/students/applications',{jobId,shiftIds:[]},student)).status,404);
  const unblocked=await fetch(baseUrl+'/api/students/blocked/'+employerId,{method:'DELETE',headers:{Authorization:'Bearer '+student}});
  assert.equal(unblocked.status,204);
  assert.equal((await request('GET','/api/jobs',undefined,student)).data.length,1);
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

test('Policy pages are public and available without an account',async()=>{
  for(const path of ['/privacy','/terms','/delete-account']){
    const response=await fetch(baseUrl+path);
    assert.equal(response.status,200);
    assert.match(await response.text(),/HakiJob/);
  }
});
test('Reset is one-time and ends existing sessions',async()=>{
  const email='student@example.test';
  const accounts=require('../src/accounts');
  let code;
  await accounts.issueCode(email,async (target,value)=>{assert.equal(target,email);code=value;});
  assert.match(code,/^\d{8}$/);
  const reset=otp=>request('POST','/api/auth/reset-password',{email,code:otp,password:'AfterReset!456'});
  assert.equal((await reset('00000000')).status,400);
  assert.equal((await reset(code)).status,200);
  assert.equal((await reset(code)).status,400);
  assert.equal((await request('GET','/api/auth/me',undefined,student)).status,401);
  assert.equal((await request('POST','/api/auth/login',{email,password:'AfterReset!456'})).status,200);
});
test('Deletion requires confirmation, removes employer data and invalidates login',async()=>{
  const email='other@example.test';
  const remove=confirm=>fetch(baseUrl+'/delete-account',{method:'POST',body:new URLSearchParams({email,password:'TestPassword!123',confirm})});
  assert.equal((await remove('no')).status,400);
  assert.equal((await remove('yes')).status,200);
  assert.equal((await request('GET','/api/auth/me',undefined,otherEmployer)).status,401);
  assert.equal((await query('SELECT id FROM nguoi_dung WHERE email=$1',[email])).rows.length,0);
});
test('The upgrades run twice and the environment binding survives',async()=>{
  for (const file of ['upgrade-1.2.sql','upgrade-1.3.sql']) {
    const script=await fs.readFile(path.join(__dirname,'../database/api-v1',file),'utf8');
    await db.exec(script);await db.exec(script);
  }
  await require('../src/environment').checkDatabase({query});
});

test('Disabled recovery blocks both routes without issuing OTPs, even when a mail key is present', async () => {
  const before = { PASSWORD_RECOVERY: process.env.PASSWORD_RECOVERY, RESEND_API_KEY: process.env.RESEND_API_KEY };
  try {
    process.env.PASSWORD_RECOVERY = 'disabled';
    process.env.RESEND_API_KEY = 'unused';
    assert.equal((await request('GET', '/ready')).data.passwordRecovery, false);
    for (const route of ['forgot-password', 'reset-password']) {
      const res = await request('POST', '/api/auth/' + route, {});
      assert.equal(res.status, 503);
    }
    const page = await (await fetch(baseUrl + '/privacy')).text();
    assert.doesNotMatch(page, /Resend/);
    assert.match(page, /chưa có chức năng khôi phục/);
  } finally {
    for (const [k, v] of Object.entries(before)) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
  }
});
