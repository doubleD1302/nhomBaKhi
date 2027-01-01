const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler, validAvailability, validPhone } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');
const { HUY_TRUOC_GIO, GIO_VN, layLich } = require('../schedule');
const { guiThongBao, dsQuanTri, thongTinTin, rutGon } = require('../notify');
const { layBangCong, tongKet } = require('../timesheet');
const { layCanhBao } = require('../alerts');
const { docCachNhan, xacNhanNhanTien } = require('../payout');
const { dsNganHang } = require('../vietqr');

const router = express.Router();
router.use(xacThuc, choPhep('SINH_VIEN'));

router.get('/profile', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT u.ho_ten AS "fullName", u.sdt AS phone, p.truong AS school,
       p.nganh AS major, p.nam_hoc AS "studyYear", p.ky_nang AS skills, p.gioi_thieu AS bio,
       p.ngay_sinh::text AS "birthDate", p.khu_vuc AS area, p.luong_mong_muon AS "desiredWage",
       p.nhom_viec_ids AS "categoryIds"
     FROM nguoi_dung u JOIN ho_so_sinh_vien p ON p.nguoi_dung_id = u.id
     WHERE u.id = $1`,
    [req.nguoiDung.id],
  );
  if (!result.rows[0]) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ' });
  res.json(result.rows[0]);
}));

/** Phần tùy chọn của hồ sơ, dùng để gợi ý việc. Thiếu trường nào thì giữ nguyên trường đó. */
function docMongMuon(body, cu) {
  const moi = { ...cu };
  for (const truong of Object.keys(cu)) if (body[truong] !== undefined) moi[truong] = body[truong];
  if (moi.birthDate !== null) {
    const ngay = typeof moi.birthDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(moi.birthDate) ? new Date(`${moi.birthDate}T00:00:00Z`) : NaN;
    const tuoi15 = new Date(); tuoi15.setUTCFullYear(tuoi15.getUTCFullYear() - 15);
    if (!(ngay <= tuoi15) || ngay.toISOString().slice(0, 10) !== moi.birthDate || ngay.getUTCFullYear() < 1920) {
      return { loi: 'Ngày sinh không hợp lệ. Bạn cần đủ 15 tuổi.' };
    }
  }
  if (typeof moi.area !== 'string' || moi.area.trim().length > 120) return { loi: 'Khu vực tối đa 120 ký tự' };
  moi.area = moi.area.trim();
  if (moi.desiredWage !== null && (!Number.isInteger(moi.desiredWage) || moi.desiredWage < 1000 || moi.desiredWage > 10_000_000)) {
    return { loi: 'Mức lương mong muốn không hợp lệ' };
  }
  if (!Array.isArray(moi.categoryIds) || moi.categoryIds.length > 20 || !moi.categoryIds.every((id) => Number.isInteger(id) && id > 0)) {
    return { loi: 'Nhóm việc không hợp lệ' };
  }
  return moi;
}

router.patch('/profile', asyncHandler(async (req, res) => {
  const { fullName, phone, school, major, studyYear, skills, bio } = req.body;
  if (typeof fullName !== 'string' || !fullName.trim() || fullName.trim().length > 150 || !validPhone(phone)
      || !Number.isInteger(studyYear) || studyYear < 1 || studyYear > 10) {
    return res.status(400).json({ loi: 'Họ tên, số điện thoại hoặc năm học không hợp lệ' });
  }
  const { rows: [cu] } = await truyVan(
    `SELECT ngay_sinh::text AS "birthDate", khu_vuc AS area, luong_mong_muon AS "desiredWage", nhom_viec_ids AS "categoryIds"
     FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1`, [req.nguoiDung.id]);
  if (!cu) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ' });
  const mongMuon = docMongMuon(req.body, cu);
  if (mongMuon.loi) return res.status(400).json({ loi: mongMuon.loi });
  const result = await trongGiaoDich(async (client) => {
    const user = await client.query(
      'UPDATE nguoi_dung SET ho_ten = $2, sdt = $3 WHERE id = $1 AND vai_tro = $4 RETURNING id',
      [req.nguoiDung.id, fullName.trim(), String(phone || '').trim(), 'SINH_VIEN'],
    );
    if (!user.rows[0]) return false;
    await client.query(
      `UPDATE ho_so_sinh_vien SET truong = $2, nganh = $3, nam_hoc = $4,
       ky_nang = $5, gioi_thieu = $6, ngay_sinh = $7::date, khu_vuc = $8, luong_mong_muon = $9,
       nhom_viec_ids = ARRAY(SELECT id FROM nhom_viec WHERE id = ANY($10::int[]) ORDER BY id)
       WHERE nguoi_dung_id = $1`,
      [req.nguoiDung.id, String(school || ''), String(major || ''), studyYear,
        String(skills || ''), String(bio || ''), mongMuon.birthDate, mongMuon.area, mongMuon.desiredWage, mongMuon.categoryIds],
    );
    return true;
  });
  if (!result) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ' });
  res.json({ message: 'Đã cập nhật hồ sơ' });
}));

router.get('/availability', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT a.thu_trong_tuan AS "dayOfWeek", a.gio_bat_dau AS "startTime",
       a.gio_ket_thuc AS "endTime"
     FROM khung_gio_ranh a JOIN ho_so_sinh_vien p ON p.id = a.sinh_vien_id
     WHERE p.nguoi_dung_id = $1 ORDER BY a.thu_trong_tuan, a.gio_bat_dau`,
    [req.nguoiDung.id],
  );
  res.json({ availability: result.rows });
}));

