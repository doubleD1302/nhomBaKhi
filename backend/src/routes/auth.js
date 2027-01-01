const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { truyVan, trongGiaoDich } = require('../db');
const { asyncHandler, validPhone } = require('../utils');
const { xacThuc } = require('../middleware/auth');

const router = express.Router();

router.post('/register', asyncHandler(async (req, res) => {
  const { email, password, fullName, phone = '', role } = req.body;
  const normalizedEmail = typeof email === 'string' ? email.trim().toLowerCase() : '';
  if (process.env.APP_ENV === 'production' && /@(nhombakhi\.edu\.vn|example\.(test|com|org|net))$/.test(normalizedEmail)) {
    return res.status(400).json({ loi: 'Vui lòng dùng email cá nhân, không dùng tài khoản mẫu.' });
  }
  if (normalizedEmail.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)
      || typeof password !== 'string' || password.length < 8
      || Buffer.byteLength(password, 'utf8') > 72
      || typeof fullName !== 'string' || !fullName.trim()
      || fullName.trim().length > 150 || !validPhone(phone)
      || !['SINH_VIEN', 'NHA_TUYEN_DUNG'].includes(role)) {
    return res.status(400).json({ loi: 'Thông tin đăng ký không hợp lệ' });
  }
  const passwordHash = await bcrypt.hash(password, 12);
  const user = await trongGiaoDich(async (client) => {
    const inserted = await client.query(
      `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, sdt, vai_tro)
       VALUES ($1, $2, $3, $4, $5) RETURNING id, email, ho_ten, vai_tro`,
      [normalizedEmail, passwordHash, fullName.trim(), String(phone).trim(), role],
    );
    const row = inserted.rows[0];
    if (role === 'SINH_VIEN') {
      await client.query('INSERT INTO ho_so_sinh_vien (nguoi_dung_id) VALUES ($1)', [row.id]);
    } else {
      await client.query('INSERT INTO nha_tuyen_dung (nguoi_dung_id) VALUES ($1)', [row.id]);
    }
    return row;
  });
  res.status(201).json({ user: publicUser(user) });
}));

router.post('/login', asyncHandler(async (req, res) => {
  const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
  const password = req.body.password;
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254
      || typeof password !== 'string' || !password || Buffer.byteLength(password, 'utf8') > 72) {
    return res.status(400).json({ loi: 'Email hoặc mật khẩu không hợp lệ' });
  }
  const result = await truyVan(
    `SELECT id, email, mat_khau_hash, ho_ten, vai_tro, trang_thai, phien
     FROM nguoi_dung WHERE email = $1`,
    [email],
  );
  const user = result.rows[0];
  if (!user || user.trang_thai !== 'HOAT_DONG'
      || typeof password !== 'string'
      || !(await bcrypt.compare(password, user.mat_khau_hash))) {
    return res.status(401).json({ loi: 'Email hoặc mật khẩu không đúng' });
  }
  res.json({ token: kyToken(user.id, user.vai_tro, user.phien), user: publicUser(user) });
}));

router.get('/me', xacThuc, asyncHandler(async (req, res) => {
  const result = await truyVan(
    `SELECT id, email, ho_ten, vai_tro, trang_thai
     FROM nguoi_dung WHERE id = $1`,
    [req.nguoiDung.id],
  );
  if (!result.rows[0]) return res.status(401).json({ loi: 'Tài khoản không còn tồn tại' });
  res.json({ user: publicUser(result.rows[0]) });
}));

const kyToken = (id, vaiTro, phien) => jwt.sign(
  { id, vaiTro, phien }, process.env.JWT_SECRET, { expiresIn: process.env.JWT_EXPIRES_IN || '12h' });

// Máy đang dùng nhận token mới để không phải đăng nhập lại.
router.patch('/password', xacThuc, asyncHandler(async (req, res) => {
  const { currentPassword, newPassword } = req.body;
  const vua = (v) => typeof v === 'string' && v && Buffer.byteLength(v, 'utf8') <= 72;
  if (!vua(currentPassword) || !vua(newPassword) || newPassword.length < 8) {
    return res.status(400).json({ loi: 'Mật khẩu mới cần ít nhất 8 ký tự, tối đa 72 byte.' });
  }
  if (currentPassword === newPassword) return res.status(400).json({ loi: 'Mật khẩu mới phải khác mật khẩu cũ.' });
  const phien = await accounts.changePassword(req.nguoiDung.id, currentPassword, newPassword);
  if (phien === null) return res.status(400).json({ loi: 'Mật khẩu hiện tại không đúng.' });
  res.json({ token: kyToken(req.nguoiDung.id, req.nguoiDung.vaiTro, phien) });
}));

function publicUser(user) {
  return {
    id: user.id,
    email: user.email,
    fullName: user.ho_ten,
    role: user.vai_tro,
  };
}

const accounts = require('../accounts');
const normalized = value => typeof value === 'string' ? value.trim().toLowerCase() : '';
const { recoveryEnabled } = require('../config');
router.use(['/forgot-password', '/reset-password'], (req, res, next) => {
  if (!recoveryEnabled()) {
    return res.status(503).json({ loi: 'Khôi phục mật khẩu qua email đang tắt.' });
  }
  next();
});
router.post('/forgot-password', (req, res) => {
  const email = normalized(req.body.email);
  if (!email || email.length > 254 || !email.includes('@')) return res.status(400).json({ loi: 'Email không hợp lệ' });
  res.status(202).json({ message: 'Nếu tài khoản hợp lệ, bạn sẽ nhận được mã đặt lại mật khẩu.' });
  accounts.issueCode(email).catch(() => console.error('Cannot deliver password reset message.'));
});

router.post('/reset-password', asyncHandler(async (req, res) => {
  const { email, code, password } = req.body;
  if (typeof password !== 'string' || password.length < 8 || Buffer.byteLength(password) > 72) {
    return res.status(400).json({ loi: 'Mật khẩu cần ít nhất 8 ký tự, tối đa 72 byte.' });
  }
  if (typeof code !== 'string' || !/^\d{8}$/.test(code)
      || !await accounts.reset(normalized(email), code, password)) {
    return res.status(400).json({ loi: 'Mã không hợp lệ hoặc đã hết hạn.' });
  }
  res.json({ message: 'Đã đổi mật khẩu. Vui lòng đăng nhập lại.' });
}));

module.exports = router;
