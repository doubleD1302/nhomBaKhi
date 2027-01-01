process.env.JWT_SECRET = 'integration-test-private-secret-over-32-characters';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { createServer } = require('node:http');
const { PGlite } = require('@electric-sql/pglite');
const bcrypt = require('bcryptjs');
const attendance = require('../src/attendance');
const { pool } = require('../src/db');
const app = require('../src/app');
const { seedDatabase } = require('../scripts/seed-api-v1');

const db = new PGlite();
const cloud = process.env.HAKI_TEST_CLOUD === '1';
let server;
let baseUrl;
let adminToken;
let employerToken;
let studentToken;
let secondStudentToken;
let tomorrow;
let categoryId;
let jobId;
let shiftMorningId;
let shiftConflictId;
let shiftSingleSlotId;
let shiftSecondSlotId;
let applicationId;
let secondApplicationId;
let claimMorningId;
let claimSecondId;

const query = async (sql, params = []) => {
  const result = await db.query(sql, params);
  return {
    ...result,
    rowCount: /^\s*(SELECT|WITH)\b/i.test(sql)
      ? result.rows.length
      : (result.affectedRows ?? result.rows.length),
  };
};

pool.query = query;
pool.connect = async () => ({ query, release() {} });

async function request(method, endpoint, body, token) {
  const response = await fetch(baseUrl + endpoint, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  });
  return { status: response.status, data: await response.json() };
}

async function login(email) {
  const res = await request('POST', '/api/auth/login', {
    email,
    password: 'WorkflowPassword!123',
  });
  assert.equal(res.status, 200, JSON.stringify(res.data));
  return res.data.token;
}

test.before(async () => {
  const schemaSql = await fs.readFile(
    path.join(__dirname, '../database/api-v1/schema.sql'),
    'utf8',
  );
  if (cloud) {
    await db.exec('CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role; CREATE ROLE hakijob_api');
    await db.exec('BEGIN; ' + await require('../scripts/cloud-schema').schemaSql() + '; COMMIT;');
    await db.exec('SET search_path TO hakijob_live');
  } else {
    await db.exec(schemaSql);
  }
  await db.exec("SET TIME ZONE 'Asia/Ho_Chi_Minh'");
  const hash = await bcrypt.hash('WorkflowPassword!123', 10);
  await query(
    "INSERT INTO nguoi_dung(email, mat_khau_hash, ho_ten, vai_tro) VALUES ($1, $2, $3, 'QUAN_TRI')",
    ['admin-wf@example.test', hash, 'Quản trị Workflow'],
  );

  if (cloud) await db.exec('SET ROLE hakijob_api');
  server = createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;

  await request('POST', '/api/auth/register', {
    email: 'emp-wf@example.test',
    password: 'WorkflowPassword!123',
    fullName: 'Đại diện Công ty WF',
    phone: '0901111111',
    role: 'NHA_TUYEN_DUNG',
  });
  await request('POST', '/api/auth/register', {
    email: 'sv1-wf@example.test',
    password: 'WorkflowPassword!123',
    fullName: 'Sinh viên Một',
    phone: '0902222222',
    role: 'SINH_VIEN',
  });
  await request('POST', '/api/auth/register', {
    email: 'sv2-wf@example.test',
    password: 'WorkflowPassword!123',
    fullName: 'Sinh viên Hai',
    phone: '0903333333',
    role: 'SINH_VIEN',
  });

  adminToken = await login('admin-wf@example.test');
  employerToken = await login('emp-wf@example.test');
  studentToken = await login('sv1-wf@example.test');
  secondStudentToken = await login('sv2-wf@example.test');

  await request('PATCH', '/api/employer/profile', {
    companyName: 'Cà phê Sài Gòn WF',
    taxCode: '0319999888',
    address: 'Quận 1, TP.HCM',
    licenseUrl: 'https://example.test/giay-phep.pdf',
    contactName: 'Đại diện Công ty WF',
    phone: '0901111111',
  }, employerToken);

  const employersRes = await request('GET', '/api/admin/employers', undefined, adminToken);
  const employerId = employersRes.data.employers[0].id;
  await request('PATCH', `/api/admin/employers/${employerId}/review`, { decision: 'APPROVE' }, adminToken);

  const catRes = await request('POST', '/api/admin/categories', { name: 'Pha chế' }, adminToken);
  categoryId = catRes.data.id;

  tomorrow = (await query('SELECT (CURRENT_DATE + 1)::text AS day')).rows[0].day;
  const jobRes = await request('POST', '/api/jobs', {
    acceptTerms: true, categoryId,
    title: 'Nhân viên pha chế Quận 1',
    description: 'Pha chế đồ uống và phục vụ tại quầy',
    location: 'Quận 1, TP.HCM',
    latitude: 10.7769,
    longitude: 106.7009,
    hourlyWage: 40000,
    headcount: 3,
    shifts: [{ workDate: tomorrow, startTime: '08:00', endTime: '12:00', neededWorkers: 2 }],
  }, employerToken);
  jobId = jobRes.data.id;
  await request('PATCH', `/api/admin/jobs/${jobId}/review`, { decision: 'APPROVE' }, adminToken);
});

