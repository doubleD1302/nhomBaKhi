process.env.JWT_SECRET = 'student-tools-test-private-secret-over-32-chars';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { createServer } = require('node:http');
const { PGlite } = require('@electric-sql/pglite');
const { pool } = require('../src/db');
const app = require('../src/app');
const accounts = require('../src/accounts');
const { canhBaoCa } = require('../src/alerts');
const { goiY } = require('../src/suggest');
const { docCachNhan, qrTraLuong } = require('../src/payout');
const { maVietQr, dsNganHang } = require('../src/vietqr');
const { seedLightDemo } = require('../scripts/seed-api-v1');

const db = new PGlite();
const query = async (sql, params = []) => {
  const result = await db.query(sql, params);
  return { ...result, rowCount: /^\s*(SELECT|WITH)\b/i.test(sql) ? result.rows.length : result.affectedRows };
};
pool.query = query;
pool.connect = async () => ({ query, release() {} });

let server, baseUrl, admin, employer, other, student, fresh;
async function request(method, endpoint, token, body) {
  const response = await fetch(baseUrl + endpoint, {
    method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
  return { status: response.status, data: await response.json() };
}
const login = async (email, password) => (await request('POST', '/api/auth/login', null, { email, password })).data.token;
const latest = async (token) => (await request('GET', '/api/notifications/unread', token)).data.latest;
const alerts = async (token) => (await request('GET', '/api/students/alerts', token)).data.alerts.map((a) => a.type);
const register = async (email, role) => {
  await request('POST', '/api/auth/register', null, { email, password: 'Secret@123', fullName: 'Người Mới', phone: '0900000009', role });
  return login(email, 'Secret@123');
};

test.before(async () => {
  await db.exec(await fs.readFile(path.join(__dirname, '../database/api-v1/schema.sql'), 'utf8'));
  // Nâng cấp chạy lại trên bản mới không được lỗi.
  await db.exec(await fs.readFile(path.join(__dirname, '../database/api-v1/upgrade-1.3.sql'), 'utf8'));
  await seedLightDemo(query);
  server = createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
  admin = await login('admin@nhombakhi.edu.vn', 'Admin@123456');
  employer = await login('ntd@nhombakhi.edu.vn', 'Employer@123');
  student = await login('sinhvien@nhombakhi.edu.vn', 'Student@123');
  other = await register('other@example.test', 'NHA_TUYEN_DUNG');
  fresh = await register('fresh@example.test', 'SINH_VIEN');
});
test.after(async () => {
  await new Promise((resolve) => server.close(resolve));
  await db.close(); await pool.end();
});

test('SV01 cảnh báo theo từng thời điểm của ca', () => {
  const ca = { title: 'Pha chế', workDate: '2026-12-31', startTime: '08:00:00', endTime: '12:00:00' };
  const xem = (state, gio, them = {}) => canhBaoCa({ ...ca, state, ...them }, +new Date(`2026-12-31T${gio}:00+07:00`));
  assert.equal(xem('SAP_TOI', '04:59'), null);
  assert.equal(xem('SAP_TOI', '05:30').title, 'Còn 2 giờ 30 phút nữa tới giờ làm');
  assert.equal(xem('SAP_TOI', '05:30').urgent, false);
  assert.equal(xem('SAP_TOI', '07:50').urgent, true);
  assert.equal(xem('CHUA_VAO', '08:10').type, 'CHUA_VAO_CA');
  assert.equal(xem('DANG_LAM', '11:00'), null);
  assert.equal(xem('DANG_LAM', '12:05').type, 'DEN_GIO_RA');
  assert.equal(xem('THIEU_GIO_RA', '13:00').type, 'QUEN_RA_CA');
  assert.equal(xem('DA_XONG', '13:00', { reviewStatus: 'TU_CHOI' }).type, 'CONG_BI_TU_CHOI');
  assert.equal(xem('DA_XONG', '13:00', { reviewStatus: 'TU_CHOI', disputed: true }), null);
});

test('SV02 chấm điểm gợi ý việc', () => {
  const ca = { claimedWorkers: 0, neededWorkers: 2, matches: true };
  const tin = { id: 1, categoryId: 3, category: 'Phục vụ', location: 'Đường số 1, Quận 1', hourlyWage: 30000, shifts: [ca] };
  const muon = { categoryIds: [3], area: 'quan 1', desiredWage: 30000 };
  const [dau] = goiY([{ ...tin, id: 2, categoryId: 9 }, tin], muon);
  assert.equal(dau.id, 1);
  assert.deepEqual(dau.reasons, ['1 ca hợp lịch rảnh', 'Nhóm Phục vụ', 'Ở quan 1', 'Đạt mức lương bạn muốn']);
  const [q12] = goiY([{ ...tin, location: 'Số 1, Quận 12' }], muon);
  assert.ok(!q12.reasons.some((lyDo) => lyDo.startsWith('Ở')), 'Quận 12 không phải Quận 1');
  for (const loai of [{ flagged: true }, { applicationStatus: 'CHO_DUYET' }, { shifts: [{ ...ca, claimedWorkers: 2 }] },
    { shifts: [{ ...ca, conflicts: true }] }]) assert.deepEqual(goiY([{ ...tin, ...loai }], muon), []);
});

test('SV03 kiểm tra cách nhận tiền', () => {
  assert.deepEqual(docCachNhan({ method: 'TIEN_MAT', account: '123' }), { method: 'TIEN_MAT', provider: '', account: '', holder: '' });
  assert.deepEqual(docCachNhan({ method: 'NGAN_HANG', provider: 'vietcombank', account: '0000 0000 25', holder: 'nguyễn an' }),
    { method: 'NGAN_HANG', provider: 'Vietcombank', account: '0000000025', holder: 'NGUYỄN AN' });
  for (const sai of [undefined, {}, { method: 'toString' }, { method: 'NGAN_HANG', provider: 'ACB', account: '12', holder: 'A' },
    { method: 'NGAN_HANG', provider: 'Ngân hàng lạ', account: '123456', holder: 'A' },
    { method: 'VI_DIEN_TU', provider: 'Ví', account: '9123', holder: 'A' }, { method: 'NGAN_HANG', provider: 'ACB', account: '123456', holder: '' }]) {
    assert.ok(docCachNhan(sai).loi);
  }
});

test('SV09 mã VietQR khớp mã mẫu công khai', () => {
  // Hai mã mẫu từ tài liệu mã nguồn mở, một có số tiền và nội dung, một không.
  assert.equal(maVietQr({ bin: '970415', account: '0011001932418', amount: 120000, note: 'ủng hộ lũ lụt' }),
    '00020101021238570010A00000072701270006970415011300110019324180208QRIBFTTA530370454061200005802VN62170813ung ho lu lut6304C15C');
  assert.equal(maVietQr({ bin: '970416', account: '257678859' }),
    '00020101021138530010A0000007270123000697041601092576788590208QRIBFTTA53037045802VN6304AE9F');
  const luong = { payrollId: 12, amount: '384000', payout: { method: 'NGAN_HANG', provider: 'ACB', account: '123456' } };
  const qr = qrTraLuong(luong, '2027-01');
  assert.match(qr, /5406384000/);
  assert.match(qr, /0819Luong T1 2027 HKJ12/);
  assert.equal(qrTraLuong({ ...luong, payout: { method: 'VI_DIEN_TU', provider: 'MoMo', account: '0900000000' } }, '2027-01'), null);
  assert.equal(qrTraLuong({ ...luong, payout: null }, '2027-01'), null);
  const bins = dsNganHang().map(([bin]) => bin);
  assert.equal(new Set(bins).size, bins.length);
});

test('SV04 hồ sơ đầy đủ và việc gợi ý', async () => {
  const cu = (await request('GET', '/api/students/profile', fresh)).data;
  assert.deepEqual([cu.birthDate, cu.area, cu.desiredWage, cu.categoryIds], [null, '', null, []]);
  assert.equal((await request('GET', '/api/jobs/suggested', fresh)).data.needsProfile, true);
  const nhom = (await request('GET', '/api/jobs', student)).data[0].categoryId;
  const moi = { fullName: 'Người Mới', phone: '0900000009', school: 'A', major: 'B', studyYear: 2, skills: '', bio: '',
    birthDate: '2005-02-28', area: 'Quận 1', desiredWage: 25000, categoryIds: [nhom, 999999] };
  assert.equal((await request('PATCH', '/api/students/profile', fresh, moi)).status, 200);
  const sau = (await request('GET', '/api/students/profile', fresh)).data;
  assert.deepEqual([sau.birthDate, sau.area, sau.desiredWage, sau.categoryIds], ['2005-02-28', 'Quận 1', 25000, [nhom]]);
  // Bản app cũ không gửi trường mới thì dữ liệu cũ vẫn còn.
  const { birthDate, area, desiredWage, categoryIds, ...cuThoi } = moi;
  assert.equal((await request('PATCH', '/api/students/profile', fresh, cuThoi)).status, 200);
  assert.equal((await request('GET', '/api/students/profile', fresh)).data.area, 'Quận 1');
  for (const sai of [{ birthDate: '2005-02-30' }, { birthDate: '2020-01-01' }, { desiredWage: 5 }, { categoryIds: ['1'] }, { area: 7 }]) {
    assert.equal((await request('PATCH', '/api/students/profile', fresh, { ...moi, ...sai })).status, 400, JSON.stringify(sai));
  }
  const goi = (await request('GET', '/api/jobs/suggested', fresh)).data;
  assert.equal(goi.needsProfile, false);
  assert.ok(goi.jobs.length > 0 && goi.jobs.length <= 5);
  assert.ok(goi.jobs.every((tin) => tin.reasons.length > 0 && tin.shifts.length > 0));
  assert.equal((await request('GET', '/api/jobs/suggested', employer)).status, 403);
  assert.equal((await request('GET', '/api/jobs/suggested')).status, 401);
});

test('SV05 chốt lương, trả, báo chưa nhận, trả lại rồi xác nhận', async () => {
  const cach = { method: 'VI_DIEN_TU', provider: 'Ví Mẫu', account: '0900000025', holder: 'Tài khoản mẫu' };
  assert.equal((await request('PUT', '/api/students/payout', student, { ...cach, account: '1' })).status, 400);
  assert.equal((await request('PUT', '/api/students/payout', student, cach)).status, 200);
  assert.equal((await request('GET', '/api/students/payout', student)).data.holder, 'TÀI KHOẢN MẪU');
  assert.equal((await request('GET', '/api/students/payout', employer)).status, 403);

  const { rows: [sv] } = await query("SELECT p.id FROM ho_so_sinh_vien p JOIN nguoi_dung u ON u.id=p.nguoi_dung_id WHERE u.email='sinhvien@nhombakhi.edu.vn'");
  const { rows: [cong] } = await query(
    "SELECT TO_CHAR(s.ngay,'YYYY-MM') AS ky, j.ntd_id FROM nhan_ca n JOIN ca_lam_viec s ON s.id=n.ca_id JOIN tin_tuyen_dung j ON j.id=s.tin_id WHERE n.sinh_vien_id=$1 AND s.ngay < CURRENT_DATE ORDER BY s.ngay DESC LIMIT 1", [sv.id]);
  const { rows: [luong] } = await query(
    `INSERT INTO bang_luong (sinh_vien_id, ntd_id, ky, tong_gio, tong_tien) VALUES ($1,$2,$3,4,128000)
     ON CONFLICT (sinh_vien_id, ntd_id, ky) DO UPDATE SET trang_thai='CHO_DUYET' RETURNING id`, [sv.id, cong.ntd_id, cong.ky]);
  const tra = (token) => request('PATCH', `/api/employer/payroll/${luong.id}/paid`, token);
  const nhan = (received, token = student) => request('POST', `/api/students/payroll/${luong.id}/received`, token, { received });
  const dong = async () => (await request('GET', `/api/employer/payroll?period=${cong.ky}`, employer)).data.students
    .find((s) => s.studentId === sv.id).payroll;
  assert.equal((await tra(employer)).status, 409, 'Chưa chốt thì chưa trả được');
  assert.equal(await dong(), null);
  await query("UPDATE bang_luong SET trang_thai='DA_DUYET' WHERE id=$1", [luong.id]);
  assert.equal((await dong()).payout.account, '0900000025');
  assert.equal((await dong()).qr, null, 'Ví không có mã chuyển khoản');
  await request('PUT', '/api/students/payout', student, { method: 'NGAN_HANG', provider: 'ACB', account: '123456', holder: 'An' });
  assert.match((await dong()).qr, /^000201.*5406128000.*6304[0-9A-F]{4}$/);
  await request('PUT', '/api/students/payout', student, cach);
  assert.equal((await nhan(true)).status, 409, 'Chưa trả thì chưa xác nhận được');
  assert.equal((await tra(other)).status, 409);
  assert.equal((await tra(student)).status, 403);
  assert.equal((await tra(employer)).data.method, 'VI_DIEN_TU');
  assert.equal((await tra(employer)).status, 409);
  assert.equal((await dong()).qr, null);
  assert.equal((await dong()).payout, null, 'Đã trả thì không gửi số tài khoản nữa');
  assert.match((await latest(student)).title, /đã trả lương/);
  assert.ok((await alerts(student)).includes('XAC_NHAN_LUONG'));
  assert.equal((await nhan(true, fresh)).status, 409);
  assert.equal((await nhan('yes')).status, 400);
  assert.equal((await nhan(false)).status, 200);
  assert.match((await latest(employer)).title, /chưa nhận được lương/);
  assert.match((await latest(admin)).title, /chưa nhận được lương/);
  assert.equal((await dong()).paidAt, null);
  assert.equal((await tra(employer)).status, 200);
  assert.ok((await nhan(true)).data.receivedAt);
  assert.ok(!(await alerts(student)).includes('XAC_NHAN_LUONG'));
});

test('SV06 cảnh báo tin bị gắn cờ và thiếu cách nhận lương', async () => {
  const tin = (await request('GET', '/api/jobs', fresh)).data.find((j) => !j.flagged && j.shifts.some((s) => s.claimedWorkers < s.neededWorkers && !s.conflicts));
  const ca = tin.shifts.find((s) => s.claimedWorkers < s.neededWorkers);
  assert.equal((await request('POST', '/api/students/applications', fresh, { jobId: tin.id, shiftIds: [ca.id] })).status, 201);
  assert.deepEqual(await alerts(fresh), []);
  await query("UPDATE tin_tuyen_dung SET ly_do_gan_co='Nghi thu phí' WHERE id=$1", [tin.id]);
  const { data } = await request('GET', '/api/students/alerts', fresh);
  assert.deepEqual(data.alerts.map((a) => a.type), ['TIN_BI_GAN_CO']);
  assert.ok(!JSON.stringify(data).includes('Nghi thu phí'), 'Không lộ lý do nội bộ');
  await query('INSERT INTO nhan_ca (ca_id, sinh_vien_id) SELECT $1, p.id FROM ho_so_sinh_vien p JOIN nguoi_dung u ON u.id=p.nguoi_dung_id WHERE u.email=$2', [ca.id, 'fresh@example.test']);
  assert.ok((await alerts(fresh)).includes('THIEU_CACH_NHAN'));
  await request('PUT', '/api/students/payout', fresh, { method: 'TIEN_MAT' });
  assert.ok(!(await alerts(fresh)).includes('THIEU_CACH_NHAN'));
});

test('SV07 đổi mật khẩu: máy này giữ phiên, máy khác bị đăng xuất', async () => {
  const mayKhac = await login('fresh@example.test', 'Secret@123');
  const doi = (currentPassword, newPassword) => request('PATCH', '/api/auth/password', fresh, { currentPassword, newPassword });
  assert.equal((await doi('sai-mat-khau', 'Moi@12345')).status, 400);
  assert.equal((await doi('Secret@123', 'ngan')).status, 400);
  assert.equal((await doi('Secret@123', 'Secret@123')).status, 400);
  const { status, data } = await doi('Secret@123', 'Moi@12345');
  assert.equal(status, 200);
  assert.equal((await request('GET', '/api/auth/me', mayKhac)).status, 401);
  assert.equal((await request('GET', '/api/auth/me', data.token)).status, 200);
  assert.ok(await login('fresh@example.test', 'Moi@12345'));
  fresh = data.token;
});

test('SV08 xóa tài khoản xóa luôn thông tin nhận tiền', async () => {
  const { rows: [{ id }] } = await query("SELECT id FROM nguoi_dung WHERE email='sinhvien@nhombakhi.edu.vn'");
  assert.equal(await accounts.remove('sinhvien@nhombakhi.edu.vn', 'Student@123'), true);
  const { rows: [p] } = await query('SELECT cach_nhan_tien, noi_nhan_tien, so_tai_khoan, chu_tai_khoan, ngay_sinh, khu_vuc FROM ho_so_sinh_vien WHERE nguoi_dung_id=$1', [id]);
  assert.deepEqual(Object.values(p), [null, '', '', '', null, '']);
});
