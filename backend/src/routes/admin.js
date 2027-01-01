const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler, validLicense } = require('../utils');
const { xacThuc, choPhep } = require('../middleware/auth');
const { CA_CON_MO, GIO_VN, layLich } = require('../schedule');
const { guiThongBao, thongTinTin, rutGon } = require('../notify');
const { duyetCong } = require('../timesheet');

const router = express.Router();
router.use(xacThuc, choPhep('QUAN_TRI'));

router.get('/dashboard', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT
       (SELECT COUNT(*) FROM nha_tuyen_dung WHERE trang_thai_duyet = 'CHO_DUYET') AS "pendingEmployers",
       (SELECT COUNT(*) FROM tin_tuyen_dung WHERE trang_thai_duyet = 'CHO_DUYET') AS "pendingJobs",
       (SELECT COUNT(*) FROM bao_cao_lua_dao WHERE trang_thai = 'CHO_XU_LY') AS "openReports",
       (SELECT COUNT(*) FROM tin_tuyen_dung WHERE trang_thai_duyet = 'DA_DUYET') AS "activeJobs",
       (SELECT COUNT(*) FROM tin_tuyen_dung WHERE ly_do_gan_co IS NOT NULL
         AND trang_thai_duyet IN ('CHO_DUYET', 'DA_DUYET')) AS "flaggedJobs",
       (SELECT COUNT(*) FROM binh_luan WHERE ly_do_gan_co IS NOT NULL AND NOT da_an) AS "flaggedComments"`,
  );
  res.json(result.rows[0]);
}));

router.post('/categories', asyncHandler(async (req, res) => {
  const name = typeof req.body.name === 'string' ? req.body.name.trim() : '';
  if (!name || name.length > 100) return res.status(400).json({ loi: 'Tên nhóm việc không hợp lệ' });
  const result = await truyVan(
    'INSERT INTO nhom_viec (ten) VALUES ($1) RETURNING id, ten AS name',
    [name],
  );
  res.status(201).json(result.rows[0]);
}));

router.get('/employers', asyncHandler(async (req, res) => {
  const status = req.query.status || 'CHO_DUYET';
  const result = await truyVan(
    `SELECT e.id, e.ten_cong_ty AS "companyName", e.ma_so_thue AS "taxCode",
       e.dia_chi AS address, e.giay_phep_url AS "licenseUrl",
       e.trang_thai_duyet AS status, e.ly_do_tu_choi AS "rejectionReason", u.ho_ten AS "contactName", u.email, u.sdt AS phone
     FROM nha_tuyen_dung e JOIN nguoi_dung u ON u.id = e.nguoi_dung_id
     WHERE e.trang_thai_duyet = $1 ORDER BY e.id DESC`,
    [status],
  );
  res.json({ employers: result.rows });
}));

router.patch('/employers/:id/review', asyncHandler(async (req, res) => {
  const { decision, reason = '' } = req.body;
  if (!['APPROVE', 'REJECT', 'BLOCK'].includes(decision)
      || (decision !== 'APPROVE' && (typeof reason !== 'string' || !reason.trim() || reason.trim().length > 500))) {
    return res.status(400).json({ loi: 'Quyết định hoặc lý do xử lý không hợp lệ' });
  }
  const result = await trongGiaoDich(async (client) => {
    if (decision === 'APPROVE') {
      // Registration creates an empty profile. Never label it as verified.
      const { rows: [profile] } = await client.query(
        `SELECT ten_cong_ty, ma_so_thue, dia_chi, giay_phep_url
         FROM nha_tuyen_dung WHERE id = $1 FOR UPDATE`, [req.params.id]);
      if (!profile) return false;
      if (!profile.ten_cong_ty.trim() || !profile.ma_so_thue?.trim() || !profile.dia_chi.trim()
          || !validLicense(profile.giay_phep_url)) return 'incomplete';
    }
    const updated = await client.query(
      `UPDATE nha_tuyen_dung SET trang_thai_duyet = $2,
       da_xac_minh = ($2 = 'DA_DUYET'), ly_do_tu_choi = $3
       WHERE id = $1 AND trang_thai_duyet <> 'BI_KHOA' AND trang_thai_duyet <> $2
         AND ($2 <> 'TU_CHOI' OR trang_thai_duyet = 'CHO_DUYET') RETURNING nguoi_dung_id`,
      [req.params.id, decision === 'APPROVE' ? 'DA_DUYET' : decision === 'BLOCK' ? 'BI_KHOA' : 'TU_CHOI',
        decision === 'APPROVE' ? null : String(reason).trim()],
    );
    if (!updated.rows[0]) return false;
    if (decision === 'BLOCK') {
      await client.query(
        "UPDATE nguoi_dung SET trang_thai = 'BI_KHOA' WHERE id = $1",
        [updated.rows[0].nguoi_dung_id],
      );
    }
    await guiThongBao(client, [updated.rows[0].nguoi_dung_id], {
      nguoiGui: req.nguoiDung.id, loai: 'CONG_TY',
      tieuDe: decision === 'APPROVE' ? 'Doanh nghiệp đã được xác minh' : 'Hồ sơ doanh nghiệp chưa đạt',
      noiDung: decision === 'APPROVE' ? 'Bạn có thể đăng tin tuyển dụng ngay bây giờ.' : String(reason).trim(),
    });
    return true;
  });
  if (result === 'incomplete') return res.status(400).json({ loi: 'Cần đủ tên doanh nghiệp, mã số thuế, địa chỉ và liên kết HTTPS đến giấy phép để xác minh.' });
  if (!result) return res.status(404).json({ loi: 'Không tìm thấy nhà tuyển dụng' });
  res.json({ message: 'Đã xử lý hồ sơ nhà tuyển dụng' });
}));

// Lọc theo trạng thái duyệt. FLAGGED lấy các tin đang bị gắn cờ, dù chờ duyệt hay đang hiển thị.
router.get('/jobs', asyncHandler(async (req, res) => {
  const status = req.query.status || 'CHO_DUYET';
  const { rows } = await truyVan(
    `SELECT j.id, j.tieu_de AS title, j.mo_ta AS description, j.dia_diem AS location,
       j.ly_do_gan_co AS "flagReason", j.luong_theo_gio AS "hourlyWage", j.trang_thai_duyet AS status,
       j.ly_do_tu_choi AS "rejectionReason", e.ten_cong_ty AS company,
       (SELECT COUNT(*)::int FROM bao_cao_lua_dao r WHERE r.tin_id = j.id AND r.trang_thai = 'CHO_XU_LY') AS "openReports"
     FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE CASE WHEN $1 = 'FLAGGED'
       THEN j.ly_do_gan_co IS NOT NULL AND j.trang_thai_duyet IN ('CHO_DUYET', 'DA_DUYET')
       ELSE j.trang_thai_duyet = $1 END
     ORDER BY j.tao_luc DESC, j.id DESC`,
    [status],
  );
  const lich = await layLich(truyVan, rows.map((tin) => tin.id));
  res.json({ jobs: rows.map((tin) => ({ ...tin, shifts: lich.get(tin.id) })) });
}));

const KET_QUA_DUYET_TIN = {
  APPROVE: { status: 'DA_DUYET', tieuDe: 'Tin đã được duyệt' },
  REJECT: { status: 'TU_CHOI', tieuDe: 'Tin bị từ chối' },
  REMOVE: { status: 'DA_GO', tieuDe: 'Tin đã bị gỡ' },
};

router.patch('/jobs/:id/review', asyncHandler(async (req, res) => {
  const { decision, reason = '' } = req.body;
  const ketQua = Object.hasOwn(KET_QUA_DUYET_TIN, decision) && KET_QUA_DUYET_TIN[decision];
  if (!ketQua || (decision !== 'APPROVE'
      && (typeof reason !== 'string' || !reason.trim() || reason.trim().length > 500))) {
    return res.status(400).json({ loi: 'Quyết định hoặc lý do xử lý không hợp lệ' });
  }
  const tin = await trongGiaoDich(async (client) => {
    if (decision === 'APPROVE') {
      // Tin không còn ca nào sắp tới thì chưa được duyệt: sinh viên cần thấy lịch trước khi ứng tuyển.
      const { rows: [dem] } = await client.query(
        `SELECT EXISTS (SELECT 1 FROM ca_lam_viec s WHERE s.tin_id = j.id AND ${CA_CON_MO}) AS "coLich"
         FROM tin_tuyen_dung j WHERE j.id = $1`, [req.params.id]);
      if (dem && !dem.coLich) return { thieuLich: true };
    }
    const lyDo = decision === 'APPROVE' ? null : reason.trim();
    const { rows: [daDoi] } = await client.query(
      `UPDATE tin_tuyen_dung SET trang_thai_duyet = $2, ly_do_tu_choi = $3
       WHERE id = $1 AND trang_thai_duyet <> $2
         AND ($2 <> 'TU_CHOI' OR trang_thai_duyet = 'CHO_DUYET')
         AND ($2 <> 'DA_DUYET' OR EXISTS (SELECT 1 FROM nha_tuyen_dung e
              WHERE e.id = tin_tuyen_dung.ntd_id AND e.trang_thai_duyet='DA_DUYET' AND e.da_xac_minh))
       RETURNING id, trang_thai_duyet AS status`, [req.params.id, ketQua.status, lyDo]);
    if (!daDoi) return null;
    const { title, ownerId } = await thongTinTin(client, daDoi.id);
    await guiThongBao(client, [ownerId], {
      nguoiGui: req.nguoiDung.id, loai: 'TIN_DANG', tinId: daDoi.id,
      tieuDe: ketQua.tieuDe, noiDung: lyDo ? `${title}. Lý do: ${lyDo}` : `${title} đang hiển thị với sinh viên.`,
    });
    return daDoi;
  });
  if (!tin) return res.status(404).json({ loi: 'Không tìm thấy tin tuyển dụng' });
  if (tin.thieuLich) return res.status(409).json({ loi: 'Tin chưa có ca làm sắp tới. Nhà tuyển dụng cần thêm ca trước khi duyệt.' });
  res.json(tin);
}));

router.get('/reports', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT r.id, r.tin_id AS "jobId", j.tieu_de AS title,
       r.noi_dung AS description, r.bang_chung_url AS "evidenceUrl",
       r.trang_thai AS status, r.tao_luc AS "createdAt", u.email AS reporter
     FROM bao_cao_lua_dao r JOIN tin_tuyen_dung j ON j.id = r.tin_id
     JOIN nguoi_dung u ON u.id = r.nguoi_bao_id
     WHERE r.trang_thai = $1 ORDER BY r.tao_luc DESC`,
    [req.query.status || 'CHO_XU_LY'],
  );
  res.json({ reports: result.rows });
}));