test.after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  await db.close();
  await pool.end();
});

test('WF01 student profile update validates studyYear and persists fields', async () => {
  const invalid = await request('PATCH', '/api/students/profile', {
    fullName: 'Sinh viên Một',
    phone: '0902222222',
    school: 'ĐH KHTN',
    major: 'CNTT',
    studyYear: 11,
    skills: 'Flutter',
    bio: 'Bio',
  }, studentToken);
  assert.equal(invalid.status, 400);

  const updated = await request('PATCH', '/api/students/profile', {
    fullName: 'Sinh viên Một Đã Sửa',
    phone: '0902222999',
    school: 'ĐH Khoa học Tự nhiên',
    major: 'Khoa học máy tính',
    studyYear: 3,
    skills: 'Flutter, Java, Node.js',
    bio: 'Tìm việc bán thời gian theo lịch học',
  }, studentToken);
  assert.equal(updated.status, 200);

  const fetched = await request('GET', '/api/students/profile', undefined, studentToken);
  assert.equal(fetched.status, 200);
  assert.equal(fetched.data.school, 'ĐH Khoa học Tự nhiên');
  assert.equal(fetched.data.studyYear, 3);
});

test('WF02 job carries its schedule and employer can add more shifts', async () => {
  const invalid = await request('POST', `/api/jobs/${jobId}/shifts`, {
    workDate: '2026-12-01',
    startTime: '12:00',
    endTime: '08:00',
    neededWorkers: 2,
  }, employerToken);
  assert.equal(invalid.status, 400);

  // Lịch có sẵn từ lúc đăng tin, sinh viên thấy trước khi ứng tuyển.
  const detail = await request('GET', `/api/jobs/${jobId}`, undefined, studentToken);
  assert.equal(detail.data.shifts.length, 1);
  shiftMorningId = detail.data.shifts[0].id;
  const again = await request('POST', `/api/jobs/${jobId}/shifts`, {
    workDate: tomorrow, startTime: '08:00', endTime: '12:00', neededWorkers: 2,
  }, employerToken);
  assert.equal(again.status, 409);

  const conflict = await request('POST', `/api/jobs/${jobId}/shifts`, {
    workDate: tomorrow,
    startTime: '10:00',
    endTime: '14:00',
    neededWorkers: 2,
  }, employerToken);
  assert.equal(conflict.status, 201);
  shiftConflictId = conflict.data.id;

  const singleSlot = await request('POST', `/api/jobs/${jobId}/shifts`, {
    workDate: tomorrow,
    startTime: '18:00',
    endTime: '21:00',
    neededWorkers: 1,
  }, employerToken);
  assert.equal(singleSlot.status, 201);
  shiftSingleSlotId = singleSlot.data.id;

  const extraShift = await request('POST', `/api/jobs/${jobId}/shifts`, {
    workDate: tomorrow,
    startTime: '13:00',
    endTime: '17:00',
    neededWorkers: 2,
  }, employerToken);
  assert.equal(extraShift.status, 201);
  shiftSecondSlotId = extraShift.data.id;

  const employerShifts = await request('GET', '/api/shifts', undefined, employerToken);
  assert.equal(employerShifts.status, 200);
  assert.equal(employerShifts.data.length, 4);
});

