const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler, validPhone, validLicense } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');
const { GIO_VN, moTaCa, nhanCa } = require('../schedule');
const { diemTrungBinh, soDanhGia } = require('../timesheet');
const { guiThongBao, dsQuanTri, thongTinTin } = require('../notify');

const router = express.Router();
router.use(xacThuc, choPhep('NHA_TUYEN_DUNG'));

router.get('/profile', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT e.ten_cong_ty AS "companyName", e.ma_so_thue AS "taxCode",
       e.dia_chi AS address, e.giay_phep_url AS "licenseUrl",
       e.trang_thai_duyet AS status, e.da_xac_minh AS verified, e.ly_do_tu_choi AS "rejectionReason",
       u.ho_ten AS "contactName", u.sdt AS phone
     FROM nha_tuyen_dung e JOIN nguoi_dung u ON u.id = e.nguoi_dung_id
     WHERE u.id = $1`,
    [req.nguoiDung.id],
  );
  if (!result.rows[0]) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ nhà tuyển dụng' });
  res.json(result.rows[0]);
}));

router.patch('/profile', asyncHandler(async (req, res) => {
  const { companyName, taxCode, address, licenseUrl, contactName, phone } = req.body;
  if (typeof companyName !== 'string' || !companyName.trim()
      || typeof taxCode !== 'string' || !taxCode.trim()
      || typeof address !== 'string' || !address.trim()
      || !validLicense(licenseUrl) || !validPhone(phone)
      || typeof contactName !== 'string' || !contactName.trim() || contactName.trim().length > 150) {
    return res.status(400).json({ loi: 'Thông tin công ty hoặc URL giấy phép không hợp lệ' });
  }
  await trongGiaoDich(async (client) => {
    await client.query(
      `UPDATE nha_tuyen_dung SET ten_cong_ty = $2, ma_so_thue = $3,
       dia_chi = $4, giay_phep_url = $5, trang_thai_duyet = 'CHO_DUYET',
       da_xac_minh = FALSE, ly_do_tu_choi = NULL WHERE nguoi_dung_id = $1`,
      [req.nguoiDung.id, companyName.trim(), taxCode.trim(), address.trim(), licenseUrl.trim()],
    );
    await client.query(
      'UPDATE nguoi_dung SET ho_ten = $2, sdt = $3 WHERE id = $1',
      [req.nguoiDung.id, contactName.trim(), String(phone || '').trim()],
    );
    await guiThongBao(client, await dsQuanTri(client), {
      nguoiGui: req.nguoiDung.id, loai: 'CONG_TY',
      tieuDe: 'Doanh nghiệp chờ xác minh', noiDung: companyName.trim(),
    });
  });
  res.json({ message: 'Đã lưu hồ sơ và gửi yêu cầu xác minh' });
}));

router.get('/applications', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT a.id, a.trang_thai AS status, a.ung_tuyen_luc AS "appliedAt",
       u.id AS "studentId", u.ho_ten AS "studentName", u.email,
       p.truong AS school, p.nganh AS major, p.ky_nang AS skills, j.tieu_de AS title, j.id AS "jobId",
       ${diemTrungBinh('u.id')} AS rating, ${soDanhGia('u.id')} AS "ratingCount",
       (SELECT COUNT(*)::int FROM nhan_ca n JOIN cham_cong c ON c.nhan_ca_id = n.id
         WHERE n.sinh_vien_id = p.id AND c.check_out_luc IS NOT NULL) AS "completedShifts",
       (SELECT COUNT(*)::int FROM nhan_ca n JOIN ca_lam_viec k ON k.id = n.ca_id
         WHERE n.sinh_vien_id = p.id AND n.trang_thai = 'DA_NHAN' AND (k.ngay + k.gio_ket_thuc) < ${GIO_VN}
           AND NOT EXISTS (SELECT 1 FROM cham_cong c WHERE c.nhan_ca_id = n.id)) AS "absentShifts",
       COALESCE((SELECT json_agg(json_build_object('id', s.id, 'workDate', s.ngay::text,
           'startTime', s.gio_bat_dau, 'endTime', s.gio_ket_thuc,
           'neededWorkers', s.so_nguoi_can, 'claimedWorkers', s.so_nguoi_da_nhan)
           ORDER BY s.ngay, s.gio_bat_dau)
         FROM ung_tuyen_ca k JOIN ca_lam_viec s ON s.id = k.ca_id WHERE k.ung_tuyen_id = a.id), '[]') AS shifts
     FROM ung_tuyen a JOIN tin_tuyen_dung j ON j.id = a.tin_id
     JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     JOIN ho_so_sinh_vien p ON p.id = a.sinh_vien_id
     JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
     WHERE e.nguoi_dung_id = $1 ORDER BY a.ung_tuyen_luc DESC`,
    [req.nguoiDung.id],
  );
  res.json(result.rows);
}));

