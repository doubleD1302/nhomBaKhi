const test = require('node:test');
const assert = require('node:assert/strict');
const { randomBytes, X509Certificate } = require('node:crypto');
const { PGlite } = require('@electric-sql/pglite');
const { install, upgrade, TABLES } = require('../scripts/cloud-schema');
const { connectionOptions } = require('../src/db');

test('Supabase uses the provider CA, isolated schema and session mode only', async () => {
  const live = { APP_ENV: 'production', DATABASE_SCHEMA: 'hakijob_live',
    DATABASE_URL: 'postgresql://hakijob_api.abcdefghijklmnopqrst:dummy@aws-1-ap-northeast-1.pooler.supabase.com:5432/postgres' };
  const options = connectionOptions({ ...live, DATABASE_URL: live.DATABASE_URL + '?sslmode=disable&host=localhost' });
  assert.equal(options.ssl.rejectUnauthorized, true);
  assert.equal(new URL(options.connectionString).search, '');
  assert.equal(new X509Certificate(options.ssl.ca).fingerprint256.replaceAll(':',''),
    '807025AD50D4ED219D2C9C7D299C004F824EB00CF7F65AFEF607D07B72E6CAFA');
  for (const change of [{ DATABASE_SCHEMA: 'public' }, { APP_ENV: 'demo' },
    { DATABASE_URL: live.DATABASE_URL.replace('5432','6543') },
    { DATABASE_URL: live.DATABASE_URL.replace('hakijob_api','postgres') }]) {
    assert.throws(() => connectionOptions({ ...live, ...change }));
  }
  await assert.rejects(options.onConnect({ query: async () => ({ rows: [{ login: 'hakijob_api', app_schema: 'public' }] }) }));
});

test('Private cloud installation keeps demo intact and restricts the API role', async () => {
  const db = new PGlite();
  try {
    await db.exec(`CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
      CREATE TABLE public.nguoi_dung(id integer); INSERT INTO public.nguoi_dung VALUES (99);`);
    const client = { query: (sql, args) => sql.includes('CREATE SCHEMA') ? db.exec(sql) : db.query(sql, args) };
    await install(client, randomBytes(32).toString('hex'));
    await assert.rejects(install(client, randomBytes(32).toString('hex')), /already exists/);
    assert.deepEqual((await db.query('SELECT * FROM public.nguoi_dung')).rows, [{ id: 99 }]);
    for (const name of ['anon','authenticated','service_role']) {
      assert.equal((await db.query("SELECT has_schema_privilege($1, 'hakijob_live', 'usage') AS ok", [name])).rows[0].ok, false);
    }
    // Nâng cấp từ bản 1.2: năm bảng mới xuất hiện lại với đủ RLS, dữ liệu cũ giữ nguyên.
    const upgrader = { query: (sql, args) => (args ? db.query(sql, args) : db.exec(sql).then(results => results.at(-1))) };
    await db.exec('DROP TABLE hakijob_live.ung_tuyen_ca, hakijob_live.thong_bao, hakijob_live.binh_luan, hakijob_live.tin_da_luu, hakijob_live.danh_gia');
    await db.exec(`ALTER TABLE hakijob_live.ho_so_sinh_vien DROP COLUMN cach_nhan_tien, DROP COLUMN so_tai_khoan, DROP COLUMN nhom_viec_ids;
      ALTER TABLE hakijob_live.bang_luong DROP COLUMN da_tra_luc, DROP COLUMN nhan_luc`);
    await upgrade(upgrader);
    await upgrade(upgrader);
    assert.equal((await db.query("SELECT count(*)::int AS n FROM pg_tables WHERE schemaname='hakijob_live' AND rowsecurity")).rows[0].n, TABLES);
    await db.exec('SET ROLE hakijob_api; SET search_path TO hakijob_live');
    for (const table of ['ung_tuyen_ca','thong_bao','binh_luan','tin_da_luu','danh_gia']) await db.query('DELETE FROM ' + table);
    await db.query("UPDATE ho_so_sinh_vien SET cach_nhan_tien='TIEN_MAT', so_tai_khoan='', nhom_viec_ids='{}'");
    await db.query('UPDATE bang_luong SET da_tra_luc=NOW(), cach_tra=NULL, nhan_luc=NULL');
    assert.equal((await db.query('SELECT ten FROM moi_truong')).rows[0].ten, 'production');
    assert.equal((await db.query('SELECT * FROM nhom_viec')).rows.length, 6);
    assert.equal((await db.query('SELECT * FROM tin_tuyen_dung')).rows.length, 0);
    await db.query(`INSERT INTO nguoi_dung(email,mat_khau_hash,ho_ten,vai_tro)
      VALUES ('a@example.test','unused','A','SINH_VIEN')`);
    await db.query('UPDATE nguoi_dung SET phien = phien + 1');
    await assert.rejects(db.query("UPDATE nguoi_dung SET vai_tro = 'QUAN_TRI'"), /permission denied/);
    await assert.rejects(db.query(`INSERT INTO nguoi_dung(email,mat_khau_hash,ho_ten,vai_tro)
      VALUES ('b@example.test','unused','B','QUAN_TRI')`), /row-level security/);
    await assert.rejects(db.query("UPDATE moi_truong SET ten = 'demo'"), /permission denied/);
    await assert.rejects(db.query('SELECT * FROM public.nguoi_dung'), /permission denied/);
    await assert.rejects(db.query('CREATE TABLE bad(id int)'), /permission denied/);
  } finally { await db.close(); }
});
