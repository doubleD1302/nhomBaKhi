// Build a self-contained seed from fresh synthetic data. Never reads DATABASE_URL.
const { PGlite } = require('@electric-sql/pglite');
const fs = require('node:fs/promises');
const path = require('node:path');
const { seedDatabase } = require('./seed-api-v1');

async function main() {
  const schema = await fs.readFile(path.join(__dirname,'../database/api-v1/schema.sql'),'utf8');
  const db = new PGlite();
  const check = new PGlite();
  try {
    await db.exec(schema);
    await seedDatabase((sql, params) => db.query(sql,params));
    const tables = [...schema.matchAll(/CREATE TABLE (?:IF NOT EXISTS )?public\.(\w+) \(/g)].map(match => match[1]);
    const chunks = [
      '-- HakiJob 1.3.0 · demo only, after database/api-v1/schema.sql on an empty database',
      'BEGIN;',
      "INSERT INTO moi_truong (ten) VALUES ('demo');",
      "DO $$ BEGIN IF EXISTS (SELECT 1 FROM nguoi_dung) THEN RAISE EXCEPTION 'Use an empty demo database'; END IF; END $$;",
    ];
    for (const table of tables) {
      // Bảng nối (ung_tuyen_ca, tin_da_luu) dùng khóa kép nên không có cột id.
      const { rows: [column] } = await db.query(
        "SELECT 1 AS ok FROM information_schema.columns WHERE table_name = $1 AND column_name = 'id'", [table]);
      const { rows } = await db.query('SELECT row_to_json(t)::text AS data FROM ' + table + ' t ORDER BY ' + (column ? 'id' : '1'));
      if (!rows.length) continue;
      const values = rows.map(row => "'" + row.data.replaceAll("'", "''") + "'");
      chunks.push('INSERT INTO ' + table + ' SELECT * FROM json_populate_recordset(NULL::' + table +
        ", '[" + values.map(v => v.slice(1,-1)).join(',\n') + "]');");
      if (column) chunks.push("SELECT setval(pg_get_serial_sequence('" + table + "','id'), (SELECT MAX(id) FROM " + table + "));");
    }
    chunks.push('COMMIT;','');
    const sql = chunks.join('\n');
    await check.exec(schema);
    await check.exec(sql);
    const counts = (await check.query(`SELECT
      (SELECT COUNT(*) FROM nha_tuyen_dung) AS employers,
      (SELECT COUNT(*) FROM tin_tuyen_dung) AS jobs,
      (SELECT COUNT(DISTINCT sinh_vien_id) FROM khung_gio_ranh) AS students,
      (SELECT COUNT(*) FROM ca_lam_viec) AS shifts,
      (SELECT COUNT(*) FROM cham_cong) AS attendance`)).rows[0];
    await fs.writeFile(path.resolve(process.argv[2] || 'database/api-v1/seed.sql'), sql, {flag:'wx'});
    console.log(counts);
  } finally { await check.close(); await db.close(); }
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
