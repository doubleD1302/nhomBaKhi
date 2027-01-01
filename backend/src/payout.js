// Cách sinh viên nhận lương, và việc trả lương giữa hai bên.
// Ứng dụng không chuyển tiền. Nhà tuyển dụng tự trả bên ngoài rồi đánh dấu, sinh viên xác nhận lại.
const { guiThongBao, dsQuanTri } = require('./notify');
const { timNganHang, maVietQr } = require('./vietqr');

const CACH_NHAN = { TIEN_MAT: 'tiền mặt', NGAN_HANG: 'chuyển khoản', VI_DIEN_TU: 'ví điện tử' };
const tien = (so) => `${Number(so).toLocaleString('vi-VN')} đ`;
const thang = (ky) => `tháng ${Number(ky.slice(5))}/${ky.slice(0, 4)}`;

/** Đọc và kiểm tra cách nhận tiền gửi lên. Trả về { loi } khi sai. */
function docCachNhan({ method, provider, account, holder } = {}) {
  if (!Object.hasOwn(CACH_NHAN, method)) return { loi: 'Chọn tiền mặt, ngân hàng hoặc ví điện tử' };
  if (method === 'TIEN_MAT') return { method, provider: '', account: '', holder: '' };
  const chu = (v) => (typeof v === 'string' ? v.trim() : '');
  const so = chu(account).replace(/[\s.-]/g, '');
  const moi = { method, provider: chu(provider), account: so, holder: chu(holder).toLocaleUpperCase('vi-VN') };
  if (!moi.provider || moi.provider.length > 80) {
    return { loi: method === 'NGAN_HANG' ? 'Nhập tên ngân hàng' : 'Nhập tên ví điện tử' };
  }
  if (method === 'NGAN_HANG') {
    const nganHang = timNganHang(moi.provider);
    if (!nganHang) return { loi: 'Chọn ngân hàng có trong danh sách' };
    [, moi.provider] = nganHang;
    if (!/^\d{6,19}$/.test(so)) return { loi: 'Số tài khoản gồm 6 đến 19 chữ số' };
  }
  if (method === 'VI_DIEN_TU' && !/^0\d{9}$/.test(so)) return { loi: 'Số điện thoại ví gồm 10 chữ số, bắt đầu bằng 0' };
  if (!moi.holder || moi.holder.length > 120) return { loi: 'Nhập tên chủ tài khoản' };
  return moi;
}

/** Mã QR để nhà tuyển dụng quét bằng app ngân hàng. Ví và tiền mặt không có mã, trả về null. */
function qrTraLuong({ payrollId, amount, payout }, ky) {
  const nganHang = payout?.method === 'NGAN_HANG' && timNganHang(payout.provider);
  if (!nganHang || Number(amount) <= 0) return null;
  return maVietQr({ bin: nganHang[0], account: payout.account, amount: Number(amount),
    note: `Luong T${Number(ky.slice(5))} ${ky.slice(0, 4)} HKJ${payrollId}` });
}

/** Nhà tuyển dụng đánh dấu đã trả. Chỉ với bảng lương đã chốt của chính họ, và chưa trả. */
async function danhDauDaTra(client, { id, chuTin }) {
  const { rows: [luong] } = await client.query(
    `UPDATE bang_luong b SET da_tra_luc = NOW(), cach_tra = COALESCE(p.cach_nhan_tien, 'TIEN_MAT')
     FROM nha_tuyen_dung e, ho_so_sinh_vien p
     WHERE b.id = $1 AND e.id = b.ntd_id AND e.nguoi_dung_id = $2 AND p.id = b.sinh_vien_id
       AND b.trang_thai = 'DA_DUYET' AND b.da_tra_luc IS NULL
     RETURNING b.id, b.ky, b.tong_tien, b.cach_tra, b.da_tra_luc AS "paidAt",
       p.nguoi_dung_id AS "studentUserId", e.ten_cong_ty AS company`, [id, chuTin]);
  if (!luong) return null;
  await guiThongBao(client, [luong.studentUserId], {
    nguoiGui: chuTin, loai: 'LUONG', tieuDe: `${luong.company} đã trả lương ${thang(luong.ky)}`,
    noiDung: `${tien(luong.tong_tien)}, ${CACH_NHAN[luong.cach_tra]}. Vào mục Lương để xác nhận đã nhận.`,
  });
  return { id: luong.id, paidAt: luong.paidAt, method: luong.cach_tra };
}

/** Sinh viên xác nhận. Chưa nhận được thì kỳ lương quay về "chưa trả", hai bên và quản trị viên cùng biết. */
async function xacNhanNhanTien(client, { id, sinhVien, daNhan }) {
  const { rows: [luong] } = await client.query(
    `UPDATE bang_luong b SET nhan_luc = CASE WHEN $3::boolean THEN NOW() END,
       da_tra_luc = CASE WHEN $3::boolean THEN b.da_tra_luc END
     FROM nha_tuyen_dung e, ho_so_sinh_vien p JOIN nguoi_dung u ON u.id = p.nguoi_dung_id
     WHERE b.id = $1 AND e.id = b.ntd_id AND p.id = b.sinh_vien_id AND u.id = $2
       AND b.da_tra_luc IS NOT NULL AND b.nhan_luc IS NULL
     RETURNING b.id, b.ky, b.tong_tien, b.nhan_luc AS "receivedAt",
       e.nguoi_dung_id AS "employerUserId", u.ho_ten AS ten`, [id, sinhVien, daNhan]);
  if (!luong) return null;
  const nguoiNhan = daNhan ? [luong.employerUserId] : [luong.employerUserId, ...await dsQuanTri(client)];
  await guiThongBao(client, nguoiNhan, {
    nguoiGui: sinhVien, loai: 'LUONG',
    tieuDe: daNhan ? `${luong.ten} đã nhận lương` : `${luong.ten} báo chưa nhận được lương`,
    noiDung: `Lương ${thang(luong.ky)}, ${tien(luong.tong_tien)}.`,
  });
  return { id: luong.id, receivedAt: luong.receivedAt };
}

module.exports = { docCachNhan, qrTraLuong, danhDauDaTra, xacNhanNhanTien };