test('WF03 student availability matches upcoming shift schedule filter', async () => {
  const dateInfo = (await query(
    'SELECT EXTRACT(ISODOW FROM CURRENT_DATE + 1)::int AS dow',
  )).rows[0];
  const nonMatchingDow = (dateInfo.dow % 7) + 1;

  const nonMatchPut = await request('PUT', '/api/students/availability', {
    availability: [{ dayOfWeek: nonMatchingDow, startTime: '08:00', endTime: '12:00' }],
  }, studentToken);
  assert.equal(nonMatchPut.status, 200);

  const noMatchJobs = await request('GET', '/api/jobs?schedule=true', undefined, studentToken);
  assert.equal(noMatchJobs.status, 200);
  assert.equal(noMatchJobs.data.length, 0);

  const matchPut = await request('PUT', '/api/students/availability', {
    availability: [{ dayOfWeek: dateInfo.dow, startTime: '08:00', endTime: '12:00' }],
  }, studentToken);
  assert.equal(matchPut.status, 200);

  for (const availability of [[null], [{dayOfWeek:1,startTime:'09:70',endTime:'15:00'}],
      [{dayOfWeek:2,startTime:'08:00',endTime:'11:00'},{dayOfWeek:2,startTime:'10:00',endTime:'12:00'}]]) {
    assert.equal((await request('PUT','/api/students/availability',{availability},studentToken)).status,400);
  }
  const availGet = await request('GET', '/api/students/availability', undefined, studentToken);
  assert.equal(availGet.status, 200);
  assert.equal(availGet.data.availability.length, 1);

  const matchJobs = await request('GET', '/api/jobs?area=Qu%E1%BA%ADn%201&minWage=30000&schedule=true', undefined, studentToken);
  assert.equal(matchJobs.status, 200);
  assert.equal(matchJobs.data.length, 1);
});

test('WF04 student applies, duplicates return 409, and unapproved student cannot claim shift', async () => {
  const noShift = await request('POST', '/api/students/applications', { jobId }, studentToken);
  assert.equal(noShift.status, 400);
  const overlapping = await request('POST', '/api/students/applications',
    { jobId, shiftIds: [shiftMorningId, shiftConflictId] }, studentToken);
  assert.equal(overlapping.status, 400);

  const apply1 = await request('POST', '/api/students/applications', { jobId, shiftIds: [shiftMorningId] }, studentToken);
  assert.equal(apply1.status, 201);
  applicationId = apply1.data.id;

  const dup = await request('POST', '/api/students/applications', { jobId }, studentToken);
  assert.equal(dup.status, 409);

  const unapprovedClaim = await request('POST', `/api/shifts/${shiftMorningId}/claim`, {}, studentToken);
  assert.equal(unapprovedClaim.status, 403);

  const apply2 = await request('POST', '/api/students/applications', { jobId, shiftIds: [shiftSecondSlotId] }, secondStudentToken);
  assert.equal(apply2.status, 201);
  secondApplicationId = apply2.data.id;
});

