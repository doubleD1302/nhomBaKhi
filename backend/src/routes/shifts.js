const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const attendance = require('../attendance');
const { asyncHandler, isValidCoordinate } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');
const { HUY_TRUOC_GIO, GIO_VN, CA_CON_MO, CA_XOA_DUOC, khopLichRanh, trungCaDaNhan, moTaCa, nhanCa } = require('../schedule');
const { guiThongBao, thongTinTin } = require('../notify');
const { layBangCong, baoViPham, giaiTrinh, danhGia } = require('../timesheet');

const router = express.Router();
router.use(xacThuc);

router.get('/', asyncHandler(async (req, res) => {
  if (req.nguoiDung.vaiTro === 'NHA_TUYEN_DUNG') {
    const result = await truyVan(
      `SELECT s.id, j.id AS "jobId", j.tieu_de AS title, ${CA_XOA_DUOC} AS "canDelete", s.ngay::text AS "workDate",
         s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime",
         s.so_nguoi_can AS "neededWorkers", s.so_nguoi_da_nhan AS "claimedWorkers"
       FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id
       JOIN nha_tuyen_dung e ON e.id = j.ntd_id
       WHERE e.nguoi_dung_id = $1 ORDER BY s.ngay, s.gio_bat_dau`,
      [req.nguoiDung.id],
    );
    // Kèm số người đã vào ca và số vi phạm để nhìn lịch là biết ca nào cần xem.
    const congs = await layBangCong({ query: truyVan }, { chuTin: req.nguoiDung.id });
    const dem = new Map();
    for (const cong of congs) {
      const ca = dem.get(cong.shiftId) || { checkedInWorkers: 0, violationCount: 0 };
      if (cong.checkInAt) ca.checkedInWorkers += 1;
      ca.violationCount += cong.violations.length;
      dem.set(cong.shiftId, ca);
    }
    return res.json(result.rows.map((ca) => ({ ...ca, checkedInWorkers: 0, violationCount: 0, ...dem.get(ca.id) })));
  }
  if (req.nguoiDung.vaiTro !== 'SINH_VIEN') return res.status(403).json({ loi: 'Không có quyền xem ca làm' });
  // Ca còn chỗ mà sinh viên chưa nhận. applicationStatus cho biết đã được nhận vào tin đó chưa.
  const result = await truyVan(
    `SELECT s.id, j.id AS "jobId", j.tieu_de AS title, j.dia_diem AS location,
       s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime",
       s.gio_ket_thuc AS "endTime", s.so_nguoi_can AS "neededWorkers",
       s.so_nguoi_da_nhan AS "claimedWorkers", a.trang_thai AS "applicationStatus",
       ${khopLichRanh('p.id')} AS matches, ${trungCaDaNhan('p.id')} AS conflicts
     FROM ho_so_sinh_vien p CROSS JOIN ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id
     JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     LEFT JOIN ung_tuyen a ON a.tin_id = j.id AND a.sinh_vien_id = p.id
     WHERE p.nguoi_dung_id = $1 AND j.trang_thai_duyet = 'DA_DUYET' AND e.trang_thai_duyet = 'DA_DUYET'
       AND e.da_xac_minh AND ${CA_CON_MO} AND s.so_nguoi_da_nhan < s.so_nguoi_can
       AND NOT EXISTS (SELECT 1 FROM chan_ntd b WHERE b.ntd_id = e.id AND b.sinh_vien_id = p.id)
       AND NOT EXISTS (SELECT 1 FROM nhan_ca n WHERE n.ca_id = s.id AND n.sinh_vien_id = p.id
         AND n.trang_thai = 'DA_NHAN')
     ORDER BY s.ngay, s.gio_bat_dau, s.id`,
    [req.nguoiDung.id],
  );
  res.json(result.rows);
}));

const LOI_NHAN_CA = {
  NOT_FOUND: [404, 'Không tìm thấy ca đang mở'],
  FULL: [409, 'Ca làm đã đủ người'],
  ALREADY_CLAIMED: [409, 'Bạn đã nhận ca này'],
  APPLICATION_REQUIRED: [403, 'Ứng tuyển cần được duyệt trước khi nhận ca'],
  SCHEDULE_CONFLICT: [409, 'Ca làm trùng với lịch đã nhận'],
};

router.post('/:id/claim', choPhep('SINH_VIEN'), asyncHandler(async (req, res) => {
  const ketQua = await trongGiaoDich(async (client) => {
    const { rows: [sinhVien] } = await client.query(
      `SELECT p.id, u.ho_ten AS ten FROM ho_so_sinh_vien p JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
       WHERE u.id = $1`, [req.nguoiDung.id]);
    const nhan = await nhanCa(client, req.params.id, sinhVien.id);
    if (nhan.error) return nhan;
    const tin = await thongTinTin(client, nhan.jobId);
    await guiThongBao(client, [tin.ownerId], {
      nguoiGui: req.nguoiDung.id, loai: 'CA_LAM', tinId: tin.id,
      tieuDe: `${sinhVien.ten} đã nhận ca`, noiDung: tin.title,
    });
    return nhan;
  });
  if (ketQua.error) {
    const [code, loi] = LOI_NHAN_CA[ketQua.error];
    return res.status(code).json({ loi });
  }
  res.status(201).json({ id: ketQua.id, message: 'Đã nhận ca' });
}));

