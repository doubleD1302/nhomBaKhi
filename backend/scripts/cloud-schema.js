const fs = require('node:fs/promises');
const path = require('node:path');
const { transactionBody } = require('./sql-body');

const root = path.join(__dirname, '../database');
const TABLES = 20;
const forLive = (sql) => transactionBody(sql).replace(/\bpublic\./g, 'hakijob_live.');

async function schemaSql() {
  const schema = await fs.readFile(path.join(root, 'api-v1/schema.sql'), 'utf8');
  const security = await fs.readFile(path.join(root, 'supabase/access.sql'), 'utf8');
  return [
    'CREATE SCHEMA hakijob_live; SET LOCAL search_path TO hakijob_live;',
    forLive(schema),
    security,
    await fs.readFile(path.join(root, 'supabase/access-1.3.sql'), 'utf8'),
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
    await checkTables(client);
    await client.query('COMMIT');
  } catch (e) {
    await client.query('ROLLBACK');
    throw e;
  }
}
async function checkTables(client) {
  const { rows: [row] } = await client.query(`SELECT count(*)::int AS tables,
    bool_and(rowsecurity) AS protected FROM pg_tables WHERE schemaname = 'hakijob_live'`);
  if (row.tables !== TABLES || !row.protected) throw Error('Incomplete schema');
}

// Add the 1.3 tables to an existing installation. Existing rows are untouched.
async function upgrade(client) {
  const tables = await fs.readFile(path.join(root, 'api-v1/upgrade-1.3.sql'), 'utf8');
  const access = await fs.readFile(path.join(root, 'supabase/access-1.3.sql'), 'utf8');
  await client.query('BEGIN');
  try {
    await client.query("SET LOCAL lock_timeout TO '5s'; SET LOCAL search_path TO hakijob_live;");
    await client.query([forLive(tables), access].join('\n'));
    await checkTables(client);
    await client.query('COMMIT');
  } catch (e) {
    await client.query('ROLLBACK');
    throw e;
  }
}
module.exports = { install, upgrade, schemaSql, TABLES };