test('Admin can stop new claims without hiding shifts from management',async()=>{
  const url='/api/admin/shifts';
  assert.equal((await request('GET',url,undefined,studentToken)).status,403);
  assert.equal((await request('GET',url,undefined,adminToken)).data.shifts.length,4);
  const change=closed=>request('PATCH',url+'/'+shiftMorningId,{closed},adminToken);
  assert.equal((await change(true)).status,200);
  const all=await request('GET','/api/shifts',undefined,studentToken);
  assert.equal(all.data.some(s=>s.id===shiftMorningId),false);
  assert.equal((await request('POST','/api/shifts/'+shiftMorningId+'/claim',{},studentToken)).status,404);
  assert.equal((await change(false)).status,200);
});
test('WF05 employer approves applications and student shift claim enforces conflict and capacity', async () => {
  const listApps = await request('GET', '/api/employer/applications', undefined, employerToken);
  assert.equal(listApps.status, 200);
  assert.equal(listApps.data.length, 2);

  // Duyệt đơn là các ca đã chọn được xếp luôn, sinh viên không phải nhận lại.
  for (const id of [applicationId, secondApplicationId]) {
    const approved = await request('PATCH', `/api/employer/applications/${id}`, { decision: 'DA_DUYET' }, employerToken);
    assert.deepEqual(approved, { status: 200, data: { id, status: 'DA_DUYET', assignedShifts: 1, skippedShifts: 0 } });
  }
  claimMorningId = (await request('GET', '/api/students/my-shifts', undefined, studentToken)).data[0].id;
  assert.equal((await request('POST', `/api/shifts/${shiftMorningId}/claim`, {}, studentToken)).status, 409);

  const claimConflict = await request('POST', `/api/shifts/${shiftConflictId}/claim`, {}, studentToken);
  assert.equal(claimConflict.status, 409);

  const claimSingleOk = await request('POST', `/api/shifts/${shiftSingleSlotId}/claim`, {}, studentToken);
  assert.equal(claimSingleOk.status, 201);

  const claimSingleFull = await request('POST', `/api/shifts/${shiftSingleSlotId}/claim`, {}, secondStudentToken);
  assert.equal(claimSingleFull.status, 409);

  claimSecondId = (await request('GET', '/api/students/my-shifts', undefined, secondStudentToken)).data[0].id;
});

test('WF06 GPS check-in checks 200m Haversine radius, prevents duplicates, and check-out computes hours', async () => {
  const day = (await query('SELECT ngay::text AS day FROM ca_lam_viec WHERE id=$1',[shiftMorningId])).rows[0].day;
  const pos = { latitude: 10.7769, longitude: 106.7009 };
  const at = (time) => { attendance.now = () => new Date(day + 'T' + time + ':00+07:00'); };
  const enter = () => request('POST', `/api/shifts/${claimMorningId}/check-in`, pos, studentToken);
  assert.equal((await enter()).status, 409, 'Cannot enter tomorrow');
  at('07:44');
  assert.equal((await enter()).status, 409);
  at('12:00');
  assert.equal((await enter()).status, 409);
  at('08:00');
  const nearbyCheckIn = await request('POST', `/api/shifts/${claimMorningId}/check-in`, {
    latitude: 10.7782,
    longitude: 106.7009,
  }, studentToken);
  assert.equal(nearbyCheckIn.status, 201, JSON.stringify(nearbyCheckIn.data));
  assert.ok(nearbyCheckIn.data.distanceMeters <= 200);
  assert.equal(nearbyCheckIn.data.status, 'CHO_DUYET');

  const dupCheckIn = await request('POST', `/api/shifts/${claimMorningId}/check-in`, {
    latitude: 10.7769,
    longitude: 106.7009,
  }, studentToken);
  assert.equal(dupCheckIn.status, 409);

  const earlyApproval = await request('PATCH', '/api/admin/time-records/' + nearbyCheckIn.data.id + '/review', {decision:'APPROVE'}, adminToken);
  assert.equal(earlyApproval.status, 409);
  at('13:00');
  const farCheckIn = await request('POST', `/api/shifts/${claimSecondId}/check-in`, {
    latitude: 10.7793,
    longitude: 106.7009,
  }, secondStudentToken);
  assert.equal(farCheckIn.status, 201, JSON.stringify(farCheckIn.data));
  assert.ok(farCheckIn.data.distanceMeters > 200);
  assert.equal(farCheckIn.data.status, 'CAN_DUYET_THU_CONG');

  at('12:00');
  const checkOut = await request('POST', `/api/shifts/${claimMorningId}/check-out`, {
    latitude: 10.7769,
    longitude: 106.7009,
  }, studentToken);
  assert.equal(checkOut.status, 200, JSON.stringify(checkOut.data));
  assert.equal(checkOut.data.status, 'CHO_DUYET');
  assert.equal(Number(checkOut.data.totalHours), 4);
  attendance.now = () => new Date();

  const dupCheckOut = await request('POST', `/api/shifts/${claimMorningId}/check-out`, {
    latitude: 10.7769,
    longitude: 106.7009,
  }, studentToken);
  assert.equal(dupCheckOut.status, 409);

  const myShifts = await request('GET', '/api/students/my-shifts', undefined, studentToken);
  assert.equal(myShifts.status, 200);
  const checkedShift = myShifts.data.find((s) => s.id === claimMorningId);
  assert.ok(checkedShift);
  assert.equal(Number(checkedShift.latitude), 10.7769);
  assert.equal(Number(checkedShift.hourlyWage), 40000);
  assert.ok(checkedShift.checkOutAt);
});

