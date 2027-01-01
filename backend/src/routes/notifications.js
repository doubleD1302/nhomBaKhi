const express = require('express');
const { truyVan } = require('../db');
const { asyncHandler } = require('../utils');
const { xacThuc } = require('../middleware/auth');

// Dùng chung cho cả ba vai trò. Ai cũng chỉ đọc được hộp thư của chính mình.
const router = express.Router();
router.use(xacThuc);

const COT = `id, loai AS type, tieu_de AS title, noi_dung AS body, tin_id AS "jobId",
  da_doc AS read, tao_luc AS "createdAt"`;

router.get('/', asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT ${COT} FROM thong_bao WHERE nguoi_nhan_id = $1 ORDER BY id DESC LIMIT 100`,
    [req.nguoiDung.id]);
  res.json(result.rows);
}));

// Ứng dụng hỏi đường dẫn này theo chu kỳ để cập nhật chuông, nên chỉ trả về rất ít dữ liệu.
router.get('/unread', asyncHandler(async (req, res) => {
  const { rows: [dem] } = await truyVan(
    'SELECT COUNT(*)::int AS unread FROM thong_bao WHERE nguoi_nhan_id = $1 AND NOT da_doc',
    [req.nguoiDung.id]);
  const { rows: [latest] } = await truyVan(
    `SELECT ${COT} FROM thong_bao WHERE nguoi_nhan_id = $1 AND NOT da_doc ORDER BY id DESC LIMIT 1`,
    [req.nguoiDung.id]);
  res.json({ unread: dem.unread, latest: latest || null });
}));

router.patch('/read-all', asyncHandler(async (req, res) => {
  await truyVan('UPDATE thong_bao SET da_doc = TRUE WHERE nguoi_nhan_id = $1 AND NOT da_doc', [req.nguoiDung.id]);
  res.json({ unread: 0 });
}));

router.patch('/:id/read', asyncHandler(async (req, res) => {
  const result = await truyVan(
    'UPDATE thong_bao SET da_doc = TRUE WHERE id = $1 AND nguoi_nhan_id = $2 RETURNING id',
    [req.params.id, req.nguoiDung.id]);
  if (!result.rows[0]) return res.status(404).json({ loi: 'Không tìm thấy thông báo' });
  res.json({ id: result.rows[0].id, read: true });
}));

module.exports = router;
