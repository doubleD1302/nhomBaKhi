const express = require('express');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler } = require('../utils');
const { xacThuc } = require('../middleware/auth');
const { guiThongBao, dsQuanTri, rutGon } = require('../notify');

// Hỏi đáp dưới tin: sinh viên hỏi, người đăng tin trả lời. Gắn tại /api.
const router = express.Router();
const MOI_PHUT = 5;

/** Ai được xem tin thì được xem bình luận: quản trị, chủ tin, sinh viên (tin đã duyệt, không chặn). */
async function tinDuocXem(nguoiDung, tinId) {
  const { rows: [tin] } = await truyVan(
    `SELECT j.id, j.tieu_de AS title, e.nguoi_dung_id AS "ownerId"
     FROM tin_tuyen_dung j JOIN nha_tuyen_dung e ON e.id = j.ntd_id
     WHERE j.id = $1 AND ($3 = 'QUAN_TRI' OR e.nguoi_dung_id = $2
       OR ($3 = 'SINH_VIEN' AND j.trang_thai_duyet = 'DA_DUYET'
         AND e.trang_thai_duyet = 'DA_DUYET' AND e.da_xac_minh
         AND NOT EXISTS (SELECT 1 FROM chan_ntd b JOIN ho_so_sinh_vien p ON p.id = b.sinh_vien_id
           WHERE b.ntd_id = e.id AND p.nguoi_dung_id = $2)))`,
    [tinId, nguoiDung.id, nguoiDung.vaiTro]);
  return tin;
}

router.get('/jobs/:jobId/comments', xacThuc, asyncHandler(async (req, res) => {
  const tin = await tinDuocXem(req.nguoiDung, req.params.jobId);
  if (!tin) return res.status(404).json({ loi: 'Không tìm thấy tin tuyển dụng' });
  const result = await truyVan(
    `SELECT c.id, c.cha_id AS "parentId", c.noi_dung AS content, c.tao_luc AS "createdAt",
       u.ho_ten AS author, c.nguoi_dung_id = $2 AS mine, c.nguoi_dung_id = $3 AS "fromEmployer"
     FROM binh_luan c JOIN nguoi_dung u ON u.id = c.nguoi_dung_id
     LEFT JOIN binh_luan cha ON cha.id = c.cha_id
     WHERE c.tin_id = $1 AND NOT c.da_an AND NOT COALESCE(cha.da_an, FALSE)
     ORDER BY COALESCE(c.cha_id, c.id), c.id`,
    [tin.id, req.nguoiDung.id, tin.ownerId]);
  res.json({ title: tin.title, comments: result.rows });
}));