test('WF07 admin approves time records, calculates and approves payroll, and student reads payroll', async () => {
  const timeRecords = await request('GET', '/api/admin/time-records', undefined, adminToken);
  assert.equal(timeRecords.status, 200);
  assert.equal(timeRecords.data.timeRecords.length, 2);

  const record1 = timeRecords.data.timeRecords.find((r) => r.shiftClaimId === claimMorningId);
  assert.ok(record1);

  assert.equal(Number(record1.hours), 4);

  const approveRecord = await request('PATCH', `/api/admin/time-records/${record1.id}/review`, {
    decision: 'APPROVE',
  }, adminToken);
  assert.equal(approveRecord.status, 200);
  assert.equal(approveRecord.data.status, 'DA_DUYET');

  const period = record1.workDate.slice(0,7);

  const calc = await request('POST', '/api/admin/payroll/calculate', { period }, adminToken);
  assert.equal(calc.status, 201, JSON.stringify(calc.data));
  assert.equal(calc.data.payroll.length, 1);
  assert.equal(Number(calc.data.payroll[0].totalAmount), 160000);

  const adminPayroll = await request('GET', `/api/admin/payroll?period=${period}`, undefined, adminToken);
  assert.equal(adminPayroll.status, 200);
  assert.equal(adminPayroll.data.payroll.length, 1);

  const payrollId = adminPayroll.data.payroll[0].id;
  const approvePayroll = await request('PATCH', `/api/admin/payroll/${payrollId}/approve`, {}, adminToken);
  assert.equal(approvePayroll.status, 200);
  assert.equal(approvePayroll.data.status, 'DA_DUYET');

  const studentPayroll = await request('GET', '/api/students/payroll', undefined, studentToken);
  assert.equal(studentPayroll.status, 200);
  assert.equal(studentPayroll.data.length, 1);
  assert.equal(studentPayroll.data[0].status, 'DA_DUYET');
  assert.equal(Number(studentPayroll.data[0].totalAmount), 160000);
});

test('WF08 student reports scam, admin reviews report, and dashboard/analytics return counts', async () => {
  const reportRes = await request('POST', '/api/students/reports', {
    jobId,
    description: 'Tin đăng nghi ngờ thu phí đồng phục không đúng quy định.',
    evidenceUrl: 'https://example.test/evidence.png',
  }, studentToken);
  assert.equal(reportRes.status, 201);

  const listReports = await request('GET', '/api/admin/reports?status=CHO_XU_LY', undefined, adminToken);
  assert.equal(listReports.status, 200);
  assert.equal(listReports.data.reports.length, 1);

  const reviewReport = await request('PATCH', `/api/admin/reports/${reportRes.data.id}/review`, {
    decision: 'CONFIRMED',
    conclusion: 'Đã xác minh tin vi phạm và nhắc nhở doanh nghiệp.',
  }, adminToken);
  assert.equal(reviewReport.status, 200);
  assert.equal(reviewReport.data.status, 'CONFIRMED');

  const dashboard = await request('GET', '/api/admin/dashboard', undefined, adminToken);
  assert.equal(dashboard.status, 200);
  assert.equal(Number(dashboard.data.activeJobs), 1);

  const analytics = await request('GET', '/api/admin/analytics', undefined, adminToken);
  assert.equal(analytics.status, 200);
  assert.equal(analytics.data.categories.length, cloud ? 7 : 1);
  assert.equal(analytics.data.categories.filter(c => Number(c.jobCount) === 1).length, 1);
});

