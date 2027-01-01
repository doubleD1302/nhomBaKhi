process.env.JWT_SECRET = 'community-test-private-secret-over-32-characters';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { createServer } = require('node:http');
const { PGlite } = require('@electric-sql/pglite');
const { pool } = require('../src/db');
const app = require('../src/app');
const accounts = require('../src/accounts');
const { seedLightDemo } = require('../scripts/seed-api-v1');

// Chạy trên dữ liệu mẫu nhẹ: một doanh nghiệp, hai sinh viên, một quản trị viên.
const db = new PGlite();
const query = async (sql, params = []) => {
  const result = await db.query(sql, params);
  return { ...result, rowCount: /^\s*(SELECT|WITH)\b/i.test(sql) ? result.rows.length : result.affectedRows };
};
pool.query = query;
pool.connect = async () => ({ query, release() {} });

let server, baseUrl, admin, employer, student, classmate, job;
async function request(method, endpoint, token, body) {
  const response = await fetch(baseUrl + endpoint, {
    method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
  return { status: response.status, data: response.status === 204 ? null : await response.json() };
}
const login = async (email, password) => (await request('POST', '/api/auth/login', null, { email, password })).data.token;
const latest = async (token) => (await request('GET', '/api/notifications/unread', token)).data.latest;
const shiftOf = (days, startTime, endTime) => ({
  workDate: new Date(Date.now() + 7 * 3600000 + days * 86400000).toISOString().slice(0, 10),
  startTime, endTime, neededWorkers: 1,
});

test.before(async () => {
  await db.exec(await fs.readFile(path.join(__dirname, '../database/api-v1/schema.sql'), 'utf8'));
  await seedLightDemo(query);
  server = createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
  admin = await login('admin@nhombakhi.edu.vn', 'Admin@123456');
  employer = await login('ntd@nhombakhi.edu.vn', 'Employer@123');
  student = await login('sinhvien@nhombakhi.edu.vn', 'Student@123');
  classmate = await login('sv2@nhombakhi.edu.vn', 'Student@123');
});
test.after(async () => {
  await new Promise((resolve) => server.close(resolve));
  await db.close(); await pool.end();
});

test('CM01 đăng tin có lịch: quản trị được báo, duyệt xong người đăng được báo', async () => {
  const created = await request('POST', '/api/jobs', employer, {
    acceptTerms: true, categoryId: 1, title: 'Phục vụ tiệc cưới', description: 'Bưng bê và dọn bàn',
    location: 'Quận 10', latitude: 10.77, longitude: 106.66, hourlyWage: 50000, headcount: 2,
    shifts: [shiftOf(10, '08:00', '12:00'), shiftOf(11, '18:00', '22:00')],
  });
  assert.equal(created.status, 201, JSON.stringify(created.data));
  assert.equal(created.data.shiftCount, 2);
  job = created.data.id;
  assert.equal((await latest(admin)).type, 'TIN_DANG');
  const pending = (await request('GET', '/api/admin/jobs', admin)).data.jobs.find((x) => x.id === job);
  assert.equal(pending.shifts.length, 2);
  assert.equal((await request('PATCH', `/api/admin/jobs/${job}/review`, admin, { decision: 'APPROVE' })).status, 200);
  assert.equal((await latest(employer)).title, 'Tin đã được duyệt');
});

test('CM02 tin không có ca sắp tới thì không duyệt được', async () => {
  const { rows: [bare] } = await query(
    `INSERT INTO tin_tuyen_dung (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong)
     SELECT id, 1, 'Tin cũ', 'Không có lịch', 'Quận 1', 10.7, 106.7, 30000, 1 FROM nha_tuyen_dung ORDER BY id LIMIT 1 RETURNING id`);
  assert.equal((await request('PATCH', `/api/admin/jobs/${bare.id}/review`, admin, { decision: 'APPROVE' })).status, 409);
  assert.equal((await request('POST', `/api/jobs/${bare.id}/shifts`, employer, shiftOf(3, '08:00', '10:00'))).status, 201);
  assert.equal((await request('PATCH', `/api/admin/jobs/${bare.id}/review`, admin, { decision: 'APPROVE' })).status, 200);
});

test('CM03 ứng tuyển kèm ca, duyệt thì ca được xếp, hết chỗ thì bỏ qua', async () => {
  const shifts = (await request('GET', `/api/jobs/${job}`, student)).data.shifts;
  const ids = shifts.map((s) => s.id);
  const first = await request('POST', '/api/students/applications', student, { jobId: job, shiftIds: ids });
  const second = await request('POST', '/api/students/applications', classmate, { jobId: job, shiftIds: [ids[0]] });
  assert.equal(first.status, 201); assert.equal(second.status, 201);
  const listed = (await request('GET', '/api/employer/applications', employer)).data.find((a) => a.id === first.data.id);
  assert.equal(listed.shifts.length, 2);

  const approve = (id) => request('PATCH', `/api/employer/applications/${id}`, employer, { decision: 'DA_DUYET' });
  assert.equal((await approve(first.data.id)).data.assignedShifts, 2);
  // Mỗi ca chỉ cần một người, nên người duyệt sau không còn chỗ.
  assert.deepEqual((await approve(second.data.id)).data,
    { id: second.data.id, status: 'DA_DUYET', assignedShifts: 0, skippedShifts: 1 });
  assert.match((await latest(student)).body, /Đã xếp 2 ca/);
});

test('CM04 hủy ca trả lại chỗ trống, nhận lại được, hủy sát giờ thì không', async () => {
  const mine = (await request('GET', '/api/students/my-shifts', student)).data.filter((s) => s.jobId === job);
  assert.equal(mine.every((s) => s.canCancel), true);
  assert.equal((await request('POST', `/api/shifts/${mine[0].id}/cancel`, classmate)).status, 404);
  assert.equal((await request('POST', `/api/shifts/${mine[0].id}/cancel`, student)).status, 200);
  assert.equal((await request('POST', `/api/shifts/${mine[0].id}/cancel`, student)).status, 404);
  assert.match((await latest(employer)).title, /đã hủy ca/);

  const open = (await request('GET', '/api/shifts', student)).data.find((s) => s.jobId === job);
  assert.equal(open.claimedWorkers, 0);
  const again = await request('POST', `/api/shifts/${open.id}/claim`, student);
  assert.equal(again.status, 201);
  assert.equal(again.data.id, mine[0].id);

  await query(`UPDATE ca_lam_viec SET ngay = (NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date,
    gio_bat_dau = '00:00', gio_ket_thuc = '23:59' WHERE id = $1`, [open.id]);
  assert.equal((await request('POST', `/api/shifts/${mine[0].id}/cancel`, student)).status, 409);
});

test('CM05 bình luận: hỏi, trả lời, một cấp, thông báo đúng người, chỉ xóa được của mình', async () => {
  const url = `/api/jobs/${job}/comments`;
  assert.equal((await request('GET', url)).status, 401);
  assert.equal((await request('POST', url, student, { content: '   ' })).status, 400);
  const question = (await request('POST', url, student, { content: 'Có bao cơm không ạ?' })).data;
  assert.equal((await latest(employer)).type, 'BINH_LUAN');
  const answer = (await request('POST', url, employer, { content: 'Có em nhé', parentId: question.id })).data;
  assert.equal(answer.fromEmployer, true);
  assert.match((await latest(student)).body, /Có em nhé/);
  const nested = (await request('POST', url, classmate, { content: 'Cảm ơn anh', parentId: answer.id })).data;
  assert.equal(nested.parentId, question.id);

  const { comments } = (await request('GET', url, classmate)).data;
  assert.deepEqual(comments.map((c) => [c.id, c.mine]), [[question.id, false], [answer.id, false], [nested.id, true]]);
  assert.equal((await request('DELETE', `/api/comments/${question.id}`, classmate)).status, 404);
  assert.equal((await request('DELETE', `/api/comments/${nested.id}`, classmate)).status, 204);
  assert.equal((await request('POST', '/api/jobs/99999/comments', student, { content: 'x' })).status, 404);
});

test('CM06 gắn cờ bình luận: quản trị ẩn thì câu trả lời cũng ẩn', async () => {
  const url = `/api/jobs/${job}/comments`;
  const [question] = (await request('GET', url, classmate)).data.comments;
  assert.equal((await request('POST', `/api/comments/${question.id}/flag`, student, { reason: 'Spam' })).status, 400);
  assert.equal((await request('POST', `/api/comments/${question.id}/flag`, classmate, { reason: 'Spam' })).status, 200);
  assert.equal((await request('GET', url, classmate)).data.comments.length, 2, 'Chưa xử lý thì vẫn hiện');
  assert.equal((await request('GET', '/api/admin/comments', student)).status, 403);
  const queue = (await request('GET', '/api/admin/comments', admin)).data.comments;
  assert.equal(queue[0].id, question.id);
  assert.equal((await request('PATCH', `/api/admin/comments/${question.id}/review`, admin, { decision: 'HIDE' })).status, 200);
  assert.equal((await request('GET', url, classmate)).data.comments.length, 0);
  assert.equal((await request('GET', `/api/jobs/${job}`, classmate)).data.commentCount, 0);
  assert.equal((await latest(student)).title, 'Bình luận của bạn đã bị ẩn');
});

test('CM07 gắn cờ tin: sinh viên thấy cảnh báo nhưng không thấy lý do nội bộ', async () => {
  const url = `/api/admin/jobs/${job}/flag`;
  await request('PATCH', url, admin, { decision: 'FLAG', reason: 'Lương cao bất thường' });
  const detail = (await request('GET', `/api/jobs/${job}`, student)).data;
  assert.equal(detail.flagged, true);
  assert.equal('flagReason' in detail, false);
  const mine = (await request('GET', '/api/jobs/employer/mine', employer)).data.find((x) => x.id === job);
  assert.equal(mine.flagReason, 'Lương cao bất thường');
  assert.equal((await request('GET', '/api/admin/jobs?status=FLAGGED', admin)).data.jobs.some((x) => x.id === job), true);
  await request('PATCH', url, admin, { decision: 'UNFLAG' });
  assert.equal((await request('GET', `/api/jobs/${job}`, student)).data.flagged, false);
  assert.equal((await latest(employer)).title, 'Tin của bạn đã được bỏ cờ');
});

test('CM08 hộp thư là riêng tư và đánh dấu đã đọc được', async () => {
  const inbox = (await request('GET', '/api/notifications', student)).data;
  const unread = (await request('GET', '/api/notifications/unread', student)).data.unread;
  assert.ok(unread > 1);
  assert.equal((await request('PATCH', `/api/notifications/${inbox[0].id}/read`, classmate)).status, 404);
  assert.equal((await request('PATCH', `/api/notifications/${inbox[0].id}/read`, student)).status, 200);
  assert.equal((await request('GET', '/api/notifications/unread', student)).data.unread, unread - 1);
  await request('PATCH', '/api/notifications/read-all', student);
  assert.deepEqual((await request('GET', '/api/notifications/unread', student)).data, { unread: 0, latest: null });
});

test('CM09 lưu tin, rút đơn đang chờ rồi nộp lại', async () => {
  for (let i = 0; i < 2; i += 1) assert.equal((await request('PUT', `/api/students/saved/${job}`, classmate)).status, 200);
  assert.deepEqual((await request('GET', '/api/jobs?saved=true', classmate)).data.map((x) => x.id), [job]);
  assert.equal((await request('DELETE', `/api/students/saved/${job}`, classmate)).status, 204);
  assert.equal((await request('GET', '/api/jobs?saved=true', classmate)).data.length, 0);

  const list = (await request('GET', '/api/students/applications', classmate)).data;
  const waiting = list.find((a) => a.status === 'CHO_DUYET');
  const accepted = list.find((a) => a.status === 'DA_DUYET');
  assert.equal((await request('DELETE', `/api/students/applications/${accepted.id}`, classmate)).status, 409);
  assert.equal((await request('DELETE', `/api/students/applications/${waiting.id}`, classmate)).status, 204);
  const { shifts } = (await request('GET', `/api/jobs/${waiting.jobId}`, classmate)).data;
  assert.equal((await request('POST', '/api/students/applications', classmate,
    { jobId: waiting.jobId, shiftIds: [shifts[0].id] })).status, 201);
});

test('CM10 chủ tin chỉ gỡ được ca trống, tin luôn còn ít nhất một ca', async () => {
  const mine = (await request('GET', '/api/jobs/employer/mine', employer)).data;
  const empty = mine.find((x) => x.status === 'CHO_DUYET');
  const url = `/api/jobs/${empty.id}/shifts/`;
  assert.equal((await request('DELETE', url + empty.shifts[0].id, student)).status, 403);
  assert.equal((await request('DELETE', url + empty.shifts[0].id, employer)).status, 204);
  assert.equal((await request('DELETE', url + empty.shifts[1].id, employer)).status, 204);
  assert.equal((await request('DELETE', url + empty.shifts[2].id, employer)).status, 409);
  const taken = mine.find((x) => x.id === job).shifts.find((s) => s.claimedWorkers > 0);
  assert.equal((await request('DELETE', `/api/jobs/${job}/shifts/${taken.id}`, employer)).status, 409);
});

test('CM11 gửi quá nhanh bị chặn, xóa tài khoản xóa luôn bình luận và thông báo', async () => {
  const url = `/api/jobs/${job}/comments`;
  const codes = [];
  for (let i = 0; i < 7; i += 1) codes.push((await request('POST', url, classmate, { content: 'Câu hỏi ' + i })).status);
  assert.equal(codes.at(-1), 429);
  const { rows: [me] } = await query("SELECT id FROM nguoi_dung WHERE email = 'sv2@nhombakhi.edu.vn'");
  assert.ok(await accounts.remove('sv2@nhombakhi.edu.vn', 'Student@123'));
  const left = await query(
    `SELECT (SELECT COUNT(*)::int FROM binh_luan WHERE nguoi_dung_id = $1) AS comments,
       (SELECT COUNT(*)::int FROM thong_bao WHERE nguoi_nhan_id = $1 OR nguoi_gui_id = $1) AS notes`, [me.id]);
  assert.deepEqual(left.rows[0], { comments: 0, notes: 0 });
});