router.patch('/reports/:id/review', asyncHandler(async (req, res) => {
  const { decision, conclusion } = req.body;
  if (!['CONFIRMED', 'DISMISSED'].includes(decision)
      || typeof conclusion !== 'string' || !conclusion.trim() || conclusion.trim().length > 500) {
    return res.status(400).json({ loi: 'Kết luận xử lý không hợp lệ' });
  }
  const baoCao = await trongGiaoDich(async (client) => {
    const { rows: [xong] } = await client.query(
      `UPDATE bao_cao_lua_dao SET trang_thai = $2, ket_luan = $3
       WHERE id = $1 AND trang_thai = 'CHO_XU_LY' RETURNING id, trang_thai AS status, tin_id, nguoi_bao_id`,
      [req.params.id, decision, conclusion.trim()]);
    if (!xong) return null;
    const tin = await thongTinTin(client, xong.tin_id);
    await guiThongBao(client, [xong.nguoi_bao_id], {
      nguoiGui: req.nguoiDung.id, loai: 'BAO_CAO', tinId: tin.id,
      tieuDe: decision === 'CONFIRMED' ? 'Báo cáo của bạn được xác nhận' : 'Báo cáo của bạn đã xử lý',
      noiDung: `${tin.title}. Kết luận: ${conclusion.trim()}`,
    });
    return { id: xong.id, status: xong.status };
  });
  if (!baoCao) return res.status(404).json({ loi: 'Không tìm thấy báo cáo' });
  res.json(baoCao);
}));

