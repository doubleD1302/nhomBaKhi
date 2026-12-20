const bcrypt = require('bcryptjs');

async function createAdmin(client, settings) {
  const email = settings.email?.trim().toLowerCase();
  const name = settings.fullName?.trim();
  const password = settings.password;
  if (!email || email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
      || /@(example\.(test|com|org|net)|nhombakhi\.edu\.vn)$/.test(email)
      || !name || name.length > 150 || typeof password !== 'string'
      || password.length < 12 || Buffer.byteLength(password) > 72) {
    throw Error('Invalid admin profile');
  }
  await client.query(
    `INSERT INTO nguoi_dung (email, mat_khau_hash, ho_ten, vai_tro)
     VALUES ($1, $2, $3, 'QUAN_TRI')`,
    [email, await bcrypt.hash(password, 12), name]);
}
module.exports = { createAdmin };
