process.env.JWT_SECRET = 'timesheet-test-private-secret-over-32-characters';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { createServer } = require('node:http');
const { PGlite } = require('@electric-sql/pglite');
const { pool } = require('../src/db');
const app = require('../src/app');
const accounts = require('../src/accounts');
const { phanTich } = require('../src/timesheet');
const { seedLightDemo } = require('../scripts/seed-api-v1');

const db = new PGlite();
const query = async (sql, params = []) => {
  const result = await db.query(sql, params);
  return { ...result, rowCount: /^\s*(SELECT|WITH)\b/i.test(sql) ? result.rows.length : result.affectedRows };
};
pool.query = query;
pool.connect = async () => ({ query, release() {} });

let server, baseUrl, admin, employer, other, student, classmate;
async function request(method, endpoint, token, body) {
  const response = await fetch(baseUrl + endpoint, {
    method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
  return { status: response.status, data: await response.json() };
}
const login = async (email, password) => (await request('POST', '/api/auth/login', null, { email, password })).data.token;
const latest = async (token) => (await request('GET', '/api/notifications/unread', token)).data.latest;
const vnDay = (days) => new Date(Date.now() + 7 * 3600000 + days * 86400000).toISOString().slice(0, 10);
const shiftOn = async (days) => {
  const { rows: [shift] } = await query('SELECT id FROM ca_lam_viec WHERE ngay = $1 AND so_nguoi_da_nhan > 0', [vnDay(days)]);
  return shift.id;
};
const roster = async (shiftId, token = employer) => (await request('GET', `/api/employer/shifts/${shiftId}/attendance`, token)).data;
const types = (worker) => worker.violations.map((v) => v.type);

test.before(async () => {
  await db.exec(await fs.readFile(path.join(__dirname, '../database/api-v1/schema.sql'), 'utf8'));
  await seedLightDemo(query);
  // Ca "hôm qua" trong mẫu tính theo ngày của máy chủ, ở đây cố định theo giờ Việt Nam.
  server = createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
  admin = await login('admin@nhombakhi.edu.vn', 'Admin@123456');
  employer = await login('ntd@nhombakhi.edu.vn', 'Employer@123');
  student = await login('sinhvien@nhombakhi.edu.vn', 'Student@123');
  classmate = await login('sv2@nhombakhi.edu.vn', 'Student@123');
  await request('POST', '/api/auth/register', null, { email: 'other@example.test', password: 'Employer@123',
    fullName: 'Nơi khác', phone: '0900000009', role: 'NHA_TUYEN_DUNG', acceptTerms: true });
  other = await login('other@example.test', 'Employer@123');
});
test.after(async () => {
  await new Promise((resolve) => server.close(resolve));
  await db.close(); await pool.end();
});

test('BC01 quy tắc vi phạm và tiền công', () => {
  const at = (time) => new Date(`2026-12-31T${time}:00+07:00`);
  const row = { starts: at('08:00'), ends: at('12:00'), hourlyWage: 30000, vi_do: 10, kinh_do: 106, vi_do_in: 10, kinh_do_in: 106 };
  const xem = (them, luc) => { const c = phanTich({ ...row, ...them }, at(luc)); return [c.state, types(c), c.hours, c.pay]; };
  assert.deepEqual(xem({}, '07:00'), ['SAP_TOI', [], 0, 0]);
  assert.deepEqual(xem({}, '08:04'), ['CHUA_VAO', [], 0, 0]);
  assert.deepEqual(xem({}, '08:30'), ['CHUA_VAO', ['CHUA_VAO'], 0, 0]);
  assert.deepEqual(xem({}, '12:00'), ['VANG_MAT', ['VANG_MAT'], 0, 0]);
  assert.deepEqual(xem({ checkInAt: at('08:05') }, '10:05'), ['DANG_LAM', [], 2, 60000]);
  assert.deepEqual(xem({ checkInAt: at('08:06') }, '12:31'), ['THIEU_GIO_RA', ['DI_TRE', 'THIEU_GIO_RA'], 0, 0]);
  const xong = { checkInAt: at('08:20'), checkOutAt: at('11:30'), recordedHours: '3.17', vi_do_out: 10.01, kinh_do_out: 106 };
  assert.deepEqual(xem(xong, '13:00'), ['DA_XONG', ['DI_TRE', 'VE_SOM', 'SAI_CHO_RA'], 3.17, 95100]);
  assert.equal(phanTich({ ...row, ...xong, reviewStatus: 'TU_CHOI' }, at('13:00')).pay, 0);
  assert.equal('vi_do_in' in phanTich({ ...row, ...xong }, at('13:00')), false, 'Không lộ tọa độ');
});

test('BC02 nhà tuyển dụng xem giờ vào, giờ ra của ca mình, người khác thì không', async () => {
  const id = await shiftOn(-3);
  const { workers, summary, shift } = await roster(id);
  assert.equal(shift.workDate, vnDay(-3));
  assert.deepEqual(workers.map((w) => w.state).sort(), ['THIEU_GIO_RA', 'VANG_MAT']);
  assert.equal(summary.checkedIn, 1); assert.equal(summary.absent, 1); assert.equal(summary.violations, 3);
  assert.equal((await request('GET', `/api/employer/shifts/${id}/attendance`, other)).status, 404);
  assert.equal((await request('GET', `/api/employer/shifts/${id}/attendance`, student)).status, 403);
  const listed = (await request('GET', '/api/shifts', employer)).data.find((s) => s.id === id);
  assert.equal(listed.checkedInWorkers, 1); assert.equal(listed.violationCount, 3);
});

test('BC03 bổ sung giờ ra rồi duyệt, sinh viên được báo', async () => {
  const id = await shiftOn(-3);
  const worker = (await roster(id)).workers.find((w) => w.state === 'THIEU_GIO_RA');
  const url = `/api/employer/attendance/${worker.attendanceId}`;
  assert.equal((await request('PATCH', `${url}/review`, employer, { decision: 'APPROVE' })).status, 409, 'Chưa có giờ ra');
  for (const time of ['18:00', '13:10', '25:00']) {
    assert.notEqual((await request('PATCH', `${url}/check-out`, employer, { time })).status, 200, time);
  }
  assert.equal((await request('PATCH', `${url}/check-out`, other, { time: '17:00' })).status, 409);
  assert.deepEqual((await request('PATCH', `${url}/check-out`, employer, { time: '17:00' })).data,
    { id: worker.attendanceId, hours: 3.8 });
  assert.match((await latest(student)).title, /bổ sung/);
  assert.equal((await request('PATCH', `${url}/review`, other, { decision: 'APPROVE' })).status, 409);
  assert.equal((await request('PATCH', `${url}/review`, employer, { decision: 'APPROVE' })).status, 200);
  assert.equal((await latest(student)).title, 'Giờ công đã được duyệt');
  const after = (await roster(id)).workers.find((w) => w.claimId === worker.claimId);
  assert.equal(after.pay, Math.round(3.8 * after.hourlyWage));
});

test('BC04 từ chối cần lý do; sinh viên khiếu nại một lần và quản trị viên quyết định', async () => {
  const { rows: [record] } = await query("SELECT id, nhan_ca_id FROM cham_cong WHERE trang_thai_duyet = 'CAN_DUYET_THU_CONG'");
  const url = `/api/employer/attendance/${record.id}/review`;
  assert.equal((await request('PATCH', url, employer, { decision: 'REJECT' })).status, 400);
  assert.equal((await request('PATCH', url, employer, { decision: 'REJECT', reason: 'Đến trễ' })).status, 200);
  const mine = async () => (await request('GET', '/api/students/my-shifts', classmate)).data.find((s) => s.id === record.nhan_ca_id);
  assert.equal((await mine()).canExplain, true); assert.equal((await mine()).rejectReason, 'Đến trễ');
  const explain = `/api/shifts/${record.nhan_ca_id}/explain`;
  assert.equal((await request('POST', explain, student, { content: 'x' })).status, 404);
  assert.equal((await request('POST', explain, classmate, { content: ' ' })).status, 400);
  assert.equal((await request('POST', explain, classmate, { content: 'Xe hỏng, em đã gọi báo' })).data.disputed, true);
  assert.equal((await request('POST', explain, classmate, { content: 'Lần hai' })).status, 409);
  assert.equal((await latest(admin)).title, 'Khiếu nại giờ công');
  assert.equal((await request('PATCH', url, employer, { decision: 'REJECT', reason: 'Vẫn không' })).status, 409);
  const [first] = (await request('GET', '/api/admin/time-records', admin)).data.timeRecords;
  assert.equal(first.explanation, 'Xe hỏng, em đã gọi báo'); assert.equal(first.disputed, true);
  assert.equal((await request('PATCH', `/api/admin/time-records/${record.id}/review`, admin, { decision: 'APPROVE' })).status, 200);
  assert.equal((await mine()).canExplain, false);
});

test('BC05 duyệt nhanh chỉ duyệt công sạch', async () => {
  const { rows: [record] } = await query(
    `SELECT n.ca_id, c.id FROM cham_cong c JOIN nhan_ca n ON n.id = c.nhan_ca_id
     WHERE c.trang_thai_duyet = 'CHO_DUYET' AND c.check_out_luc IS NOT NULL`);
  assert.equal((await roster(record.ca_id)).summary.readyToApprove, 1);
  const url = `/api/employer/shifts/${record.ca_id}/approve-clean`;
  assert.equal((await request('POST', url, other)).data.approved, 0);
  assert.equal((await request('POST', url, employer)).data.approved, 1);
  assert.equal((await request('POST', url, employer)).data.approved, 0);
});

test('BC06 vào ca trễ thì nhà tuyển dụng được báo, đúng giờ thì không', async () => {
  const id = await shiftOn(0);
  const late = (await roster(id)).workers.find((w) => !w.checkInAt);
  const before = (await latest(employer)).id;
  await query(`UPDATE ca_lam_viec SET gio_bat_dau = '00:00', gio_ket_thuc = '23:59' WHERE id = $1`, [id]);
  const { rows: [spot] } = await query('SELECT vi_do AS latitude, kinh_do AS longitude FROM tin_tuyen_dung WHERE id = $1', [late.jobId]);
  const entered = await request('POST', `/api/shifts/${late.claimId}/check-in`, classmate, spot);
  assert.equal(entered.status, 201, JSON.stringify(entered.data));
  const isLate = Date.now() + 7 * 3600000 - Date.parse(`${vnDay(0)}T00:00:00Z`) > 5 * 60000;
  const note = await latest(employer);
  if (isLate) assert.match(note.title, /đi trễ \d+ phút/); else assert.equal(note.id, before);
  assert.equal((await request('POST', `/api/shifts/${late.claimId}/rating`, employer, { stars: 5 })).status, 409, 'Ca chưa xong');
});

test('BC07 hai bên đánh giá nhau một lần mỗi ca, điểm hiện ở đơn ứng tuyển và ở tin', async () => {
  const shift = (await request('GET', '/api/students/my-shifts', classmate)).data.find((s) => s.canRate);
  const url = `/api/shifts/${shift.id}/rating`;
  assert.equal((await request('POST', url, other, { stars: 5 })).status, 404);
  assert.equal((await request('POST', url, employer, { stars: 6 })).status, 400);
  assert.equal((await request('POST', url, employer, { stars: 3, comment: 'Cần đúng giờ hơn' })).status, 201);
  assert.equal((await request('POST', url, employer, { stars: 5 })).status, 409);
  assert.match((await latest(classmate)).body, /Cần đúng giờ hơn/);
  assert.equal((await request('POST', url, classmate, { stars: 5 })).status, 201);
  const applicant = (await request('GET', '/api/employer/applications', employer)).data.find((a) => a.studentName === (shift.studentName || a.studentName) && a.rating === 3);
  assert.equal(applicant.ratingCount, 1); assert.equal(applicant.absentShifts, 1); assert.equal(applicant.completedShifts, 1);
  const job = (await request('GET', `/api/jobs/${shift.jobId}`, classmate)).data;
  assert.equal(job.companyRating, 4.5); assert.equal(job.companyRatingCount, 2);
});

test('BC08 bảng công tháng và thu nhập của sinh viên cộng từ cùng một nguồn', async () => {
  const period = vnDay(-1).slice(0, 7);
  assert.equal((await request('GET', '/api/employer/payroll?period=2026-13', employer)).status, 400);
  const sheet = (await request('GET', `/api/employer/payroll?period=${period}`, employer)).data;
  assert.equal(sheet.students.reduce((sum, s) => sum + s.approvedPay, 0), sheet.totals.approvedPay);
  const me = (await request('GET', '/api/auth/me', classmate)).data;
  const mine = (await request('GET', `/api/students/income?period=${period}`, classmate)).data;
  const line = sheet.students.find((s) => s.approvedPay === mine.approvedPay && s.hours === mine.hours);
  assert.ok(line, JSON.stringify({ sheet, mine, me }));
  assert.equal((await request('GET', `/api/employer/payroll?period=${period}`, other)).data.students.length, 0);
});

test('BC09 xóa tài khoản xóa đánh giá và nội dung giải trình', async () => {
  const { rows: [me] } = await query("SELECT id FROM nguoi_dung WHERE email = 'sv2@nhombakhi.edu.vn'");
  assert.ok(await accounts.remove('sv2@nhombakhi.edu.vn', 'Student@123'));
  const { rows: [left] } = await query(`SELECT
    (SELECT COUNT(*)::int FROM danh_gia WHERE nguoi_gui_id = $1 OR nguoi_nhan_id = $1) AS ratings,
    (SELECT COUNT(*)::int FROM cham_cong WHERE giai_trinh IS NOT NULL) AS notes`, [me.id]);
  assert.deepEqual(left, { ratings: 0, notes: 0 });
  for (const worker of (await roster(await shiftOn(0))).workers) assert.equal(types(worker).includes('SAI_CHO_VAO'), false);
});