router.get('/time-records', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT c.id, c.nhan_ca_id AS "shiftClaimId", u.ho_ten AS "studentName",
       j.tieu_de AS title, c.check_in_luc AS "checkInAt",
       c.check_out_luc AS "checkOutAt", c.so_gio AS hours,
       c.trang_thai_duyet AS status, c.canh_bao AS warning,
       c.giai_trinh AS explanation, c.khieu_nai_luc IS NOT NULL AS disputed,
       s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime"
     FROM cham_cong c JOIN nhan_ca n ON n.id = c.nhan_ca_id
     JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id
     JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
     JOIN ca_lam_viec s ON s.id = n.ca_id JOIN tin_tuyen_dung j ON j.id = s.tin_id
     WHERE c.trang_thai_duyet IN ('CHO_DUYET', 'CAN_DUYET_THU_CONG')
     ORDER BY c.khieu_nai_luc NULLS LAST, c.check_in_luc`,
  );
  res.json({ timeRecords: result.rows });
}));

router.patch('/time-records/:id/review', asyncHandler(async (req, res) => {
  const { decision } = req.body;
  if (!['APPROVE', 'REJECT'].includes(decision)) return res.status(400).json({ loi: 'Quyết định không hợp lệ' });
  const gioCong = await trongGiaoDich((client) => duyetCong(client, {
    id: req.params.id, dongY: decision === 'APPROVE', nguoiDuyet: req.nguoiDung.id }));
  if (!gioCong) return res.status(409).json({ loi: 'Ca chưa hoàn tất, giờ công không hợp lệ hoặc kỳ lương đã chốt.' });
  res.json(gioCong);
}));

router.get('/analytics', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT c.id, c.ten AS category,
       COUNT(j.id)::int AS "jobCount",
       COALESCE(ROUND(AVG(j.luong_theo_gio)), 0)::int AS "averageWage",
       COUNT(j.id) FILTER (WHERE j.trang_thai_duyet IN ('DA_GO', 'TU_CHOI'))::int AS "removedOrRejected"
     FROM nhom_viec c LEFT JOIN tin_tuyen_dung j ON j.nhom_id = c.id
     GROUP BY c.id, c.ten ORDER BY "jobCount" DESC, c.ten`,
  );
  res.json({ categories: result.rows });
}));