router.put('/availability', asyncHandler(async (req, res) => {
  const availability = req.body.availability;
  if (!validAvailability(availability)) {
    return res.status(400).json({ loi: 'Danh sách khung giờ không hợp lệ' });
  }
  await trongGiaoDich(async (client) => {
    await client.query(
      `DELETE FROM khung_gio_ranh a USING ho_so_sinh_vien p
       WHERE a.sinh_vien_id = p.id AND p.nguoi_dung_id = $1`,
      [req.nguoiDung.id],
    );
    for (const item of availability) {
      await client.query(
        `INSERT INTO khung_gio_ranh (sinh_vien_id, thu_trong_tuan, gio_bat_dau, gio_ket_thuc)
         SELECT id, $2, $3, $4 FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1
         ON CONFLICT DO NOTHING`,
        [req.nguoiDung.id, item.dayOfWeek, item.startTime, item.endTime],
      );
    }
  });
  res.json({ message: 'Đã cập nhật khung giờ rảnh' });
}));

/** Kiểm tra các ca sinh viên chọn khi ứng tuyển. Trả về câu báo lỗi hoặc null. */
function loiChonCa(lich, daChon) {
  const conCho = lich.filter((ca) => ca.claimedWorkers < ca.neededWorkers);
  // Tin đã hết chỗ ở mọi ca thì vẫn được nộp đơn, chờ nhà tuyển dụng mở ca mới.
  if (daChon.length === 0) return conCho.length ? 'Chọn ít nhất một ca bạn có thể làm' : null;
  const chon = daChon.map((id) => conCho.find((ca) => ca.id === id));
  if (chon.includes(undefined)) return 'Có ca đã đủ người hoặc không còn mở. Tải lại tin và chọn lại.';
  if (chon.some((ca) => ca.conflicts)) return 'Có ca trùng với lịch bạn đã nhận';
  const giaoNhau = chon.some((a, i) => chon.slice(i + 1).some((b) => a.workDate === b.workDate
    && a.startTime < b.endTime && b.startTime < a.endTime));
  return giaoNhau ? 'Các ca bạn chọn đang trùng giờ nhau' : null;
}

