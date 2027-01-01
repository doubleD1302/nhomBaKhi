// Bảng công của từng người trong từng ca: giờ vào, giờ ra, tiền công, vi phạm.
// Mọi màn hình (nhà tuyển dụng, sinh viên, quản trị) đều đọc qua file này nên số liệu luôn khớp nhau.
const attendance = require('./attendance');
const { haversineMeters } = require('./utils');
const { guiThongBao, dsQuanTri } = require('./notify');

const PHUT = 60_000;
const CHO_PHEP_LECH = 5; // Lệch dưới 5 phút không tính là trễ hay về sớm.
const CHO_RA_MUON = 30; // Quá 30 phút sau khi hết ca mà chưa ra ca thì coi là quên.

/**
 * Đọc bảng công. Điều kiện nào bỏ trống thì không lọc theo điều kiện đó.
 * chuTin, sinhVien: mã người dùng. ky: "2027-01". nguoiXem: để biết người này đã đánh giá chưa.
 */
async function layBangCong(client, { nhanCa = null, ca = null, chuTin = null, sinhVien = null, ky = null, nguoiXem = null }) {
  const { rows } = await client.query(
    `SELECT n.id AS "claimId", c.id AS "attendanceId", s.id AS "shiftId", j.id AS "jobId", j.tieu_de AS title,
       p.id AS "studentId", u.id AS "studentUserId", u.ho_ten AS "studentName",
       e.nguoi_dung_id AS "employerUserId", e.ten_cong_ty AS company,
       s.ngay::text AS "workDate", s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime",
       (s.ngay + s.gio_bat_dau) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS starts,
       (s.ngay + s.gio_ket_thuc) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS ends,
       j.luong_theo_gio AS "hourlyWage", j.vi_do, j.kinh_do,
       c.check_in_luc AS "checkInAt", c.check_out_luc AS "checkOutAt", c.so_gio AS "recordedHours",
       c.vi_do_in, c.kinh_do_in, c.vi_do_out, c.kinh_do_out,
       c.trang_thai_duyet AS "reviewStatus", c.canh_bao AS warning,
       c.giai_trinh AS explanation, c.ly_do_tu_choi AS "rejectReason", c.khieu_nai_luc IS NOT NULL AS disputed,
       (SELECT d.sao FROM danh_gia d WHERE d.nhan_ca_id = n.id AND d.nguoi_gui_id = $6) AS "myStars"
     FROM nhan_ca n JOIN ca_lam_viec s ON s.id = n.ca_id
     JOIN tin_tuyen_dung j ON j.id = s.tin_id JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     JOIN ho_so_sinh_vien p ON p.id = n.sinh_vien_id JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
     LEFT JOIN cham_cong c ON c.nhan_ca_id = n.id
     WHERE n.trang_thai = 'DA_NHAN'
       AND ($1::int IS NULL OR n.id = $1) AND ($2::int IS NULL OR s.id = $2)
       AND ($3::int IS NULL OR e.nguoi_dung_id = $3) AND ($4::int IS NULL OR u.id = $4)
       AND ($5::text IS NULL OR TO_CHAR(s.ngay, 'YYYY-MM') = $5)
     ORDER BY s.ngay, s.gio_bat_dau, u.ho_ten, n.id`, [nhanCa, ca, chuTin, sinhVien, ky, nguoiXem]);
  return rows.map((row) => phanTich(row));
}

/** Tính trạng thái, giờ làm, tiền công và vi phạm của một dòng công. */
function phanTich(row, luc = attendance.now()) {
  const [batDau, ketThuc, bayGio] = [+new Date(row.starts), +new Date(row.ends), +luc];
  const vao = row.checkInAt && +new Date(row.checkInAt);
  const ra = row.checkOutAt && +new Date(row.checkOutAt);
  const soPhut = (ms) => Math.round(ms / PHUT);

  let state = 'DA_XONG';
  if (!vao) state = bayGio < batDau ? 'SAP_TOI' : bayGio < ketThuc ? 'CHUA_VAO' : 'VANG_MAT';
  else if (!ra) state = bayGio <= ketThuc + CHO_RA_MUON * PHUT ? 'DANG_LAM' : 'THIEU_GIO_RA';

  const violations = [];
  const them = (type, label) => violations.push({ type, label });
  if (state === 'VANG_MAT') them('VANG_MAT', 'Vắng mặt');
  if (state === 'CHUA_VAO' && bayGio > batDau + CHO_PHEP_LECH * PHUT) {
    them('CHUA_VAO', `Chưa vào ca, trễ ${soPhut(bayGio - batDau)} phút`);
  }
  if (vao > batDau + CHO_PHEP_LECH * PHUT) them('DI_TRE', `Đi trễ ${soPhut(vao - batDau)} phút`);
  if (ra && ra < ketThuc - CHO_PHEP_LECH * PHUT) them('VE_SOM', `Về sớm ${soPhut(ketThuc - ra)} phút`);
  if (state === 'THIEU_GIO_RA') them('THIEU_GIO_RA', 'Quên ra ca');
  const xaVao = khoangCach(row, row.vi_do_in, row.kinh_do_in);
  const xaRa = khoangCach(row, row.vi_do_out, row.kinh_do_out);
  if (xaVao > attendance.radius()) them('SAI_CHO_VAO', `Vào ca cách nơi làm ${xaVao} m`);
  if (xaRa > attendance.radius()) them('SAI_CHO_RA', `Ra ca cách nơi làm ${xaRa} m`);

  // Có giờ ra thì dùng giờ đã chốt. Đang làm thì tạm tính tới lúc này. Quên ra ca thì chờ bổ sung.
  let hours = 0;
  if (ra) hours = Number(row.recordedHours) || 0;
  else if (state === 'DANG_LAM') hours = Math.max(0, Math.min(bayGio, ketThuc) - Math.max(vao, batDau)) / (60 * PHUT);
  hours = Math.round(hours * 100) / 100;
  const pay = row.reviewStatus === 'TU_CHOI' ? 0 : Math.round(hours * row.hourlyWage);

  // Chỉ trả khoảng cách, không trả tọa độ của sinh viên.
  const { vi_do, kinh_do, vi_do_in, kinh_do_in, vi_do_out, kinh_do_out, recordedHours, starts, ends, ...cong } = row;
  return { ...cong, state, violations, hours, pay, ended: bayGio >= ketThuc };
}

