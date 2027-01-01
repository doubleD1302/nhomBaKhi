// Nhà tuyển dụng theo dõi chấm công và tiền công của người làm.
const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');
const { layBangCong, tongKet, duyetCong } = require('../timesheet');
const { guiThongBao } = require('../notify');
const { danhDauDaTra, qrTraLuong } = require('../payout');

const router = express.Router();
router.use(xacThuc, choPhep('NHA_TUYEN_DUNG'));
const csdl = { query: truyVan };
const KHONG_DUYET_DUOC = 'Công chưa có giờ ra, đã xử lý, đang chờ quản trị viên hoặc kỳ lương đã chốt';

// Ai đã vào ca, vào và ra lúc nào, tiền công và vi phạm.
router.get('/shifts/:id/attendance', asyncHandler(async (req, res) => {
  const { rows: [ca] } = await truyVan(
    `SELECT s.id, j.id AS "jobId", j.tieu_de AS title, s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime",
       s.gio_ket_thuc AS "endTime", s.so_nguoi_can AS "neededWorkers", j.luong_theo_gio AS "hourlyWage"
     FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE s.id = $1 AND e.nguoi_dung_id = $2`, [req.params.id, req.nguoiDung.id]);
  if (!ca) return res.status(404).json({ loi: 'Không tìm thấy ca làm' });
  const workers = await layBangCong(csdl, { ca: ca.id, chuTin: req.nguoiDung.id, nguoiXem: req.nguoiDung.id });
  res.json({
    shift: ca, workers,
    summary: {
      ...tongKet(workers),
      checkedIn: workers.filter((w) => w.checkInAt).length,
      readyToApprove: workers.filter(duyetNhanhDuoc).length,
    },
  });
}));

/** Công sạch: đã ra ca, không vi phạm, chưa ai xử lý. */
const duyetNhanhDuoc = (w) => w.reviewStatus === 'CHO_DUYET' && w.checkOutAt && w.violations.length === 0;

router.post('/shifts/:id/approve-clean', asyncHandler(async (req, res) => {
  const daDuyet = await trongGiaoDich(async (client) => {
    const workers = await layBangCong(client, { ca: req.params.id, chuTin: req.nguoiDung.id });
    let dem = 0;
    for (const cong of workers.filter(duyetNhanhDuoc)) {
      const xong = await duyetCong(client, {
        id: cong.attendanceId, dongY: true, nguoiDuyet: req.nguoiDung.id, chuTin: req.nguoiDung.id });
      if (xong) dem += 1;
    }
    return dem;
  });
  res.json({ approved: daDuyet });
}));

router.patch('/attendance/:id/review', asyncHandler(async (req, res) => {
  const { decision } = req.body;
  const lyDo = typeof req.body.reason === 'string' ? req.body.reason.trim() : '';
  if (!['APPROVE', 'REJECT'].includes(decision)) return res.status(400).json({ loi: 'Quyết định không hợp lệ' });
  if (decision === 'REJECT' && (!lyDo || lyDo.length > 300)) {
    return res.status(400).json({ loi: 'Nhập lý do từ chối, tối đa 300 ký tự' });
  }
  const xong = await trongGiaoDich((client) => duyetCong(client, {
    id: req.params.id, dongY: decision === 'APPROVE', lyDo, nguoiDuyet: req.nguoiDung.id, chuTin: req.nguoiDung.id }));
  if (!xong) return res.status(409).json({ loi: KHONG_DUYET_DUOC });
  res.json(xong);
}));