// Ứng tuyển kèm các ca muốn làm. Các ca này được xếp khi nhà tuyển dụng duyệt đơn.
router.post('/applications', asyncHandler(async (req, res) => {
  const { jobId, shiftIds = [] } = req.body;
  if (!Array.isArray(shiftIds) || !shiftIds.every(Number.isInteger)) {
    return res.status(400).json({ loi: 'Danh sách ca không hợp lệ' });
  }
  const ketQua = await trongGiaoDich(async (client) => {
    const { rows: [don] } = await client.query(
      `INSERT INTO ung_tuyen (tin_id, sinh_vien_id)
       SELECT j.id, p.id FROM tin_tuyen_dung j
       JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       JOIN ho_so_sinh_vien p ON p.nguoi_dung_id = $2
       WHERE j.id = $1 AND j.trang_thai_duyet = 'DA_DUYET'
         AND e.trang_thai_duyet = 'DA_DUYET' AND e.da_xac_minh = TRUE
         AND NOT EXISTS (SELECT 1 FROM chan_ntd WHERE ntd_id=e.id AND sinh_vien_id=p.id)
       RETURNING id, tin_id AS "jobId", sinh_vien_id, trang_thai AS status, ung_tuyen_luc AS "appliedAt"`,
      [jobId, req.nguoiDung.id]);
    if (!don) return { code: 404, loi: 'Không tìm thấy tin đã được duyệt' };
    const { sinh_vien_id: sinhVienId, ...phanHoi } = don;
    const daChon = [...new Set(shiftIds)];
    const lich = await layLich((sql, params) => client.query(sql, params), [don.jobId], sinhVienId, true);
    const sai = loiChonCa(lich.get(don.jobId), daChon);
    if (sai) {
      await client.query('DELETE FROM ung_tuyen WHERE id = $1', [don.id]);
      return { code: 400, loi: sai };
    }
    await client.query(
      'INSERT INTO ung_tuyen_ca (ung_tuyen_id, ca_id) SELECT $1, unnest($2::int[])', [don.id, daChon]);
    const tin = await thongTinTin(client, don.jobId);
    const { rows: [nguoi] } = await client.query('SELECT ho_ten AS ten FROM nguoi_dung WHERE id = $1', [req.nguoiDung.id]);
    await guiThongBao(client, [tin.ownerId], {
      nguoiGui: req.nguoiDung.id, loai: 'UNG_TUYEN', tinId: tin.id, tieuDe: 'Có đơn ứng tuyển mới',
      noiDung: `${nguoi.ten} ứng tuyển ${tin.title}${daChon.length ? `, chọn ${daChon.length} ca` : ''}`,
    });
    return { ...phanHoi, shiftIds: daChon };
  });
  if (ketQua.loi) return res.status(ketQua.code).json({ loi: ketQua.loi });
  res.status(201).json(ketQua);
}));

