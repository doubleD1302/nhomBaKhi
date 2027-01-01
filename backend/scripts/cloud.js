// Called by tools/HakiJob-Cloud.ps1. Secrets arrive via stdin, never argv.
const fs = require('node:fs');
const { once } = require('node:events');
const { Client } = require('pg');
const { install, upgrade, TABLES } = require('./cloud-schema');

function ownerUrl(path, project) {
  const url = new URL(require('dotenv').parse(fs.readFileSync(path)).DATABASE_URL);
  if (!/^postgres(ql)?:$/.test(url.protocol) || url.username !== 'postgres.' + project
      || !url.password || !/^aws-[0-9]+-[a-z0-9-]+\.pooler\.supabase\.com$/.test(url.hostname)
      || url.port !== '5432' || url.pathname !== '/postgres') {
    throw Error('Invalid owner Session pooler URL');
  }
  return url;
}

async function provision(action, settings, url) {
  const { connectionOptions } = require('../src/db');
  const client = new Client({
    ...connectionOptions({ DATABASE_URL: url.href }), connectionTimeoutMillis: 15000,
  });
  try {
    await client.connect();
    if (action === 'Init') {
      const runtime = new URL(settings.DATABASE_URL);
      if (url.host !== runtime.host) throw Error('Unexpected pooler');
      await install(client, runtime.password);
      console.log(`Created hakijob_live with ${TABLES} protected tables. No demo data imported.`);
    } else if (action === 'Upgrade') {
      await upgrade(client);
      console.log(`Upgraded hakijob_live to 1.3 (${TABLES} protected tables).`);
    } else {
      const { createAdmin } = require('./new-admin');
      await client.query('BEGIN');
      try {
        await client.query('SET LOCAL search_path TO hakijob_live');
        await require('../src/environment').checkDatabase(client);
        await createAdmin(client, settings);
        await client.query('COMMIT');
        console.log('Administrator created in hakijob_live.');
      } catch (e) {
        await client.query('ROLLBACK');
        throw e;
      }
    }
  } finally { await client.end(); }
}

async function checkOrServe(action) {
  const { pool } = require('../src/db');
  const app = require('../src/app');
  let server;
  let running = false;
  try {
    await require('../src/environment').checkDatabase();
    const { rows: [stats] } = await pool.query(`SELECT current_schema() AS schema, current_user AS login,
      (SELECT count(*)::int FROM pg_tables WHERE schemaname=current_schema() AND rowsecurity) AS rls,
      (SELECT count(*)::int FROM nguoi_dung) AS users,
      (SELECT count(*)::int FROM nguoi_dung WHERE vai_tro='QUAN_TRI') AS admins,
      (SELECT count(*)::int FROM nha_tuyen_dung) AS employers,
      (SELECT count(*)::int FROM tin_tuyen_dung) AS jobs,
      (SELECT count(*)::int FROM nhom_viec) AS categories,
      (SELECT count(*)::int FROM pg_tables WHERE schemaname='public'
        AND tablename IN ('nguoi_dung','tin_tuyen_dung')
        AND has_table_privilege(current_user, format('%I.%I',schemaname,tablename),'SELECT')) AS readable_old_tables,
      has_schema_privilege('anon', current_schema(), 'USAGE') OR
      has_schema_privilege('authenticated', current_schema(), 'USAGE') AS direct_access`);
    console.log(JSON.stringify(stats));
    if (stats.rls !== TABLES || stats.direct_access || stats.readable_old_tables) throw Error('Unexpected grants');
    server = app.listen(action === 'Serve' ? 3310 : 0, '127.0.0.1');
    await once(server, 'listening');
    const base = 'http://127.0.0.1:' + server.address().port;
    for (const [endpoint, status] of [['/health', 200], ['/ready', 200],
      ['/api/jobs/categories', 200], ['/api/jobs', 200], ['/api/admin/dashboard', 401]]) {
      const res = await fetch(base + endpoint, { signal: AbortSignal.timeout(15000) });
      const data = await res.json();
      console.log(endpoint, res.status, Array.isArray(data) ? 'rows=' + data.length : '');
      if (res.status !== status || (endpoint === '/ready' &&
        (data.database !== 'ok' || data.environment !== 'production' || data.version !== require('../package.json').version))
        || (endpoint.startsWith('/api/jobs') && !Array.isArray(data))) throw Error('HTTP check failed');
    }
    if (action === 'Serve') {
      console.log('Local development only, real cloud data. Email reset unavailable. ' + base);
      running = true;
    }
  } finally {
    if (!running) { server?.close(); await pool.end(); }
  }
}

async function main() {
  const [action, project, path] = process.argv.slice(2);
  if (!/^[a-z0-9]{20}$/.test(project)) throw Error('Invalid project ref');
  if (action === 'Target') return console.log(ownerUrl(path, project).hostname);
  if (!['Init', 'Upgrade', 'Admin', 'Check', 'Serve'].includes(action)) throw Error('Invalid operation');
  const settings = JSON.parse(fs.readFileSync(0, 'utf8').replace(/^\uFEFF/, ''));
  const runtime = new URL(settings.DATABASE_URL);
  if (runtime.username !== 'hakijob_api.' + project || !/^[0-9a-f]{64}$/.test(runtime.password)
      || !/^[0-9a-f]{96}$/.test(settings.JWT_SECRET)) throw Error('Invalid local vault');
  Object.assign(process.env, { DATABASE_URL: runtime.href, DATABASE_SCHEMA: 'hakijob_live',
    NODE_ENV: 'development', APP_ENV: 'production', JWT_SECRET: settings.JWT_SECRET,
    HAKIJOB_LOCAL_DEMO: '0', CORS_ORIGIN: '', RESEND_API_KEY: '', MAIL_FROM: '' });
  if (['Init', 'Upgrade', 'Admin'].includes(action)) {
    await provision(action, settings, ownerUrl(path, project));
  } else {
    await checkOrServe(action);
  }
}

main().catch(e => {
  // Redact URL, SQL, input and DB error detail even if the driver includes them.
  const code = /^[A-Z0-9_]+$/.test(e.code || '') ? e.code : 'CONFIG_OR_VALIDATION';
  console.error('Cloud operation failed:', code);
  process.exitCode = 1;
});