router.get('/payroll', asyncHandler(async (req, res) => {
  const period = req.query.period;
  if (period !== undefined && !/^\d{4}-(0[1-9]|1[0-2])$/.test(period)) {
    return res.status(400).json({ loi: 'Kỳ lương phải theo định dạng YYYY-MM' });
  }
  const result = await truyVan(
    `SELECT b.id, b.ky AS period, b.tong_gio AS "totalHours",
       b.tong_tien AS "totalAmount", b.trang_thai AS status,
       u.ho_ten AS "studentName", e.ten_cong_ty AS company
     FROM bang_luong b JOIN ho_so_sinh_vien p ON p.id = b.sinh_vien_id
     JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
     JOIN nha_tuyen_dung e ON e.id = b.ntd_id
     WHERE ($1::text IS NULL OR b.ky = $1) ORDER BY b.ky DESC, u.ho_ten`,
    [period || null],
  );
  res.json({ payroll: result.rows });
}));

router.post('/payroll/calculate', asyncHandler(async (req, res) => {
  const period = req.body.period;
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(period || '')) {
    return res.status(400).json({ loi: 'Kỳ lương phải theo định dạng YYYY-MM' });
  }
  const rows = await trongGiaoDich(async (client) => {
    const result = await client.query(
      `INSERT INTO bang_luong (sinh_vien_id, ntd_id, ky, tong_gio, tong_tien)
       SELECT p.id, j.ntd_id, $1,
         ROUND(SUM(c.so_gio), 2),
         ROUND(SUM(c.so_gio * j.luong_theo_gio))::bigint
       FROM cham_cong c JOIN nhan_ca n ON n.id = c.nhan_ca_id
       JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id
       JOIN ca_lam_viec s ON s.id = n.ca_id
       JOIN tin_tuyen_dung j ON j.id = s.tin_id
       WHERE c.trang_thai_duyet = 'DA_DUYET' AND c.check_out_luc IS NOT NULL
         AND c.so_gio > 0 AND TO_CHAR(s.ngay, 'YYYY-MM') = $1
       GROUP BY p.id, j.ntd_id
       ON CONFLICT (sinh_vien_id, ntd_id, ky) DO UPDATE
       SET tong_gio = EXCLUDED.tong_gio, tong_tien = EXCLUDED.tong_tien
       WHERE bang_luong.trang_thai = 'CHO_DUYET'
       RETURNING id, sinh_vien_id AS "studentId", ntd_id AS "employerId",
         ky AS period, tong_gio AS "totalHours", tong_tien AS "totalAmount"`,
      [period],
    );
    return result.rows;
  });
  res.status(201).json({ payroll: rows });
}));

