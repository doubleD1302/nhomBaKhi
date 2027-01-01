const { pool } = require('./db');

function environment() {
  const name = process.env.APP_ENV || (process.env.NODE_ENV === 'production' ? 'production' : 'demo');
  if (!['production', 'demo'].includes(name)) throw Error('APP_ENV must be demo or production');
  return name;
}

// Both installation and migration require the operator to choose the database once.
async function bindDatabase(client) {
  const mode = environment();
  if (mode === 'production') {
    const seeded = await client.query(`SELECT 1 FROM nguoi_dung
      WHERE email = 'admin@nhombakhi.edu.vn' OR email LIKE '%@example.test' LIMIT 1`);
    if (seeded.rows.length) throw Error('Sample accounts detected. Use a separate empty production database.');
  }
  await client.query('INSERT INTO moi_truong(ten) VALUES ($1) ON CONFLICT DO NOTHING', [mode]);
  await checkDatabase(client);
}

async function checkDatabase(client = pool) {
  await client.query('SELECT phien FROM nguoi_dung LIMIT 1');
  // Bảng của bản 1.3. Thiếu bảng thì dừng ngay lúc khởi động, không lỗi giữa chừng.
  await client.query('SELECT 1 FROM thong_bao, binh_luan, ung_tuyen_ca, tin_da_luu, danh_gia LIMIT 1');
  await client.query('SELECT khieu_nai_luc FROM cham_cong LIMIT 1');
  await client.query('SELECT cach_nhan_tien FROM ho_so_sinh_vien LIMIT 1');
  await client.query('SELECT nhan_luc FROM bang_luong LIMIT 1');
  const result = await client.query('SELECT ten FROM moi_truong WHERE id = true');
  if (result.rows[0]?.ten !== environment()) throw Error('Database environment mismatch. Check APP_ENV and database migration.');
}

module.exports = { environment, bindDatabase, checkDatabase };
