const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler, isValidCoordinate } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');
const { CA_CON_MO, CA_XOA_DUOC, khopLichRanh, loiCa, loiLich, layLich, themCa, moTaCa } = require('../schedule');
const { guiThongBao, dsQuanTri, thongTinTin } = require('../notify');
const { diemTrungBinh, soDanhGia } = require('../timesheet');
const { goiY } = require('../suggest');

const router = express.Router();

// Tin chỉ công khai khi cả tin và doanh nghiệp đều đã duyệt, và sinh viên $1 không chặn doanh nghiệp.
const TIN_CONG_KHAI = `j.trang_thai_duyet = 'DA_DUYET' AND e.trang_thai_duyet = 'DA_DUYET'
  AND e.da_xac_minh AND u.trang_thai = 'HOAT_DONG'
  AND NOT EXISTS (SELECT 1 FROM chan_ntd b WHERE b.ntd_id = e.id AND b.sinh_vien_id = $1::int)`;
// Danh sách và trang chi tiết dùng chung một bộ cột. $1 là mã hồ sơ sinh viên, hoặc NULL.
const CHON_TIN = `SELECT j.id, j.tieu_de AS title, j.mo_ta AS description, j.dia_diem AS location,
    j.vi_do AS latitude, j.kinh_do AS longitude,
    j.luong_theo_gio AS "hourlyWage", j.so_luong AS headcount, j.tao_luc AS "createdAt",
    c.id AS "categoryId", c.ten AS category, e.ten_cong_ty AS company, e.da_xac_minh AS verified,
    ${diemTrungBinh('e.nguoi_dung_id')} AS "companyRating", ${soDanhGia('e.nguoi_dung_id')} AS "companyRatingCount",
    j.ly_do_gan_co IS NOT NULL AS flagged,
    (SELECT COUNT(*)::int FROM binh_luan b LEFT JOIN binh_luan cha ON cha.id = b.cha_id
      WHERE b.tin_id = j.id AND NOT b.da_an AND NOT COALESCE(cha.da_an, FALSE)) AS "commentCount",
    EXISTS (SELECT 1 FROM tin_da_luu d WHERE d.tin_id = j.id AND d.sinh_vien_id = $1::int) AS saved,
    (SELECT a.trang_thai FROM ung_tuyen a WHERE a.tin_id = j.id AND a.sinh_vien_id = $1::int) AS "applicationStatus"
  FROM tin_tuyen_dung j
  JOIN nha_tuyen_dung e ON e.id = j.ntd_id
  JOIN nguoi_dung u ON u.id = e.nguoi_dung_id
  JOIN nhom_viec c ON c.id = j.nhom_id`;

/** Khách vẫn xem được tin. Có token thì phải là token đúng. */
const dangNhapNeuCo = (req, res, next) => (req.get('authorization') ? xacThuc(req, res, next) : next());

async function maSinhVien(nguoiDung) {
  if (nguoiDung?.vaiTro !== 'SINH_VIEN') return null;
  const { rows } = await truyVan('SELECT id FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1', [nguoiDung.id]);
  return rows[0]?.id ?? null;
}

router.get('/categories', asyncHandler(async (req, res) => {
  const result = await truyVan('SELECT id, ten AS name FROM nhom_viec ORDER BY ten');
  res.json(result.rows);
}));

router.get('/', dangNhapNeuCo, asyncHandler(async (req, res) => {
  const { area = '', category, minWage, schedule, saved } = req.query;
  const sinhVienId = await maSinhVien(req.nguoiDung);
  const params = [sinhVienId];
  let where = TIN_CONG_KHAI;
  if (area) {
    params.push(`%${String(area).slice(0, 100)}%`);
    where += ` AND j.dia_diem ILIKE $${params.length}`;
  }
  if (category !== undefined) {
    const categoryId = Number(category);
    if (!Number.isInteger(categoryId) || categoryId < 1) return res.status(400).json({ loi: 'Nhóm việc không hợp lệ' });
    params.push(categoryId);
    where += ` AND j.nhom_id = $${params.length}`;
  }
  if (minWage !== undefined) {
    const wage = Number(minWage);
    if (!Number.isFinite(wage) || wage < 0) return res.status(400).json({ loi: 'Mức lương không hợp lệ' });
    params.push(wage);
    where += ` AND j.luong_theo_gio >= $${params.length}`;
  }
  if (schedule === 'true' || saved === 'true') {
    if (!req.nguoiDung) return res.status(401).json({ loi: 'Cần đăng nhập để dùng bộ lọc này' });
    if (!sinhVienId) return res.status(403).json({ loi: 'Chỉ sinh viên mới dùng được bộ lọc này' });
  }
  if (schedule === 'true') {
    where += ` AND EXISTS (SELECT 1 FROM ca_lam_viec s WHERE s.tin_id = j.id AND ${CA_CON_MO}
      AND s.so_nguoi_da_nhan < s.so_nguoi_can AND ${khopLichRanh('$1::int')})`;
  }
  if (saved === 'true') {
    where += ' AND EXISTS (SELECT 1 FROM tin_da_luu d WHERE d.tin_id = j.id AND d.sinh_vien_id = $1::int)';
  }
  const { rows } = await truyVan(`${CHON_TIN} WHERE ${where} ORDER BY j.tao_luc DESC, j.id DESC LIMIT 100`, params);
  const lich = await layLich(truyVan, rows.map((tin) => tin.id), sinhVienId, true);
  res.json(rows.map((tin) => ({ ...tin, shifts: lich.get(tin.id) })));
}));