router.patch('/payroll/:id/approve', asyncHandler(async (req, res) => {
  const bangLuong = await trongGiaoDich(async (client) => {
    const { rows: [xong] } = await client.query(
      `UPDATE bang_luong b SET trang_thai = 'DA_DUYET'
       WHERE b.id = $1 AND b.trang_thai = 'CHO_DUYET'
         AND (b.tong_gio, b.tong_tien) = (
           SELECT ROUND(SUM(c.so_gio), 2), ROUND(SUM(c.so_gio * j.luong_theo_gio))::bigint
           FROM cham_cong c JOIN nhan_ca n ON n.id=c.nhan_ca_id
           JOIN ca_lam_viec s ON s.id=n.ca_id JOIN tin_tuyen_dung j ON j.id=s.tin_id
           WHERE n.sinh_vien_id=b.sinh_vien_id AND j.ntd_id=b.ntd_id
             AND TO_CHAR(s.ngay,'YYYY-MM')=b.ky AND c.trang_thai_duyet='DA_DUYET'
             AND c.check_out_luc IS NOT NULL AND c.so_gio > 0
         )
         AND NOT EXISTS (
           SELECT 1 FROM cham_cong c JOIN nhan_ca n ON n.id=c.nhan_ca_id
           JOIN ca_lam_viec s ON s.id=n.ca_id JOIN tin_tuyen_dung j ON j.id=s.tin_id
           WHERE n.sinh_vien_id=b.sinh_vien_id AND j.ntd_id=b.ntd_id
             AND TO_CHAR(s.ngay,'YYYY-MM')=b.ky AND c.trang_thai_duyet IN ('CHO_DUYET','CAN_DUYET_THU_CONG')
         )
       RETURNING id, trang_thai AS status, ky, tong_tien, sinh_vien_id, ntd_id`,
      [req.params.id],
    );
    if (!xong) return null;
    const { rows: [sinhVien] } = await client.query(
      'SELECT nguoi_dung_id AS id FROM ho_so_sinh_vien WHERE id = $1', [xong.sinh_vien_id]);
    await guiThongBao(client, [sinhVien.id], {
      nguoiGui: req.nguoiDung.id, loai: 'LUONG', tieuDe: `Bảng lương ${xong.ky} đã chốt`,
      noiDung: `Tổng cộng ${Number(xong.tong_tien).toLocaleString('vi-VN')} đ`,
    });
    const { rows: [chu] } = await client.query(
      `SELECT e.nguoi_dung_id AS id, u.ho_ten AS ten FROM nha_tuyen_dung e, ho_so_sinh_vien p
       JOIN nguoi_dung u ON u.id = p.nguoi_dung_id WHERE e.id = $1 AND p.id = $2`, [xong.ntd_id, xong.sinh_vien_id]);
    await guiThongBao(client, [chu.id], {
      nguoiGui: req.nguoiDung.id, loai: 'LUONG', tieuDe: `Đến lúc trả lương cho ${chu.ten}`,
      noiDung: `Kỳ ${xong.ky}, ${Number(xong.tong_tien).toLocaleString('vi-VN')} đ. Mở Bảng công để xem nơi nhận.`,
    });
    return { id: xong.id, status: xong.status };
  });
  if (!bangLuong) return res.status(404).json({ loi: 'Không tìm thấy bảng lương đang chờ duyệt' });
  res.json(bangLuong);
}));

// Gắn cờ: tin vẫn hiển thị nhưng kèm cảnh báo cho sinh viên. Người đăng tin được báo lý do.
router.patch('/jobs/:id/flag', asyncHandler(async (req,res) => {
  const reason = req.body.decision === 'UNFLAG' ? null : req.body.reason;
  if (reason !== null && (typeof reason !== 'string' || !reason.trim() || reason.length>500)) {
    return res.status(400).json({loi:'Nhập lý do gắn cờ, tối đa 500 ký tự'});
  }
  const lyDo = reason?.trim() || null;
  const tin = await trongGiaoDich(async (client) => {
    const { rows: [daDoi] } = await client.query(
      `UPDATE tin_tuyen_dung SET ly_do_gan_co = $2 WHERE id = $1
       RETURNING id, ly_do_gan_co AS "flagReason"`, [req.params.id, lyDo]);
    if (!daDoi) return null;
    const { title, ownerId } = await thongTinTin(client, daDoi.id);
    await guiThongBao(client, [ownerId], {
      nguoiGui: req.nguoiDung.id, loai: 'GAN_CO', tinId: daDoi.id,
      tieuDe: lyDo ? 'Tin của bạn bị gắn cờ' : 'Tin của bạn đã được bỏ cờ',
      noiDung: lyDo ? `${title}. Lý do: ${lyDo}` : title,
    });
    return daDoi;
  });
  if (!tin) return res.status(404).json({loi:'Không tìm thấy tin'});
  res.json(tin);
}));