router.post('/jobs/:jobId/comments', xacThuc, asyncHandler(async (req, res) => {
  const content = typeof req.body.content === 'string' ? req.body.content.trim() : '';
  const parentId = req.body.parentId ?? null;
  if (!content || content.length > 500) {
    return res.status(400).json({ loi: 'Bình luận cần từ 1 đến 500 ký tự' });
  }
  if (parentId !== null && !Number.isInteger(parentId)) {
    return res.status(400).json({ loi: 'Bình luận gốc không hợp lệ' });
  }
  const nguoiViet = req.nguoiDung.id;
  const tin = await tinDuocXem(req.nguoiDung, req.params.jobId);
  if (!tin) return res.status(404).json({ loi: 'Không tìm thấy tin tuyển dụng' });

  const ketQua = await trongGiaoDich(async (client) => {
    const { rows: [nguoi] } = await client.query(
      `SELECT ho_ten AS ten, (SELECT COUNT(*)::int FROM binh_luan
         WHERE nguoi_dung_id = $1 AND tao_luc > NOW() - INTERVAL '1 minute') AS vua_gui
       FROM nguoi_dung WHERE id = $1 FOR UPDATE`, [nguoiViet]);
    if (nguoi.vua_gui >= MOI_PHUT) return { code: 429, loi: 'Bạn bình luận quá nhanh. Thử lại sau một phút.' };

    let goc = null;
    if (parentId !== null) {
      // Trả lời một câu trả lời thì vẫn xếp vào câu hỏi gốc, nên luôn chỉ có một cấp.
      const found = await client.query(
        `SELECT g.id, g.nguoi_dung_id AS tac_gia FROM binh_luan c
         JOIN binh_luan g ON g.id = COALESCE(c.cha_id, c.id)
         WHERE c.id = $1 AND c.tin_id = $2 AND NOT c.da_an AND NOT g.da_an`, [parentId, tin.id]);
      goc = found.rows[0];
      if (!goc) return { code: 404, loi: 'Bình luận gốc không còn' };
    }
    const { rows: [moi] } = await client.query(
      `INSERT INTO binh_luan (tin_id, nguoi_dung_id, cha_id, noi_dung)
       VALUES ($1, $2, $3, $4) RETURNING id, tao_luc AS "createdAt"`,
      [tin.id, nguoiViet, goc?.id ?? null, content]);

    await guiThongBao(client, [tin.ownerId, goc?.tac_gia], {
      nguoiGui: nguoiViet, loai: 'BINH_LUAN', tinId: tin.id,
      tieuDe: goc ? `${nguoi.ten} đã trả lời` : `${nguoi.ten} hỏi về tin của bạn`,
      noiDung: `${tin.title}: “${rutGon(content)}”`,
    });
    return { id: moi.id, parentId: goc?.id ?? null, content, createdAt: moi.createdAt,
      author: nguoi.ten, mine: true, fromEmployer: nguoiViet === tin.ownerId };
  });
  if (ketQua.loi) return res.status(ketQua.code).json({ loi: ketQua.loi });
  res.status(201).json(ketQua);
}));

router.delete('/comments/:id', xacThuc, asyncHandler(async (req, res) => {
  const result = await truyVan(
    'DELETE FROM binh_luan WHERE id = $1 AND nguoi_dung_id = $2 RETURNING id',
    [req.params.id, req.nguoiDung.id]);
  if (!result.rows[0]) return res.status(404).json({ loi: 'Không tìm thấy bình luận của bạn' });
  res.status(204).end();
}));

// Gắn cờ bình luận: nội dung vẫn hiện cho tới khi quản trị viên quyết định ẩn.
router.post('/comments/:id/flag', xacThuc, asyncHandler(async (req, res) => {
  const reason = typeof req.body.reason === 'string' ? req.body.reason.trim() : '';
  if (!reason || reason.length > 500) return res.status(400).json({ loi: 'Chọn lý do gắn cờ' });
  const { rows: [binhLuan] } = await truyVan(
    'SELECT id, tin_id, nguoi_dung_id, noi_dung, ly_do_gan_co FROM binh_luan WHERE id = $1 AND NOT da_an',
    [req.params.id]);
  const tin = binhLuan && await tinDuocXem(req.nguoiDung, binhLuan.tin_id);
  if (!tin) return res.status(404).json({ loi: 'Không tìm thấy bình luận' });
  if (binhLuan.nguoi_dung_id === req.nguoiDung.id) {
    return res.status(400).json({ loi: 'Đây là bình luận của bạn, hãy xóa nếu không cần nữa' });
  }
  await trongGiaoDich(async (client) => {
    const flagged = await client.query(
      `UPDATE binh_luan SET ly_do_gan_co = $2, nguoi_gan_co_id = $3
       WHERE id = $1 AND ly_do_gan_co IS NULL RETURNING id`,
      [binhLuan.id, reason, req.nguoiDung.id]);
    // Người thứ hai gắn cờ cùng bình luận thì quản trị viên đã được báo rồi.
    if (!flagged.rows[0]) return;
    await guiThongBao(client, await dsQuanTri(client), {
      nguoiGui: req.nguoiDung.id, loai: 'GAN_CO', tinId: tin.id,
      tieuDe: 'Bình luận bị gắn cờ', noiDung: `${reason}: “${rutGon(binhLuan.noi_dung)}”`,
    });
  });
  res.json({ id: binhLuan.id, flagged: true });
}));

module.exports = router;