router.get('/employer/mine', xacThuc, choPhep('NHA_TUYEN_DUNG'), asyncHandler(async (req, res) => {
  const { rows } = await truyVan(
    `SELECT j.id, j.tieu_de AS title, j.trang_thai_duyet AS status, j.dia_diem AS location,
       j.luong_theo_gio AS "hourlyWage", j.ly_do_tu_choi AS "rejectionReason",
       j.ly_do_gan_co AS "flagReason", j.tao_luc AS "createdAt",
       (SELECT COUNT(*)::int FROM ung_tuyen a WHERE a.tin_id = j.id) AS "applicationCount",
       (SELECT COUNT(*)::int FROM binh_luan b LEFT JOIN binh_luan cha ON cha.id = b.cha_id
         WHERE b.tin_id = j.id AND NOT b.da_an AND NOT COALESCE(cha.da_an, FALSE)) AS "commentCount"
     FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE e.nguoi_dung_id = $1 ORDER BY j.tao_luc DESC, j.id DESC`,
    [req.nguoiDung.id],
  );
  const lich = await layLich(truyVan, rows.map((tin) => tin.id));
  res.json(rows.map((tin) => ({ ...tin, shifts: lich.get(tin.id) })));
}));

// Việc hợp với sinh viên: lịch rảnh, nhóm việc, khu vực và lương mong muốn. Luật chấm điểm ở suggest.js.
router.get('/suggested', xacThuc, choPhep('SINH_VIEN'), asyncHandler(async (req, res) => {
  const { rows: [hoSo] } = await truyVan(
    `SELECT p.id, p.khu_vuc AS area, p.luong_mong_muon AS "desiredWage", p.nhom_viec_ids AS "categoryIds",
       EXISTS (SELECT 1 FROM khung_gio_ranh r WHERE r.sinh_vien_id = p.id) AS "hasAvailability"
     FROM ho_so_sinh_vien p WHERE p.nguoi_dung_id = $1`, [req.nguoiDung.id]);
  if (!hoSo) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ' });
  const { rows } = await truyVan(
    `${CHON_TIN} WHERE ${TIN_CONG_KHAI} AND EXISTS (SELECT 1 FROM ca_lam_viec s WHERE s.tin_id = j.id AND ${CA_CON_MO})
     ORDER BY j.tao_luc DESC, j.id DESC LIMIT 300`, [hoSo.id]);
  const lich = await layLich(truyVan, rows.map((tin) => tin.id), hoSo.id, true);
  res.json({
    jobs: goiY(rows.map((tin) => ({ ...tin, shifts: lich.get(tin.id) })), hoSo),
    // Chưa có gì để so thì app mời sinh viên điền, thay vì hiện danh sách trống.
    needsProfile: !hoSo.hasAvailability && hoSo.categoryIds.length === 0,
  });
}));

router.get('/:id', dangNhapNeuCo, asyncHandler(async (req, res) => {
  const sinhVienId = await maSinhVien(req.nguoiDung);
  const { rows: [tin] } = await truyVan(`${CHON_TIN} WHERE j.id = $2 AND ${TIN_CONG_KHAI}`, [sinhVienId, req.params.id]);
  if (!tin) return res.status(404).json({ loi: 'Không tìm thấy tin tuyển dụng' });
  const lich = await layLich(truyVan, [tin.id], sinhVienId, true);
  res.json({ ...tin, shifts: lich.get(tin.id) });
}));