router.patch('/applications/:id', asyncHandler(async (req, res) => {
  const decision = req.body.decision;
  if (!['DA_DUYET', 'TU_CHOI'].includes(decision)) {
    return res.status(400).json({ loi: 'Quyết định phải là DA_DUYET hoặc TU_CHOI' });
  }
  const ketQua = await trongGiaoDich(async (client) => {
    const { rows: [don] } = await client.query(
      `UPDATE ung_tuyen a SET trang_thai = $3
       FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       WHERE a.tin_id = j.id AND a.id = $1 AND e.nguoi_dung_id = $2
         AND a.trang_thai = 'CHO_DUYET'
         AND ($3 = 'TU_CHOI' OR (j.trang_thai_duyet = 'DA_DUYET'
              AND e.trang_thai_duyet = 'DA_DUYET' AND e.da_xac_minh))
       RETURNING a.id, a.trang_thai AS status, a.tin_id, a.sinh_vien_id`,
      [req.params.id, req.nguoiDung.id, decision]);
    if (!don) return null;
    const tin = await thongTinTin(client, don.tin_id);
    const { rows: [sinhVien] } = await client.query(
      'SELECT nguoi_dung_id AS id FROM ho_so_sinh_vien WHERE id = $1', [don.sinh_vien_id]);
    const ca = decision === 'DA_DUYET' ? await xepCaDaChon(client, don) : { daXep: [], boQua: [] };
    await guiThongBao(client, [sinhVien.id], {
      nguoiGui: req.nguoiDung.id, loai: 'UNG_TUYEN', tinId: tin.id,
      tieuDe: decision === 'DA_DUYET' ? 'Bạn đã được nhận' : 'Đơn chưa được chọn',
      noiDung: noiDungKetQua(tin.title, decision, ca),
    });
    return { id: don.id, status: don.status, assignedShifts: ca.daXep.length, skippedShifts: ca.boQua.length };
  });
  if (!ketQua) {
    const owned = await truyVan(
      'SELECT 1 FROM ung_tuyen a JOIN tin_tuyen_dung j ON j.id=a.tin_id JOIN nha_tuyen_dung e ON e.id=j.ntd_id WHERE a.id=$1 AND e.nguoi_dung_id=$2',
      [req.params.id, req.nguoiDung.id]);
    if (!owned.rows.length) return res.status(404).json({ loi: 'Không tìm thấy hồ sơ ứng tuyển' });
    return res.status(409).json({ loi: 'Đơn đã xử lý hoặc tin không còn đủ điều kiện tuyển dụng' });
  }
  res.json(ketQua);
}));

/** Duyệt đơn là xếp luôn các ca sinh viên đã chọn. Ca vừa hết chỗ hoặc bị trùng thì bỏ qua. */
async function xepCaDaChon(client, don) {
  const { rows } = await client.query(
    `SELECT s.id, s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime"
     FROM ung_tuyen_ca k JOIN ca_lam_viec s ON s.id = k.ca_id
     WHERE k.ung_tuyen_id = $1 ORDER BY s.ngay, s.gio_bat_dau`, [don.id]);
  const daXep = [], boQua = [];
  for (const ca of rows) {
    const nhan = await nhanCa(client, ca.id, don.sinh_vien_id);
    (nhan.error ? boQua : daXep).push(ca);
  }
  return { daXep, boQua };
}

function noiDungKetQua(tenTin, decision, { daXep, boQua }) {
  if (decision === 'TU_CHOI') return `${tenTin}. Bạn có thể tìm tin khác hợp lịch hơn.`;
  const phan = [tenTin];
  if (daXep.length) phan.push(`Đã xếp ${daXep.length} ca, ca đầu ${moTaCa(daXep[0])}.`);
  if (boQua.length) phan.push(`${boQua.length} ca đã đủ người hoặc trùng lịch.`);
  if (!daXep.length) phan.push('Vào mục Ca làm để nhận ca.');
  return phan.join('. ').replace(/\.\. /g, '. ');
}

module.exports = router;