/** Mét, làm tròn. Tọa độ trống hoặc đã xóa theo yêu cầu (0, 0) thì trả về 0. */
function khoangCach(row, viDo, kinhDo) {
  if (viDo == null || (viDo === 0 && kinhDo === 0)) return 0;
  return Math.round(haversineMeters(viDo, kinhDo, row.vi_do, row.kinh_do));
}

/** Cộng dồn để hiện ở đầu màn hình và trong bảng công tháng. */
function tongKet(congs) {
  const tong = { shifts: congs.length, hours: 0, approvedPay: 0, pendingPay: 0, violations: 0, absent: 0 };
  for (const cong of congs) {
    tong.hours += cong.hours;
    tong[cong.reviewStatus === 'DA_DUYET' ? 'approvedPay' : 'pendingPay'] += cong.pay;
    tong.violations += cong.violations.length;
    if (cong.state === 'VANG_MAT') tong.absent += 1;
  }
  tong.hours = Math.round(tong.hours * 100) / 100;
  return tong;
}

/**
 * Duyệt hoặc từ chối một dòng công. Quản trị viên duyệt được mọi dòng (chuTin = null).
 * Nhà tuyển dụng chỉ duyệt ca của mình, và không xử lại dòng sinh viên đã khiếu nại.
 */
async function duyetCong(client, { id, dongY, lyDo = null, nguoiDuyet, chuTin = null }) {
  const { rows: [xong] } = await client.query(
    `UPDATE cham_cong c SET trang_thai_duyet = $2, ly_do_tu_choi = $3
     FROM nhan_ca n JOIN ca_lam_viec s ON s.id = n.ca_id
     JOIN tin_tuyen_dung j ON j.id = s.tin_id JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE c.id = $1 AND n.id = c.nhan_ca_id AND c.trang_thai_duyet IN ('CHO_DUYET','CAN_DUYET_THU_CONG')
       AND ($4::int IS NULL OR (e.nguoi_dung_id = $4 AND c.khieu_nai_luc IS NULL))
       AND ($2 <> 'DA_DUYET' OR (c.check_out_luc > c.check_in_luc AND c.so_gio > 0
         AND c.so_gio <= ROUND((EXTRACT(EPOCH FROM (s.gio_ket_thuc - s.gio_bat_dau)) / 3600)::numeric, 2)
         AND NOT EXISTS (SELECT 1 FROM bang_luong b WHERE b.sinh_vien_id = n.sinh_vien_id
           AND b.ntd_id = j.ntd_id AND b.ky = TO_CHAR(s.ngay, 'YYYY-MM') AND b.trang_thai = 'DA_DUYET')))
     RETURNING c.id, c.nhan_ca_id, c.trang_thai_duyet AS status`,
    [id, dongY ? 'DA_DUYET' : 'TU_CHOI', dongY ? null : lyDo, chuTin]);
  if (!xong) return null;
  const [cong] = await layBangCong(client, { nhanCa: xong.nhan_ca_id });
  await guiThongBao(client, [cong.studentUserId], {
    nguoiGui: nguoiDuyet, loai: 'LUONG', tinId: cong.jobId,
    tieuDe: dongY ? 'Giờ công đã được duyệt' : 'Giờ công không được duyệt',
    noiDung: dongY ? `${cong.title}, ${cong.hours} giờ, ${cong.pay.toLocaleString('vi-VN')} đ`
      : `${cong.title}. ${lyDo ? `Lý do: ${lyDo}. ` : ''}Bạn có thể gửi giải trình trong mục Ca làm.`,
  });
  return { id: xong.id, status: xong.status };
}