// Hủy ca đã nhận. :id là mã nhận ca, giống check-in và check-out.
router.post('/:id/cancel', choPhep('SINH_VIEN'), asyncHandler(async (req, res) => {
  const ketQua = await trongGiaoDich(async (client) => {
    const { rows: [ca] } = await client.query(
      `SELECT n.id, n.ca_id, s.tin_id, s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime",
         s.gio_ket_thuc AS "endTime", u.ho_ten AS ten,
         (s.ngay + s.gio_bat_dau) >= ${GIO_VN} + make_interval(hours => $3::int) AS kip,
         EXISTS (SELECT 1 FROM cham_cong c WHERE c.nhan_ca_id = n.id) AS da_cham_cong
       FROM nhan_ca n JOIN ca_lam_viec s ON s.id = n.ca_id
       JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
       WHERE n.id = $1 AND p.nguoi_dung_id = $2 AND n.trang_thai = 'DA_NHAN'
       FOR UPDATE OF s, n`, [req.params.id, req.nguoiDung.id, HUY_TRUOC_GIO]);
    if (!ca) return { code: 404, loi: 'Không tìm thấy ca đã nhận' };
    if (!ca.kip || ca.da_cham_cong) {
      return { code: 409, loi: `Chỉ hủy được trước giờ làm ít nhất ${HUY_TRUOC_GIO} tiếng. Hãy liên hệ nhà tuyển dụng.` };
    }
    await client.query("UPDATE nhan_ca SET trang_thai = 'DA_HUY' WHERE id = $1", [ca.id]);
    await client.query('UPDATE ca_lam_viec SET so_nguoi_da_nhan = so_nguoi_da_nhan - 1 WHERE id = $1', [ca.ca_id]);
    const tin = await thongTinTin(client, ca.tin_id);
    await guiThongBao(client, [tin.ownerId], {
      nguoiGui: req.nguoiDung.id, loai: 'CA_LAM', tinId: tin.id,
      tieuDe: `${ca.ten} đã hủy ca`, noiDung: `${tin.title}, ${moTaCa(ca)}. Ca này đang thiếu người.`,
    });
    return { id: ca.id, status: 'DA_HUY' };
  });
  if (ketQua.loi) return res.status(ketQua.code).json({ loi: ketQua.loi });
  res.json(ketQua);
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
        await baoViPham(client, shift.id, true);
        return { id: inserted.rows[0].id, distanceMeters: info.distanceMeters, status: info.status };
      }
      const out = await client.query(
        `UPDATE cham_cong SET check_out_luc=$2, vi_do_out=$3, kinh_do_out=$4,
         trang_thai_duyet=$5, canh_bao=$6, so_gio=$7
         WHERE nhan_ca_id=$1 AND check_out_luc IS NULL
         RETURNING id, so_gio AS "totalHours", trang_thai_duyet AS status`, [...values, info.hours]);
      await baoViPham(client, shift.id, false);
      return out.rows[0];
    });
    if (result.error) return res.status(result.code || 409).json({ loi: result.error });
    res.status(entering ? 201 : 200).json(result);
  });
}
// Giải trình và đánh giá. :id là mã nhận ca.
router.post('/:id/explain', choPhep('SINH_VIEN'), asyncHandler(async (req, res) => {
  const noiDung = typeof req.body.content === 'string' ? req.body.content.trim() : '';
  if (!noiDung || noiDung.length > 500) return res.status(400).json({ loi: 'Nhập giải trình, tối đa 500 ký tự' });
  const ketQua = await trongGiaoDich((client) => giaiTrinh(client, {
    nhanCa: req.params.id, nguoiGui: req.nguoiDung.id, noiDung }));
  if (ketQua.loi) return res.status(ketQua.code).json({ loi: ketQua.loi });
  res.json(ketQua);
}));

router.post('/:id/rating', choPhep('SINH_VIEN', 'NHA_TUYEN_DUNG'), asyncHandler(async (req, res) => {
  const { stars } = req.body;
  const nhanXet = typeof req.body.comment === 'string' ? req.body.comment.trim() : '';
  if (!Number.isInteger(stars) || stars < 1 || stars > 5 || nhanXet.length > 300) {
    return res.status(400).json({ loi: 'Chọn từ 1 đến 5 sao, nhận xét tối đa 300 ký tự' });
  }
  const ketQua = await trongGiaoDich((client) => danhGia(client, {
    nhanCa: req.params.id, nguoiGui: req.nguoiDung.id, sao: stars, nhanXet: nhanXet || null }));
  if (ketQua.loi) return res.status(ketQua.code).json({ loi: ketQua.loi });
  res.status(201).json(ketQua);
}));

router.post('/:id/check-in', choPhep('SINH_VIEN'), recordTime(true));
router.post('/:id/check-out', choPhep('SINH_VIEN'), recordTime(false));

module.exports = router;
