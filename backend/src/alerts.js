// Cảnh báo cho sinh viên. Không lưu vào bảng nào: mỗi lần mở app đều tính lại từ dữ liệu thật,
// nên việc nào xử lý xong thì cảnh báo của việc đó tự mất.
const { layBangCong } = require('./timesheet');
const attendance = require('./attendance');

const GIO = 3_600_000;
const NHAC_TRUOC = 3; // Nhắc trước giờ làm 3 tiếng.
const gioCa = (ca) => `${ca.startTime.slice(0, 5)} – ${ca.endTime.slice(0, 5)}`;
const moc = (ngay, gio) => +new Date(`${ngay}T${gio.slice(0, 8)}+07:00`);

/** Cảnh báo của một ca, hoặc null. */
function canhBaoCa(ca, luc) {
  const conLai = moc(ca.workDate, ca.startTime) - luc;
  const quaGio = luc - moc(ca.workDate, ca.endTime);
  const tao = (type, urgent, title, body) => ({ type, urgent, title, body, target: 'SHIFTS', jobId: ca.jobId });
  if (ca.state === 'CHUA_VAO') {
    return tao('CHUA_VAO_CA', true, 'Ca đã bắt đầu, bạn chưa vào ca', `${ca.title}, ${gioCa(ca)}`);
  }
  if (ca.state === 'SAP_TOI' && conLai <= NHAC_TRUOC * GIO) {
    const phut = Math.max(1, Math.round(conLai / 60_000));
    const khi = phut < 60 ? `${phut} phút` : `${Math.floor(phut / 60)} giờ${phut % 60 ? ` ${phut % 60} phút` : ''}`;
    return tao('SAP_VAO_CA', phut <= 15, `Còn ${khi} nữa tới giờ làm`, `${ca.title}, ${gioCa(ca)}`);
  }
  if (ca.state === 'DANG_LAM' && quaGio >= 0) {
    return tao('DEN_GIO_RA', true, 'Ca đã hết giờ, nhớ ra ca', `${ca.title}, ${gioCa(ca)}`);
  }
  if (ca.state === 'THIEU_GIO_RA' && !ca.disputed && ca.reviewStatus !== 'TU_CHOI' && quaGio < 7 * 24 * GIO) {
    return tao('QUEN_RA_CA', true, 'Bạn quên ra ca', `${ca.title}. Ra ca ngay hoặc nhờ nhà tuyển dụng bổ sung giờ.`);
  }
  if (ca.reviewStatus === 'TU_CHOI' && !ca.disputed && quaGio < 30 * 24 * GIO) {
    return tao('CONG_BI_TU_CHOI', true, 'Công bị từ chối', `${ca.title}. Bạn được khiếu nại một lần.`);
  }
  return null;
}

async function layCanhBao(client, sinhVien, luc = +attendance.now()) {
  const doc = async (sql) => (await client.query(sql, [sinhVien])).rows;
  const cua = 'JOIN ho_so_sinh_vien p ON p.nguoi_dung_id = $1';
  const congs = await layBangCong(client, { sinhVien });
  const ds = congs.map((ca) => canhBaoCa(ca, luc)).filter(Boolean);

  // Tin bị gắn cờ mà sinh viên đang chờ duyệt hoặc còn ca sắp làm. Không nêu lý do nội bộ.
  const biCo = await doc(
    `SELECT DISTINCT j.id, j.tieu_de AS title FROM tin_tuyen_dung j ${cua}
     WHERE j.ly_do_gan_co IS NOT NULL AND (
       EXISTS (SELECT 1 FROM ung_tuyen a WHERE a.tin_id = j.id AND a.sinh_vien_id = p.id AND a.trang_thai = 'CHO_DUYET')
       OR EXISTS (SELECT 1 FROM nhan_ca n JOIN ca_lam_viec s ON s.id = n.ca_id WHERE s.tin_id = j.id
         AND n.sinh_vien_id = p.id AND n.trang_thai = 'DA_NHAN'
         AND (s.ngay + s.gio_ket_thuc) AT TIME ZONE 'Asia/Ho_Chi_Minh' > NOW())) ORDER BY j.id`);
  for (const tin of biCo) {
    ds.push({ type: 'TIN_BI_GAN_CO', urgent: true, title: 'Tin đang được kiểm tra', target: 'JOB', jobId: tin.id,
      body: `${tin.title}. Đừng chuyển tiền hay gửi giấy tờ lúc này.` });
  }

  const choNhan = await doc(
    `SELECT b.tong_tien AS amount, e.ten_cong_ty AS company FROM bang_luong b ${cua}
     JOIN nha_tuyen_dung e ON e.id = b.ntd_id
     WHERE b.sinh_vien_id = p.id AND b.da_tra_luc IS NOT NULL AND b.nhan_luc IS NULL ORDER BY b.ky DESC`);
  for (const luong of choNhan) {
    ds.push({ type: 'XAC_NHAN_LUONG', urgent: false, title: 'Bạn đã nhận được lương chưa?', target: 'PAYROLL', jobId: null,
      body: `${luong.company} báo đã trả ${Number(luong.amount).toLocaleString('vi-VN')} đ` });
  }

  const [hoSo] = await doc('SELECT cach_nhan_tien AS method FROM ho_so_sinh_vien WHERE nguoi_dung_id = $1');
  if (hoSo && !hoSo.method && congs.length > 0) {
    ds.push({ type: 'THIEU_CACH_NHAN', urgent: false, title: 'Chọn cách nhận lương', target: 'PAYOUT', jobId: null,
      body: 'Nhà tuyển dụng cần biết trả bạn bằng tiền mặt, ngân hàng hay ví.' });
  }
  return ds.sort((a, b) => b.urgent - a.urgent);
}

module.exports = { layCanhBao, canhBaoCa };
