// Toàn bộ luật về lịch làm nằm ở đây. Các route chỉ gọi lại, không viết lại luật.
const SO_CA_TOI_DA = 30;
const HUY_TRUOC_GIO = 12;

// Điều kiện SQL dùng chung. Bảng ca_lam_viec luôn có bí danh s.
const GIO_VN = "(CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh')";
const CA_CON_MO = `(NOT s.dong_nhan AND (s.ngay + s.gio_ket_thuc) > ${GIO_VN})`;
// Ca khớp khi nằm trọn trong một khung giờ rảnh của sinh viên.
const khopLichRanh = (sinhVien) => `EXISTS (
  SELECT 1 FROM khung_gio_ranh r WHERE r.sinh_vien_id = ${sinhVien}
    AND r.thu_trong_tuan = EXTRACT(ISODOW FROM s.ngay)
    AND r.gio_bat_dau <= s.gio_bat_dau AND r.gio_ket_thuc >= s.gio_ket_thuc)`;
// Ca trùng khi sinh viên đã nhận một ca khác giao với khoảng giờ này.
const trungCaDaNhan = (sinhVien) => `EXISTS (
  SELECT 1 FROM nhan_ca n JOIN ca_lam_viec k ON k.id = n.ca_id
  WHERE n.sinh_vien_id = ${sinhVien} AND n.trang_thai = 'DA_NHAN' AND k.id <> s.id
    AND k.ngay = s.ngay AND k.gio_bat_dau < s.gio_ket_thuc AND k.gio_ket_thuc > s.gio_bat_dau)`;

// Chủ tin gỡ được ca chưa bắt đầu, chưa từng có ai nhận, miễn là tin vẫn còn ca khác.
const CA_XOA_DUOC = `((s.ngay + s.gio_bat_dau) > ${GIO_VN}
  AND NOT EXISTS (SELECT 1 FROM nhan_ca n WHERE n.ca_id = s.id)
  AND (SELECT COUNT(*) FROM ca_lam_viec k WHERE k.tin_id = s.tin_id) > 1)`;

/** Ví dụ: 08:00–12:00 ngày 15/01/2027. Dùng trong nội dung thông báo. */
function moTaCa({ workDate, startTime, endTime }) {
  const [nam, thang, ngay] = workDate.split('-');
  return `${startTime.slice(0, 5)}–${endTime.slice(0, 5)} ngày ${ngay}/${thang}/${nam}`;
}

/** Trả về câu báo lỗi, hoặc null khi ca hợp lệ. */
function loiCa(ca) {
  const { workDate, startTime, endTime, neededWorkers } = ca || {};
  const gio = (t) => typeof t === 'string' && /^(?:[01]\d|2[0-3]):[0-5]\d$/.test(t);
  if (typeof workDate !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(workDate)
      || !gio(startTime) || !gio(endTime) || startTime >= endTime
      || !Number.isInteger(neededWorkers) || neededWorkers < 1 || neededWorkers > 2147483647) {
    return 'Thông tin ca làm không hợp lệ';
  }
  const ngay = new Date(workDate + 'T00:00:00Z');
  if (!Number.isFinite(+ngay) || ngay.toISOString().slice(0, 10) !== workDate
      || new Date(`${workDate}T${endTime}:00+07:00`) <= new Date()) {
    return 'Ngày giờ không hợp lệ hoặc ca đã kết thúc';
  }
  return null;
}

/** Tin tuyển dụng phải có lịch ngay khi đăng: từ 1 đến 30 ca, không trùng nhau. */
function loiLich(danhSach) {
  if (!Array.isArray(danhSach) || danhSach.length === 0) {
    return 'Tin tuyển dụng phải có ít nhất một ca làm';
  }
  if (danhSach.length > SO_CA_TOI_DA) return `Mỗi tin tối đa ${SO_CA_TOI_DA} ca làm`;
  const daCo = new Set();
  for (const ca of danhSach) {
    const loi = loiCa(ca);
    if (loi) return loi;
    const khoa = `${ca.workDate} ${ca.startTime} ${ca.endTime}`;
    if (daCo.has(khoa)) return 'Lịch làm có hai ca giống nhau';
    daCo.add(khoa);
  }
  return null;
}

/**
 * Lịch của nhiều tin trong một lần đọc. Kết quả là Map: mã tin -> danh sách ca.
 * Có sinhVienId thì mỗi ca kèm: khớp giờ rảnh, trùng ca đã nhận, đã nhận chưa.
 */
