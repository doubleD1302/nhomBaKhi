// Ghi thông báo vào hộp thư. Truyền client của giao dịch đang chạy để
// thao tác chính và thông báo cùng thành công hoặc cùng bị hủy.
async function guiThongBao(client, nguoiNhan, { nguoiGui, loai, tieuDe, noiDung, tinId = null }) {
  const ids = [...new Set(nguoiNhan)].filter((id) => id && id !== nguoiGui);
  if (ids.length === 0) return;
  await client.query(
    `INSERT INTO thong_bao (nguoi_nhan_id, nguoi_gui_id, loai, tieu_de, noi_dung, tin_id)
     SELECT unnest($1::int[]), $2, $3, $4, $5, $6`,
    [ids, nguoiGui, loai, tieuDe, noiDung, tinId]);
}

async function dsQuanTri(client) {
  const { rows } = await client.query(
    "SELECT id FROM nguoi_dung WHERE vai_tro = 'QUAN_TRI' AND trang_thai = 'HOAT_DONG'");
  return rows.map((row) => row.id);
}

/** Tên tin và tài khoản của người đăng tin. */
async function thongTinTin(client, tinId) {
  const { rows: [tin] } = await client.query(
    `SELECT j.id, j.tieu_de AS title, e.nguoi_dung_id AS "ownerId"
     FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id WHERE j.id = $1`, [tinId]);
  return tin;
}

const rutGon = (text, dai = 90) => (text.length <= dai ? text : text.slice(0, dai - 1).trimEnd() + '…');

module.exports = { guiThongBao, dsQuanTri, thongTinTin, rutGon };