router.get('/applications', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT a.id, a.tin_id AS "jobId", j.tieu_de AS title, e.ten_cong_ty AS company,
       a.trang_thai AS status, a.ung_tuyen_luc AS "appliedAt",
       (SELECT COUNT(*)::int FROM ung_tuyen_ca k WHERE k.ung_tuyen_id = a.id) AS "shiftCount"
     FROM ung_tuyen a JOIN ho_so_sinh_vien p ON p.id = a.sinh_vien_id
     JOIN tin_tuyen_dung j ON j.id = a.tin_id JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE p.nguoi_dung_id = $1 ORDER BY a.ung_tuyen_luc DESC`,
    [req.nguoiDung.id],
  );
  res.json(result.rows);
}));

// Rút đơn khi chưa ai xử lý. Rút xong có thể nộp lại với ca khác.
router.delete('/applications/:id', asyncHandler(async (req, res) => {
  const daRut = await trongGiaoDich(async (client) => {
    const { rows: [don] } = await client.query(
      `DELETE FROM ung_tuyen a USING ho_so_sinh_vien p, nguoi_dung u
       WHERE a.id = $1 AND p.id = a.sinh_vien_id AND u.id = p.nguoi_dung_id AND u.id = $2
         AND a.trang_thai = 'CHO_DUYET' RETURNING a.tin_id, u.ho_ten AS ten`,
      [req.params.id, req.nguoiDung.id]);
    if (!don) return false;
    const tin = await thongTinTin(client, don.tin_id);
    await guiThongBao(client, [tin.ownerId], {
      nguoiGui: req.nguoiDung.id, loai: 'UNG_TUYEN', tinId: tin.id,
      tieuDe: `${don.ten} đã rút đơn`, noiDung: tin.title,
    });
    return true;
  });
  if (!daRut) return res.status(409).json({ loi: 'Chỉ rút được đơn đang chờ duyệt' });
  res.status(204).end();
}));

router.put('/saved/:jobId', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `INSERT INTO tin_da_luu (sinh_vien_id, tin_id)
     SELECT p.id, j.id FROM ho_so_sinh_vien p, tin_tuyen_dung j
     WHERE p.nguoi_dung_id = $1 AND j.id = $2 AND j.trang_thai_duyet = 'DA_DUYET'
     ON CONFLICT (sinh_vien_id, tin_id) DO UPDATE SET tin_id = EXCLUDED.tin_id RETURNING tin_id`,
    [req.nguoiDung.id, req.params.jobId]);
  if (!result.rows[0]) return res.status(404).json({ loi: 'Không tìm thấy tin tuyển dụng' });
  res.json({ saved: true });
}));

router.delete('/saved/:jobId', asyncHandler(async (req, res) => {
  await truyVan(
    `DELETE FROM tin_da_luu d USING ho_so_sinh_vien p
     WHERE d.sinh_vien_id = p.id AND p.nguoi_dung_id = $1 AND d.tin_id = $2`,
    [req.nguoiDung.id, req.params.jobId]);
  res.status(204).end();
}));

router.post('/reports', asyncHandler(async (req, res) => {
  const description = typeof req.body.description === 'string' ? req.body.description.trim() : '';
  if (!Number.isInteger(Number(req.body.jobId)) || description.length < 10) {
    return res.status(400).json({ loi: 'Tin tuyển dụng hoặc nội dung báo cáo không hợp lệ' });
  }
  const baoCao = await trongGiaoDich(async (client) => {
    const { rows: [moi] } = await client.query(
      `INSERT INTO bao_cao_lua_dao (tin_id, nguoi_bao_id, noi_dung, bang_chung_url)
       SELECT id, $2, $3, $4 FROM tin_tuyen_dung WHERE id = $1
       RETURNING id, tin_id, trang_thai AS status`,
      [req.body.jobId, req.nguoiDung.id, description, req.body.evidenceUrl || null]);
    if (!moi) return null;
    const tin = await thongTinTin(client, moi.tin_id);
    await guiThongBao(client, await dsQuanTri(client), {
      nguoiGui: req.nguoiDung.id, loai: 'BAO_CAO', tinId: tin.id,
      tieuDe: 'Báo cáo lừa đảo mới', noiDung: `${tin.title}: ${rutGon(description)}`,
    });
    return { id: moi.id, status: moi.status };
  });
  if (!baoCao) return res.status(404).json({ loi: 'Không tìm thấy tin tuyển dụng' });
  res.status(201).json(baoCao);
}));

router.get('/my-shifts', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT n.id, j.tieu_de AS title, s.ngay::text AS "workDate",
       s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime",
       j.dia_diem AS location, j.vi_do AS latitude, j.kinh_do AS longitude,
       j.luong_theo_gio AS "hourlyWage",
       c.trang_thai_duyet AS "timeRecordStatus",
       c.check_in_luc AS "checkInAt", c.check_out_luc AS "checkOutAt",
       c.so_gio AS "totalHours", j.id AS "jobId",
       (s.ngay + s.gio_bat_dau) >= ${GIO_VN} + make_interval(hours => $2::int)
         AND c.id IS NULL AS "canCancel"
     FROM nhan_ca n JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id
     JOIN ca_lam_viec s ON s.id = n.ca_id JOIN tin_tuyen_dung j ON j.id = s.tin_id
     LEFT JOIN cham_cong c ON c.nhan_ca_id = n.id
     WHERE p.nguoi_dung_id = $1 AND n.trang_thai = 'DA_NHAN' ORDER BY s.ngay, s.gio_bat_dau`,
    [req.nguoiDung.id, HUY_TRUOC_GIO],
  );
  // Vi phạm, tiền công tạm tính và quyền giải trình lấy từ bảng công chung.
  const congs = await layBangCong({ query: truyVan }, { sinhVien: req.nguoiDung.id, nguoiXem: req.nguoiDung.id });
  const theoCa = new Map(congs.map((cong) => [cong.claimId, cong]));
  res.json(result.rows.map((ca) => {
    const { state, violations, pay, explanation, rejectReason, disputed, myStars, ended, reviewStatus } = theoCa.get(ca.id);
    return {
      ...ca, state, violations, pay, explanation, rejectReason, myStars,
      canExplain: Boolean(ca.checkInAt) && reviewStatus !== 'DA_DUYET' && !disputed
        && (reviewStatus === 'TU_CHOI' || (violations.length > 0 && !explanation)),
      canRate: Boolean(ca.checkInAt) && ended && !myStars,
    };
  }));
}));

// Thu nhập tạm tính của một tháng, tính từ các ca chứ không chờ chốt lương.
router.get('/income', asyncHandler(async (req, res) => {
  const ky = req.query.period;
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(ky || '')) {
    return res.status(400).json({ loi: 'Kỳ lương phải theo định dạng YYYY-MM' });
  }
  const congs = await layBangCong({ query: truyVan }, { sinhVien: req.nguoiDung.id, ky });
  const sapToi = congs.filter((cong) => cong.state === 'SAP_TOI');
  const soGio = (cong) => (Date.parse(`1970-01-01T${cong.endTime}Z`) - Date.parse(`1970-01-01T${cong.startTime}Z`)) / 3_600_000;
  res.json({
    period: ky, ...tongKet(congs.filter((cong) => cong.state !== 'SAP_TOI')),
    upcomingShifts: sapToi.length,
    upcomingPay: Math.round(sapToi.reduce((tong, cong) => tong + soGio(cong) * cong.hourlyWage, 0)),
  });
}));

