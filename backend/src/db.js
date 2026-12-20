const { Pool } = require('pg');
const { readFileSync } = require('node:fs');
const path = require('node:path');

// The Session pooler preserves session state. Pin every new connection to
// the private schema, without a public fallback, even after a reconnect.
async function openLiveConnection(client) {
  await client.query('SET search_path TO hakijob_live');
  const { rows: [session] } = await client.query(
    "SELECT current_user AS login, current_schema() AS app_schema");
  if (session.login !== 'hakijob_api' || session.app_schema !== 'hakijob_live') {
    throw Error('The live API needs its own database role and schema');
  }
}

function connectionOptions(env) {
  if (!env.DATABASE_URL) return {};
  const url = new URL(env.DATABASE_URL);
  const supabase = url.hostname.endsWith('.pooler.supabase.com');
  const production = env.APP_ENV === 'production' || (!env.APP_ENV && env.NODE_ENV === 'production');
  const live = env.DATABASE_SCHEMA === 'hakijob_live';
  if (env.DATABASE_SCHEMA && !live && env.DATABASE_SCHEMA !== 'public') {
    throw Error('Unsupported DATABASE_SCHEMA');
  }
  if (live && (env.APP_ENV !== 'production' || !supabase || url.port !== '5432'
      || !/^hakijob_api\.[a-z0-9]{20}$/.test(url.username) || url.pathname !== '/postgres')) {
    throw Error('Use the production hakijob_api Session pooler on port 5432');
  }
  if (supabase && production && !live) {
    throw Error('Production Supabase requires DATABASE_SCHEMA=hakijob_live');
  }
  // Ignore URL overrides for the Supabase endpoint (including SSL and host).
  if (supabase) url.search = '';
  const ca = env.DATABASE_CA?.replace(/\\n/g, '\n') || (supabase
    ? readFileSync(path.join(__dirname, '../database/supabase/prod-ca-2021.crt'), 'utf8') : undefined);
  const local = ['localhost', '127.0.0.1', '[::1]'].includes(url.hostname);
  const verify = env.NODE_ENV === 'production' || !local;
  if (verify) {
    // pg replaces the ssl options below if these are set on the connection URL.
    for (const name of ['ssl', 'sslmode', 'sslrootcert', 'sslcert', 'sslkey']) url.searchParams.delete(name);
  }
  return {
    connectionString: url.toString(),
    ...(live ? { onConnect: openLiveConnection } : {}),
    ssl: verify ? {
      rejectUnauthorized: true,
      ...(ca ? { ca } : {}),
    } : undefined,
  };
}

const pool = new Pool({
  ...connectionOptions(process.env),
  max: 5,
  connectionTimeoutMillis: 10000,
  idleTimeoutMillis: 30000,
});

const truyVan = (sql, params = []) => pool.query(sql, params);

async function trongGiaoDich(callback) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await callback(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

module.exports = { connectionOptions, pool, truyVan, trongGiaoDich };