async function layLich(truyVan, tinIds, sinhVienId = null, chiCaConMo = false) {
  const { rows } = await truyVan(
    `SELECT s.tin_id AS "jobId", s.id, s.ngay::text AS "workDate",
       s.gio_bat_dau AS "startTime", s.gio_ket_thuc AS "endTime",
       s.so_nguoi_can AS "neededWorkers", s.so_nguoi_da_nhan AS "claimedWorkers",
       ${CA_CON_MO} AS open, ${khopLichRanh('$2::int')} AS matches, ${trungCaDaNhan('$2::int')} AS conflicts,
       EXISTS (SELECT 1 FROM nhan_ca n WHERE n.ca_id = s.id AND n.sinh_vien_id = $2::int
         AND n.trang_thai = 'DA_NHAN') AS mine
     FROM ca_lam_viec s WHERE s.tin_id = ANY($1::int[]) AND (NOT $3::boolean OR ${CA_CON_MO})
     ORDER BY s.ngay, s.gio_bat_dau, s.id`, [tinIds, sinhVienId, chiCaConMo]);
  const lich = new Map(tinIds.map((id) => [id, []]));
  for (const { jobId, ...ca } of rows) lich.get(jobId).push(ca);
  return lich;
}

async function themCa(client, tinId, ca) {
  const { rows: [moi] } = await client.query(
    `INSERT INTO ca_lam_viec (tin_id, ngay, gio_bat_dau, gio_ket_thuc, so_nguoi_can)
     VALUES ($1, $2, $3, $4, $5) RETURNING id, tin_id AS "jobId", ngay::text AS "workDate"`,
    [tinId, ca.workDate, ca.startTime, ca.endTime, ca.neededWorkers],
  );
  return moi;
}

/**
 * Xếp một sinh viên vào một ca. Dùng ở hai nơi: sinh viên tự nhận ca,
 * và nhà tuyển dụng duyệt đơn (các ca sinh viên đã chọn được xếp luôn).
 * Phải chạy trong giao dịch: FOR UPDATE giữ chỗ để hai người không cùng nhận suất cuối.
 */
async function nhanCa(client, caId, sinhVienId) {
  await client.query('SELECT id FROM ho_so_sinh_vien WHERE id = $1 FOR UPDATE', [sinhVienId]);
  const { rows: [ca] } = await client.query(
    `SELECT s.id, s.tin_id, s.so_nguoi_can, s.so_nguoi_da_nhan
     FROM ca_lam_viec s JOIN tin_tuyen_dung j ON j.id = s.tin_id
     JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE s.id = $1 AND ${CA_CON_MO} AND j.trang_thai_duyet = 'DA_DUYET'
       AND e.trang_thai_duyet = 'DA_DUYET' AND e.da_xac_minh
       AND NOT EXISTS (SELECT 1 FROM chan_ntd WHERE ntd_id = e.id AND sinh_vien_id = $2)
     FOR UPDATE OF s`, [caId, sinhVienId]);
  if (!ca) return { error: 'NOT_FOUND' };

  const { rows: [kiemTra] } = await client.query(
    `SELECT ${trungCaDaNhan('$2')} AS trung,
       EXISTS (SELECT 1 FROM nhan_ca WHERE ca_id = s.id AND sinh_vien_id = $2 AND trang_thai = 'DA_NHAN') AS da_nhan,
       EXISTS (SELECT 1 FROM ung_tuyen WHERE tin_id = s.tin_id AND sinh_vien_id = $2
         AND trang_thai = 'DA_DUYET') AS da_duyet
     FROM ca_lam_viec s WHERE s.id = $1`, [caId, sinhVienId]);
  if (!kiemTra.da_duyet) return { error: 'APPLICATION_REQUIRED' };
  if (kiemTra.da_nhan) return { error: 'ALREADY_CLAIMED' };
  if (ca.so_nguoi_da_nhan >= ca.so_nguoi_can) return { error: 'FULL' };
  if (kiemTra.trung) return { error: 'SCHEDULE_CONFLICT' };

  // Sinh viên từng hủy ca này thì bật lại dòng cũ, vì mỗi người chỉ có một dòng cho một ca.
  const { rows: [nhan] } = await client.query(
    `INSERT INTO nhan_ca (ca_id, sinh_vien_id) VALUES ($1, $2)
     ON CONFLICT (ca_id, sinh_vien_id) DO UPDATE SET trang_thai = 'DA_NHAN' RETURNING id`,
    [caId, sinhVienId]);
  await client.query(
    'UPDATE ca_lam_viec SET so_nguoi_da_nhan = so_nguoi_da_nhan + 1 WHERE id = $1', [caId]);
  return { id: nhan.id, jobId: ca.tin_id };
}

module.exports = {
  HUY_TRUOC_GIO, GIO_VN, CA_CON_MO, CA_XOA_DUOC, khopLichRanh, trungCaDaNhan, loiCa, loiLich,
  moTaCa, layLich, themCa, nhanCa,
};