// Sinh viên quên ra ca: nhà tuyển dụng nhập giờ ra. Công vẫn phải duyệt riêng sau đó.
router.patch('/attendance/:id/check-out', asyncHandler(async (req, res) => {
  const { time } = req.body;
  if (typeof time !== 'string' || !/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(time)) {
    return res.status(400).json({ loi: 'Giờ ra không hợp lệ' });
  }
  const xong = await trongGiaoDich(async (client) => {
    const { rows: [cong] } = await client.query(
      `UPDATE cham_cong c SET check_out_luc = (s.ngay + $3::time) AT TIME ZONE 'Asia/Ho_Chi_Minh',
         so_gio = ROUND((EXTRACT(EPOCH FROM ((s.ngay + $3::time)
           - GREATEST(s.ngay + s.gio_bat_dau, c.check_in_luc AT TIME ZONE 'Asia/Ho_Chi_Minh'))) / 3600)::numeric, 2),
         trang_thai_duyet = 'CAN_DUYET_THU_CONG',
         canh_bao = CONCAT_WS(' · ', c.canh_bao, 'Giờ ra do nhà tuyển dụng bổ sung')
       FROM nhan_ca n JOIN ca_lam_viec s ON s.id = n.ca_id JOIN tin_tuyen_dung j ON j.id = s.tin_id
       JOIN nha_tuyen_dung e ON e.id = j.ntd_id JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id
       WHERE c.id = $1 AND n.id = c.nhan_ca_id AND e.nguoi_dung_id = $2 AND c.check_out_luc IS NULL
         AND c.trang_thai_duyet IN ('CHO_DUYET','CAN_DUYET_THU_CONG')
         AND (s.ngay + s.gio_ket_thuc) AT TIME ZONE 'Asia/Ho_Chi_Minh' <= NOW() AND $3::time <= s.gio_ket_thuc
         AND (s.ngay + $3::time) >= GREATEST(s.ngay + s.gio_bat_dau,
           c.check_in_luc AT TIME ZONE 'Asia/Ho_Chi_Minh') + interval '1 minute'
       RETURNING c.id, c.so_gio AS hours, p.nguoi_dung_id, j.id AS tin_id, j.tieu_de AS title`,
      [req.params.id, req.nguoiDung.id, time]);
    if (!cong) return null;
    await guiThongBao(client, [cong.nguoi_dung_id], {
      nguoiGui: req.nguoiDung.id, loai: 'CA_LAM', tinId: cong.tin_id,
      tieuDe: 'Giờ ra của bạn đã được bổ sung', noiDung: `${cong.title}, ra lúc ${time}. Nếu chưa đúng, hãy gửi giải trình.`,
    });
    return { id: cong.id, hours: Number(cong.hours) };
  });
  if (!xong) return res.status(409).json({ loi: 'Ca chưa kết thúc, đã có giờ ra hoặc giờ nhập nằm ngoài ca' });
  res.json(xong);
}));

// Bảng công tháng: mỗi sinh viên một dòng, tiền công tự cộng từ các ca.
router.get('/payroll', asyncHandler(async (req, res) => {
  const ky = req.query.period;
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(ky || '')) {
    return res.status(400).json({ loi: 'Kỳ lương phải theo định dạng YYYY-MM' });
  }
  const congs = (await layBangCong(csdl, { chuTin: req.nguoiDung.id, ky })).filter((c) => c.state !== 'SAP_TOI');
  const theoNguoi = new Map();
  for (const cong of congs) {
    if (!theoNguoi.has(cong.studentId)) theoNguoi.set(cong.studentId, []);
    theoNguoi.get(cong.studentId).push(cong);
  }
  // Kỳ lương quản trị viên đã chốt. Số tài khoản chỉ gửi kèm khi còn phải trả.
  const { rows: daChot } = await truyVan(
    `SELECT b.sinh_vien_id AS "studentId", b.id AS "payrollId", b.tong_tien AS amount,
       b.da_tra_luc AS "paidAt", b.cach_tra AS "paidMethod", b.nhan_luc AS "receivedAt",
       CASE WHEN b.da_tra_luc IS NULL THEN json_build_object('method', p.cach_nhan_tien, 'provider', p.noi_nhan_tien,
         'account', p.so_tai_khoan, 'holder', p.chu_tai_khoan) END AS payout
     FROM bang_luong b JOIN nha_tuyen_dung e ON e.id = b.ntd_id JOIN ho_so_sinh_vien p ON p.id = b.sinh_vien_id
     WHERE e.nguoi_dung_id = $1 AND b.ky = $2 AND b.trang_thai = 'DA_DUYET'`, [req.nguoiDung.id, ky]);
  const luongCua = new Map(daChot.map(({ studentId, ...luong }) => [studentId, { ...luong, qr: qrTraLuong(luong, ky) }]));
  const students = [...theoNguoi.values()].map((cua) => ({
    studentId: cua[0].studentId, studentName: cua[0].studentName, ...tongKet(cua),
    payroll: luongCua.get(cua[0].studentId) || null }));
  students.sort((a, b) => b.approvedPay + b.pendingPay - a.approvedPay - a.pendingPay);
  res.json({ period: ky, totals: tongKet(congs), students });
}));

router.patch('/payroll/:id/paid', asyncHandler(async (req, res) => {
  const xong = await trongGiaoDich((client) => danhDauDaTra(client, { id: req.params.id, chuTin: req.nguoiDung.id }));
  if (!xong) return res.status(409).json({ loi: 'Kỳ lương chưa được chốt hoặc đã đánh dấu trả' });
  res.json(xong);
}));

module.exports = router;