// Đăng tin: tin và lịch làm được ghi trong cùng một giao dịch, nên không bao giờ có tin thiếu lịch.
router.post('/', xacThuc, choPhep('NHA_TUYEN_DUNG'), asyncHandler(async (req, res) => {
  const { categoryId, title, description, location, latitude, longitude, hourlyWage, headcount, shifts } = req.body;
  if (req.body.acceptTerms !== true) return res.status(400).json({loi:'Cần đồng ý điều khoản đăng tin'});
  const positiveInt = n => Number.isInteger(n) && n > 0 && n <= 2147483647;
  if (typeof title !== 'string' || !title.trim() || typeof description !== 'string'
      || !description.trim() || typeof location !== 'string' || !location.trim()
      || !positiveInt(categoryId) || !isValidCoordinate(latitude, longitude)
      || !positiveInt(hourlyWage) || !positiveInt(headcount)) {
    return res.status(400).json({ loi: 'Thông tin tin tuyển dụng không hợp lệ' });
  }
  const saiLich = loiLich(shifts);
  if (saiLich) return res.status(400).json({ loi: saiLich });

  const tin = await trongGiaoDich(async (client) => {
    const { rows: [moi] } = await client.query(
      `INSERT INTO tin_tuyen_dung
         (ntd_id, nhom_id, tieu_de, mo_ta, dia_diem, vi_do, kinh_do, luong_theo_gio, so_luong, dong_y_luc)
       SELECT e.id, $2, $3, $4, $5, $6, $7, $8, $9, CURRENT_TIMESTAMP
       FROM nha_tuyen_dung e
       WHERE e.nguoi_dung_id = $1 AND e.trang_thai_duyet = 'DA_DUYET'
         AND e.da_xac_minh = TRUE
       RETURNING id, trang_thai_duyet AS status`,
      [req.nguoiDung.id, categoryId, title.trim(), description.trim(), location.trim(), latitude, longitude, hourlyWage, headcount],
    );
    if (!moi) return null;
    for (const ca of shifts) await themCa(client, moi.id, ca);
    await guiThongBao(client, await dsQuanTri(client), {
      nguoiGui: req.nguoiDung.id, loai: 'TIN_DANG', tinId: moi.id,
      tieuDe: 'Tin mới chờ duyệt', noiDung: `${title.trim()}, ${shifts.length} ca làm`,
    });
    return { ...moi, shiftCount: shifts.length };
  });
  if (!tin) return res.status(403).json({ loi: 'Nhà tuyển dụng cần được xác minh trước khi đăng tin' });
  res.status(201).json(tin);
}));

// Mở thêm ca cho tin đã đăng. Sinh viên đã trúng tuyển được báo để đăng ký.
router.post('/:jobId/shifts', xacThuc, choPhep('NHA_TUYEN_DUNG'), asyncHandler(async (req, res) => {
  const ca = req.body;
  const sai = loiCa(ca);
  if (sai) return res.status(400).json({ loi: sai });
  const moi = await trongGiaoDich(async (client) => {
    const { rows } = await client.query(
      `SELECT j.id FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       WHERE j.id = $1 AND e.nguoi_dung_id = $2 AND j.trang_thai_duyet IN ('CHO_DUYET', 'DA_DUYET')
         AND e.trang_thai_duyet = 'DA_DUYET' AND e.da_xac_minh FOR UPDATE OF j`,
      [req.params.jobId, req.nguoiDung.id]);
    if (!rows[0]) return { code: 404, loi: 'Không tìm thấy tin của nhà tuyển dụng' };
    const trung = await client.query(
      'SELECT 1 FROM ca_lam_viec WHERE tin_id = $1 AND ngay = $2 AND gio_bat_dau = $3 AND gio_ket_thuc = $4',
      [rows[0].id, ca.workDate, ca.startTime, ca.endTime]);
    if (trung.rows[0]) return { code: 409, loi: 'Tin này đã có ca đúng giờ đó' };
    const tao = await themCa(client, rows[0].id, ca);
    const tin = await thongTinTin(client, rows[0].id);
    const { rows: nhanVien } = await client.query(
      `SELECT p.nguoi_dung_id AS id FROM ung_tuyen a JOIN ho_so_sinh_vien p ON p.id = a.sinh_vien_id
       WHERE a.tin_id = $1 AND a.trang_thai = 'DA_DUYET'`, [tin.id]);
    await guiThongBao(client, nhanVien.map((nguoi) => nguoi.id), {
      nguoiGui: req.nguoiDung.id, loai: 'CA_LAM', tinId: tin.id, tieuDe: 'Có ca mới để nhận',
      noiDung: `${tin.title}, ${moTaCa(ca)}`,
    });
    return tao;
  });
  if (moi.loi) return res.status(moi.code).json({ loi: moi.loi });
  res.status(201).json(moi);
}));

// Chủ tin gỡ một ca chưa có ai nhận.
router.delete('/:jobId/shifts/:shiftId', xacThuc, choPhep('NHA_TUYEN_DUNG'), asyncHandler(async (req, res) => {
  const { rows } = await truyVan(
    `DELETE FROM ca_lam_viec s USING tin_tuyen_dung j, nha_tuyen_dung e
     WHERE s.id = $2 AND s.tin_id = $1 AND j.id = s.tin_id AND e.id = j.ntd_id AND e.nguoi_dung_id = $3
       AND ${CA_XOA_DUOC}
     RETURNING s.id`, [req.params.jobId, req.params.shiftId, req.nguoiDung.id]);
  if (!rows[0]) return res.status(409).json({ loi: 'Chỉ xóa được ca chưa bắt đầu, chưa ai nhận, và tin phải còn ít nhất một ca' });
  res.status(204).end();
}));

module.exports = router;
