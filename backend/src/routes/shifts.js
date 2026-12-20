const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const attendance = require('../attendance');
const { asyncHandler, isValidCoordinate } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');

const router = express.Router();
router.use(xacThuc);

router.get('/', asyncHandler(async (req, res) => {
  if (req.nguoiDung.vaiTro === 'NHA_TUYEN_DUNG') {
    const result = await truyVan(
      `SELECT s.id, j.tieu_de AS title, s.ngay::text AS "workDate",
         s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime",
         s.so_nguoi_can AS "neededWorkers", s.so_nguoi_da_nhan AS "claimedWorkers"
       FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id
       JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       WHERE e.nguoi_dung_id = $1 ORDER BY s.ngay, s.gio_bat_dau`,
      [req.nguoiDung.id],
    );
    return res.json(result.rows);
  }
  if (req.nguoiDung.vaiTro !== 'SINH_VIEN') return res.status(403).json({ loi: 'Không có quyền xem ca làm' });
  const result = await truyVan(
    `SELECT s.id, j.id AS "jobId", j.tieu_de AS title, j.dia_diem AS location,
       s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime",
       s.gio_ket_thuc AS "endTime", s.so_nguoi_can AS "neededWorkers",
       s.so_nguoi_da_nhan AS "claimedWorkers"
     FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id
     JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE j.trang_thai_duyet = 'DA_DUYET' AND e.trang_thai_duyet = 'DA_DUYET'
       AND e.da_xac_minh = TRUE AND NOT s.dong_nhan
       AND (s.ngay + s.gio_ket_thuc) > CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh'
       AND NOT EXISTS (SELECT 1 FROM chan_ntd bl JOIN ho_so_sinh_vien p ON p.id=bl.sinh_vien_id
         WHERE bl.ntd_id=e.id AND p.nguoi_dung_id=$1)
       AND s.so_nguoi_da_nhan < s.so_nguoi_can
     ORDER BY s.ngay, s.gio_bat_dau`,
    [req.nguoiDung.id],
  );
  res.json(result.rows);
}));

router.post('/:id/claim', choPhep('SINH_VIEN'), asyncHandler(async (req, res) => {
  const shift = await trongGiaoDich(async (client) => {
    const selected = await client.query(
      `SELECT s.id, s.tin_id, s.ngay::text AS ngay, s.gio_bat_dau, s.gio_ket_thuc,
         s.so_nguoi_can, s.so_nguoi_da_nhan, p.id AS sinh_vien_id
       FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id
       JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       JOIN ho_so_sinh_vien p ON p.nguoi_dung_id = $2
       WHERE s.id = $1 AND NOT s.dong_nhan
       AND (s.ngay + s.gio_ket_thuc) > CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh'
         AND j.trang_thai_duyet = 'DA_DUYET'
         AND e.trang_thai_duyet = 'DA_DUYET' AND e.da_xac_minh = TRUE
         AND NOT EXISTS (SELECT 1 FROM chan_ntd WHERE ntd_id=e.id AND sinh_vien_id=p.id)
       FOR UPDATE OF p, s`,
      [req.params.id, req.nguoiDung.id],
    );
    const row = selected.rows[0];
    if (!row) return { error: 'NOT_FOUND' };
    if (row.so_nguoi_da_nhan >= row.so_nguoi_can) return { error: 'FULL' };
    const accepted = await client.query(
      `SELECT 1 FROM ung_tuyen WHERE tin_id = $1 AND sinh_vien_id = $2
       AND trang_thai = 'DA_DUYET'`,
      [row.tin_id, row.sinh_vien_id],
    );
    if (!accepted.rowCount) return { error: 'APPLICATION_REQUIRED' };
    const conflict = await client.query(
      `SELECT 1 FROM nhan_ca n JOIN ca_lam_viec other ON other.id = n.ca_id
       WHERE n.sinh_vien_id = $1 AND n.trang_thai = 'DA_NHAN'
         AND other.ngay = $2 AND other.gio_bat_dau < $4 AND other.gio_ket_thuc > $3`,
      [row.sinh_vien_id, row.ngay, row.gio_bat_dau, row.gio_ket_thuc],
    );
    if (conflict.rowCount) return { error: 'SCHEDULE_CONFLICT' };
    const claimed = await client.query(
      `INSERT INTO nhan_ca (ca_id, sinh_vien_id)
       VALUES ($1, $2) RETURNING id`,
      [row.id, row.sinh_vien_id],
    );
    await client.query(
      'UPDATE ca_lam_viec SET so_nguoi_da_nhan = so_nguoi_da_nhan + 1 WHERE id = $1',
      [row.id],
    );
    return { id: claimed.rows[0].id };
  });
  if (shift.error === 'NOT_FOUND') return res.status(404).json({ loi: 'Không tìm thấy ca đang mở' });
  if (shift.error === 'FULL') return res.status(409).json({ loi: 'Ca làm đã đủ người' });
  if (shift.error === 'APPLICATION_REQUIRED') return res.status(403).json({ loi: 'Ứng tuyển cần được duyệt trước khi nhận ca' });
  if (shift.error === 'SCHEDULE_CONFLICT') return res.status(409).json({ loi: 'Ca làm trùng với lịch đã nhận' });
  res.status(201).json({ id: shift.id, message: 'Đã nhận ca' });
}));

