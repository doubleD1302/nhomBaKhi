const fs = require('node:fs/promises');
const path = require('node:path');
const { transactionBody } = require('./sql-body');

async function schemaSql() {
  const root = path.join(__dirname, '../database');
  const body = transactionBody(await fs.readFile(path.join(root, 'api-v1/schema.sql'), 'utf8'));
  const security = await fs.readFile(path.join(root, 'supabase/access.sql'), 'utf8');
  return [
    'CREATE SCHEMA hakijob_live; SET LOCAL search_path TO hakijob_live;',
    body.replace(/\bpublic\./g, 'hakijob_live.'),
    security,
  ].join('\n');
}

// Fail on any existing schema or role. Never replace a password, truncate
// a table, or copy data from an existing installation.
async function install(client, password) {
  if (!/^[0-9a-f]{64}$/.test(password)) throw Error('Invalid generated credential');
  const sql = await schemaSql();
  await client.query('BEGIN');
  try {
    await client.query("SET LOCAL search_path TO pg_catalog");
    await client.query("SET LOCAL lock_timeout TO '5s'");
    await client.query('CREATE ROLE hakijob_api LOGIN NOINHERIT NOCREATEDB NOCREATEROLE CONNECTION LIMIT 10');
    // Keep cleartext credentials out of the SQL text and shell history.
    await client.query("SELECT set_config('hakijob.new_password', $1, true)", [password]);
    await client.query(`DO $role$ BEGIN
      EXECUTE format('ALTER ROLE hakijob_api PASSWORD %L', current_setting('hakijob.new_password'));
    END $role$`);
    await client.query('ALTER ROLE hakijob_api SET search_path TO hakijob_live');
    await client.query(sql);
    const { rows: [row] } = await client.query(`SELECT count(*)::int AS tables,
      bool_and(rowsecurity) AS protected FROM pg_tables WHERE schemaname = 'hakijob_live'`);
    if (row.tables !== 15 || !row.protected) throw Error('Incomplete schema');
    await client.query('COMMIT');
  } catch (e) {
    await client.query('ROLLBACK');
    throw e;
  }
}
module.exports = { install, schemaSql };