test('WF09 seedDatabase satisfies R18 minimum data volumes cleanly and idempotently', async () => {
  const seedDb = new PGlite();
  try {
    const schemaSql = await fs.readFile(
      path.join(__dirname, '../database/api-v1/schema.sql'),
      'utf8',
    );
    await seedDb.exec(schemaSql);
    const seedQuery = async (sql, params = []) => seedDb.query(sql, params);

    const first = await seedDatabase(seedQuery);
    assert.equal(first.alreadySeeded, false);

    const second = await seedDatabase(seedQuery);
    assert.equal(second.alreadySeeded, true);

    const counts = (await seedQuery(`
      SELECT
        (SELECT COUNT(*)::int FROM nha_tuyen_dung) AS employers,
        (SELECT COUNT(*)::int FROM tin_tuyen_dung) AS jobs,
        (SELECT COUNT(*)::int FROM tin_tuyen_dung WHERE trang_thai_duyet = 'TU_CHOI') AS rejected_jobs,
        (SELECT COUNT(DISTINCT sinh_vien_id)::int FROM khung_gio_ranh) AS students_with_avail,
        (SELECT COUNT(*)::int FROM ca_lam_viec) AS shifts,
        (SELECT COUNT(*)::int FROM cham_cong) AS time_records,
        (SELECT COUNT(*)::int FROM bao_cao_lua_dao) AS reports,
        (SELECT COUNT(*)::int FROM bang_luong) AS payrolls,
        (SELECT COUNT(*)::int FROM tin_tuyen_dung j WHERE j.trang_thai_duyet <> 'DA_GO' AND NOT EXISTS (
          SELECT 1 FROM ca_lam_viec s WHERE s.tin_id = j.id AND s.ngay > CURRENT_DATE)) AS jobs_without_shifts,
        (SELECT COUNT(*)::int FROM thong_bao) AS notifications,
        (SELECT COUNT(*)::int FROM binh_luan) AS comments
    `)).rows[0];

    assert.ok(counts.employers >= 25, `employers=${counts.employers}`);
    assert.ok(counts.jobs >= 80, `jobs=${counts.jobs}`);
    assert.ok(counts.rejected_jobs >= 1, `rejected_jobs=${counts.rejected_jobs}`);
    assert.ok(counts.students_with_avail >= 200, `students_with_avail=${counts.students_with_avail}`);
    assert.ok(counts.shifts >= 300, `shifts=${counts.shifts}`);
    assert.ok(counts.time_records >= 500, `time_records=${counts.time_records}`);
    assert.ok(counts.reports >= 3, `reports=${counts.reports}`);
    assert.ok(counts.payrolls >= 2, `payrolls=${counts.payrolls}`);
    assert.equal(counts.jobs_without_shifts, 0);
    assert.ok(counts.notifications >= 5 && counts.comments >= 5);
  } finally {
    await seedDb.close();
  }
});

test('WF10 student availability rejects invalid dayOfWeek and inverted time range', async () => {
  const badDay = await request('PUT', '/api/students/availability', {
    availability: [{ dayOfWeek: 8, startTime: '08:00', endTime: '12:00' }],
  }, studentToken);
  assert.equal(badDay.status, 400);

  const badTime = await request('PUT', '/api/students/availability', {
    availability: [{ dayOfWeek: 1, startTime: '14:00', endTime: '12:00' }],
  }, studentToken);
  assert.equal(badTime.status, 400);
});

test('WF11 student report rejects short description under 10 chars', async () => {
  const shortDesc = await request('POST', '/api/students/reports', {
    jobId,
    description: 'Quá ngắn',
  }, studentToken);
  assert.equal(shortDesc.status, 400);
});