function recordTime(entering) {
  return asyncHandler(async (req, res) => {
    const { latitude, longitude } = req.body;
    if (!isValidCoordinate(latitude, longitude)) return res.status(400).json({ loi: 'Tọa độ không hợp lệ' });
    const result = await trongGiaoDich(async (client) => {
      const { rows: [shift] } = await client.query(
        `SELECT n.id, j.vi_do, j.kinh_do,
           (s.ngay + s.gio_bat_dau) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS starts,
           (s.ngay + s.gio_ket_thuc) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS ends
         FROM nhan_ca n JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id
         JOIN ca_lam_viec s ON s.id = n.ca_id JOIN tin_tuyen_dung j ON j.id = s.tin_id
         WHERE n.id = $1 AND p.nguoi_dung_id = $2 AND n.trang_thai = 'DA_NHAN'
         FOR UPDATE OF n`,
        [req.params.id, req.nguoiDung.id],
      );
      if (!shift) return { error: 'Không tìm thấy ca đã nhận', code: 404 };
      const { rows: [record] } = await client.query(
        'SELECT * FROM cham_cong WHERE nhan_ca_id = $1 FOR UPDATE', [shift.id]);
      if (entering ? record : !record || record.check_out_luc || !['CHO_DUYET','CAN_DUYET_THU_CONG'].includes(record.trang_thai_duyet)) {
        return { error: entering ? 'Ca đã được chấm công' : 'Chưa vào ca hoặc đã kết thúc ca' };
      }
      const now = attendance.now();
      const info = attendance.checkTime({ ...shift, ...record }, now, entering, latitude, longitude);
      if (info.error) return info;
      const values = [shift.id, now, latitude, longitude, info.status, info.warning];
      if (entering) {
        const inserted = await client.query(
          `INSERT INTO cham_cong (nhan_ca_id, check_in_luc, vi_do_in, kinh_do_in, trang_thai_duyet, canh_bao)
           VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`, values);
        return { id: inserted.rows[0].id, distanceMeters: info.distanceMeters, status: info.status };
      }
      const out = await client.query(
        `UPDATE cham_cong SET check_out_luc=$2, vi_do_out=$3, kinh_do_out=$4,
         trang_thai_duyet=$5, canh_bao=$6, so_gio=$7
         WHERE nhan_ca_id=$1 AND check_out_luc IS NULL
         RETURNING id, so_gio AS "totalHours", trang_thai_duyet AS status`, [...values, info.hours]);
      return out.rows[0];
    });
    if (result.error) return res.status(result.code || 409).json({ loi: result.error });
    res.status(entering ? 201 : 200).json(result);
  });
}
router.post('/:id/check-in', choPhep('SINH_VIEN'), recordTime(true));
router.post('/:id/check-out', choPhep('SINH_VIEN'), recordTime(false));

module.exports = router;