router.get('/payroll', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT b.id, b.ky AS period, b.tong_gio AS "totalHours",
       b.tong_tien AS "totalAmount", b.trang_thai AS status, e.ten_cong_ty AS company,
       b.da_tra_luc AS "paidAt", b.cach_tra AS "paidMethod", b.nhan_luc AS "receivedAt"
     FROM bang_luong b JOIN ho_so_sinh_vien p ON p.id = b.sinh_vien_id
     JOIN nha_tuyen_dung e ON e.id = b.ntd_id
     WHERE p.nguoi_dung_id = $1 ORDER BY b.ky DESC`,
    [req.nguoiDung.id],
  );
  res.json(result.rows);
}));

// Hỏi lại sau khi nhà tuyển dụng đánh dấu đã trả: { received: true } là đã nhận, false là chưa thấy tiền.
router.post('/payroll/:id/received', asyncHandler(async (req, res) => {
  const { received } = req.body;
  if (typeof received !== 'boolean') return res.status(400).json({ loi: 'Chọn đã nhận hoặc chưa nhận' });
  const xong = await trongGiaoDich((client) => xacNhanNhanTien(client, {
    id: req.params.id, sinhVien: req.nguoiDung.id, daNhan: received }));
  if (!xong) return res.status(409).json({ loi: 'Kỳ lương chưa được trả hoặc bạn đã xác nhận' });
  res.json(xong);
}));

router.get('/banks', (req, res) => res.json(dsNganHang().map(([, ten]) => ten)));

router.get('/payout', asyncHandler(async (req, res) => {
  const { rows: [cach] } = await truyVan(
    `SELECT cach_nhan_tien AS method, noi_nhan_tien AS provider, so_tai_khoan AS account, chu_tai_khoan AS holder
     FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1`, [req.nguoiDung.id]);
  if (!cach) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ' });
  res.json(cach);
}));

router.put('/payout', asyncHandler(async (req, res) => {
  const cach = docCachNhan(req.body);
  if (cach.loi) return res.status(400).json({ loi: cach.loi });
  await truyVan(
    `UPDATE ho_so_sinh_vien SET cach_nhan_tien = $2, noi_nhan_tien = $3, so_tai_khoan = $4, chu_tai_khoan = $5
     WHERE nguoi_dung_id = $1`, [req.nguoiDung.id, cach.method, cach.provider, cach.account, cach.holder]);
  res.json(cach);
}));

router.get('/alerts', asyncHandler(async (req, res) => {
  res.json({ alerts: await layCanhBao({ query: truyVan }, req.nguoiDung.id) });
}));

router.get('/blocked', asyncHandler(async (req,res) => {
  const result = await truyVan(
    `SELECT e.id, e.ten_cong_ty AS company FROM chan_ntd b JOIN nha_tuyen_dung e ON e.id=b.ntd_id
     JOIN ho_so_sinh_vien p ON p.id=b.sinh_vien_id WHERE p.nguoi_dung_id=$1 ORDER BY e.ten_cong_ty`,
    [req.nguoiDung.id]);
  res.json(result.rows);
}));

router.post('/blocked', asyncHandler(async (req,res) => {
  const result = await truyVan(
    `INSERT INTO chan_ntd (sinh_vien_id,ntd_id)
     SELECT p.id,j.ntd_id FROM ho_so_sinh_vien p CROSS JOIN tin_tuyen_dung j
     WHERE p.nguoi_dung_id=$1 AND j.id=$2 ON CONFLICT DO NOTHING RETURNING ntd_id`,
    [req.nguoiDung.id, req.body.jobId]);
  res.json({ blocked: true, changed: result.rows.length > 0 });
}));

router.delete('/blocked/:id', asyncHandler(async (req,res) => {
  await truyVan(`DELETE FROM chan_ntd b USING ho_so_sinh_vien p
    WHERE b.sinh_vien_id=p.id AND p.nguoi_dung_id=$1 AND b.ntd_id=$2`,[req.nguoiDung.id,req.params.id]);
  res.status(204).end();
}));

module.exports = router;