// Bình luận bị người dùng gắn cờ, chờ quản trị viên quyết định.
router.get('/comments', asyncHandler(async (req, res) => {
  const { rows } = await truyVan(
    `SELECT c.id, c.noi_dung AS content, c.ly_do_gan_co AS "flagReason", c.tao_luc AS "createdAt",
       u.ho_ten AS author, u.vai_tro AS "authorRole", j.id AS "jobId", j.tieu_de AS title
     FROM binh_luan c JOIN nguoi_dung u ON u.id = c.nguoi_dung_id
     JOIN tin_tuyen_dung j ON j.id = c.tin_id
     WHERE c.ly_do_gan_co IS NOT NULL AND NOT c.da_an ORDER BY c.id DESC`);
  res.json({ comments: rows });
}));

// HIDE ẩn bình luận (và các trả lời bên dưới). KEEP bỏ cờ, giữ nguyên bình luận.
router.patch('/comments/:id/review', asyncHandler(async (req, res) => {
  const { decision } = req.body;
  if (!['HIDE', 'KEEP'].includes(decision)) return res.status(400).json({ loi: 'Quyết định không hợp lệ' });
  const binhLuan = await trongGiaoDich(async (client) => {
    const { rows: [cu] } = await client.query(
      `SELECT id, tin_id, nguoi_dung_id, noi_dung, ly_do_gan_co FROM binh_luan
       WHERE id = $1 AND ly_do_gan_co IS NOT NULL AND NOT da_an FOR UPDATE`, [req.params.id]);
    if (!cu) return null;
    await client.query(
      `UPDATE binh_luan SET da_an = ($2 = 'HIDE'),
         ly_do_gan_co = CASE WHEN $2 = 'HIDE' THEN ly_do_gan_co END WHERE id = $1`, [cu.id, decision]);
    if (decision === 'HIDE') {
      await guiThongBao(client, [cu.nguoi_dung_id], {
        nguoiGui: req.nguoiDung.id, loai: 'GAN_CO', tinId: cu.tin_id, tieuDe: 'Bình luận của bạn đã bị ẩn',
        noiDung: `${cu.ly_do_gan_co}: “${rutGon(cu.noi_dung)}”`,
      });
    }
    return { id: cu.id, hidden: decision === 'HIDE' };
  });
  if (!binhLuan) return res.status(404).json({ loi: 'Không tìm thấy bình luận đang bị gắn cờ' });
  res.json(binhLuan);
}));

router.get('/shifts', asyncHandler(async (req,res) => {
  const result = await truyVan(
    `SELECT s.id, j.tieu_de AS title, e.ten_cong_ty AS company, s.ngay::text AS "workDate",
       s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime", s.dong_nhan AS closed,
       s.so_nguoi_can AS "neededWorkers", s.so_nguoi_da_nhan AS "claimedWorkers",
       (s.ngay + s.gio_ket_thuc) <= ${GIO_VN} AS ended
     FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id=s.tin_id JOIN nha_tuyen_dung e ON e.id=j.ntd_id
     ORDER BY ended, s.ngay, s.gio_bat_dau, s.id`);
  res.json({shifts:result.rows});
}));

router.patch('/shifts/:id', asyncHandler(async (req,res) => {
  if (typeof req.body.closed !== 'boolean') return res.status(400).json({loi:'Trạng thái không hợp lệ'});
  const result = await truyVan(
    `UPDATE ca_lam_viec SET dong_nhan=$2 WHERE id=$1
      AND (ngay + gio_ket_thuc) > ${GIO_VN} RETURNING id, dong_nhan AS closed`,
    [req.params.id,req.body.closed]);
  if (!result.rows.length) return res.status(409).json({loi:'Ca không tồn tại hoặc đã kết thúc'});
  res.json(result.rows[0]);
}));

module.exports = router;