/** Báo nhà tuyển dụng khi lần vào hoặc ra ca vừa rồi có vi phạm. Vào đúng giờ thì không làm phiền. */
async function baoViPham(client, nhanCa, luotVao) {
  const [cong] = await layBangCong(client, { nhanCa });
  const canXem = luotVao ? ['DI_TRE', 'SAI_CHO_VAO'] : ['VE_SOM', 'SAI_CHO_RA'];
  const loi = cong.violations.filter((v) => canXem.includes(v.type));
  if (loi.length === 0) return;
  await guiThongBao(client, [cong.employerUserId], {
    nguoiGui: cong.studentUserId, loai: 'CA_LAM', tinId: cong.jobId,
    tieuDe: `${cong.studentName}: ${loi[0].label.toLowerCase()}`,
    noiDung: `${cong.title}. ${loi.map((v) => v.label).join(', ')}.`,
  });
}

/** Sinh viên giải trình. Công đã bị từ chối thì được khiếu nại một lần, quản trị viên quyết định. */
async function giaiTrinh(client, { nhanCa, nguoiGui, noiDung }) {
  const [cong] = await layBangCong(client, { nhanCa, sinhVien: nguoiGui });
  if (!cong) return { code: 404, loi: 'Không tìm thấy ca đã nhận' };
  if (!cong.attendanceId || cong.reviewStatus === 'DA_DUYET' || cong.disputed) {
    return { code: 409, loi: 'Ca này không cần hoặc đã gửi giải trình' };
  }
  const khieuNai = cong.reviewStatus === 'TU_CHOI';
  await client.query(
    `UPDATE cham_cong SET giai_trinh = $2, trang_thai_duyet = 'CAN_DUYET_THU_CONG',
       khieu_nai_luc = CASE WHEN $3::boolean THEN NOW() END WHERE id = $1`, [cong.attendanceId, noiDung, khieuNai]);
  await guiThongBao(client, [cong.employerUserId], {
    nguoiGui, loai: 'CA_LAM', tinId: cong.jobId,
    tieuDe: `${cong.studentName} gửi giải trình`, noiDung: `${cong.title}: ${noiDung}`,
  });
  if (khieuNai) {
    await guiThongBao(client, await dsQuanTri(client), {
      nguoiGui, loai: 'LUONG', tinId: cong.jobId,
      tieuDe: 'Khiếu nại giờ công', noiDung: `${cong.studentName}, ${cong.title}: ${noiDung}`,
    });
  }
  return { id: cong.attendanceId, status: 'CAN_DUYET_THU_CONG', disputed: khieuNai };
}

/** Hai bên đánh giá nhau sau ca. Mỗi người một lần cho mỗi ca, và sinh viên phải có mặt. */
async function danhGia(client, { nhanCa, nguoiGui, sao, nhanXet }) {
  const [cong] = await layBangCong(client, { nhanCa, nguoiXem: nguoiGui });
  if (!cong || ![cong.studentUserId, cong.employerUserId].includes(nguoiGui)) {
    return { code: 404, loi: 'Không tìm thấy ca' };
  }
  if (!cong.checkInAt || !cong.ended) return { code: 409, loi: 'Chỉ đánh giá được sau khi ca kết thúc' };
  if (cong.myStars) return { code: 409, loi: 'Bạn đã đánh giá ca này' };
  const laSinhVien = nguoiGui === cong.studentUserId;
  const nguoiNhan = laSinhVien ? cong.employerUserId : cong.studentUserId;
  await client.query(
    'INSERT INTO danh_gia (nhan_ca_id, nguoi_gui_id, nguoi_nhan_id, sao, nhan_xet) VALUES ($1, $2, $3, $4, $5)',
    [nhanCa, nguoiGui, nguoiNhan, sao, nhanXet]);
  await guiThongBao(client, [nguoiNhan], {
    nguoiGui, loai: 'CA_LAM', tinId: cong.jobId,
    tieuDe: `${laSinhVien ? cong.studentName : cong.company} đánh giá ${sao} sao`,
    noiDung: nhanXet ? `${cong.title}: “${nhanXet}”` : cong.title,
  });
  return { stars: sao };
}

// Mảnh SQL dùng ở danh sách ứng viên và tin tuyển dụng. nguoi là biểu thức trả về mã người dùng.
const diemTrungBinh = (nguoi) => `(SELECT ROUND(AVG(d.sao), 1)::float FROM danh_gia d WHERE d.nguoi_nhan_id = ${nguoi})`;
const soDanhGia = (nguoi) => `(SELECT COUNT(*)::int FROM danh_gia d WHERE d.nguoi_nhan_id = ${nguoi})`;

module.exports = {
  layBangCong, phanTich, tongKet, duyetCong, baoViPham, giaiTrinh, danhGia, diemTrungBinh, soDanhGia,
};