test('WF12 admin payroll validates YYYY-MM format and returns 404 for unknown payroll id', async () => {
  const badPeriod = await request('GET', '/api/admin/payroll?period=2026-13', undefined, adminToken);
  assert.equal(badPeriod.status, 400);

  const badCalc = await request('POST', '/api/admin/payroll/calculate', { period: '202611' }, adminToken);
  assert.equal(badCalc.status, 400);

  const notFoundApprove = await request('PATCH', '/api/admin/payroll/999999/approve', {}, adminToken);
  assert.equal(notFoundApprove.status, 404);
});

test('WF13 rejected job application cannot claim shifts and removed job is hidden from public', async () => {
  const extraJobRes = await request('POST', '/api/jobs', {
    acceptTerms: true, categoryId,
    title: 'Tin kiểm thử từ chối ứng viên',
    description: 'Kiểm thử từ chối hồ sơ và gỡ tin tuyển dụng',
    location: 'Quận 3, TP.HCM',
    latitude: 10.7843,
    longitude: 106.6844,
    hourlyWage: 35000,
    headcount: 2,
    shifts: [{ workDate: tomorrow, startTime: '19:00', endTime: '21:00', neededWorkers: 1 }],
  }, employerToken);
  assert.equal(extraJobRes.status, 201);
  const extraJobId = extraJobRes.data.id;
  assert.equal((await request('PATCH', `/api/admin/jobs/${extraJobId}/review`, { decision: 'APPROVE' }, adminToken)).status, 200);

  const dateInfo = (await query('SELECT (CURRENT_DATE + 2)::text AS day')).rows[0];
  const shiftRes = await request('POST', `/api/jobs/${extraJobId}/shifts`, {
    workDate: dateInfo.day,
    startTime: '09:00',
    endTime: '12:00',
    neededWorkers: 2,
  }, employerToken);
  assert.equal(shiftRes.status, 201);

  const appRes = await request('POST', '/api/students/applications', { jobId: extraJobId, shiftIds: [shiftRes.data.id] }, studentToken);
  assert.equal(appRes.status, 201);

  const rejectRes = await request('PATCH', `/api/employer/applications/${appRes.data.id}`, {
    decision: 'TU_CHOI',
  }, employerToken);
  assert.equal(rejectRes.status, 200);
  const repeat = await request('PATCH', '/api/employer/applications/' + appRes.data.id, {
    decision:'DA_DUYET',
  },employerToken);
  assert.equal(repeat.status,409);

  const claimAfterReject = await request('POST', `/api/shifts/${shiftRes.data.id}/claim`, {}, studentToken);
  assert.equal(claimAfterReject.status, 403);

  const removeJob = await request('PATCH', `/api/admin/jobs/${extraJobId}/review`, {
    decision: 'REMOVE',
    reason: 'Gỡ tin kiểm thử',
  }, adminToken);
  assert.equal(removeJob.status, 200);
  assert.equal((await request('GET', `/api/jobs/${extraJobId}`)).status, 404);
});

test('WF14 student check-in rejects invalid coordinates and unknown shift claim', async () => {
  const badCoord = await request('POST', `/api/shifts/${claimMorningId}/check-in`, {
    latitude: 120,
    longitude: 106.7,
  }, studentToken);
  assert.equal(badCoord.status, 400);

  const unknownClaim = await request('POST', '/api/shifts/999999/check-in', {
    latitude: 10.7769,
    longitude: 106.7009,
  }, studentToken);
  assert.equal(unknownClaim.status, 404);
});

test('WF15 admin report review rejects empty conclusion and student cannot access admin analytics', async () => {
  const forbidden = await request('GET', '/api/admin/analytics', undefined, studentToken);
  assert.equal(forbidden.status, 403);

  const reports = await request('GET', '/api/admin/reports?status=CONFIRMED', undefined, adminToken);
  const reportId = reports.data.reports[0].id;
  const emptyConclusion = await request('PATCH', `/api/admin/reports/${reportId}/review`, {
    decision: 'DISMISSED',
    conclusion: '   ',
  }, adminToken);
  assert.equal(emptyConclusion.status, 400);
});
