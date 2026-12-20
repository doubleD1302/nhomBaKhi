require('dotenv').config();
const { pool } = require('../src/db');
const { checkDatabase } = require('../src/environment');
const { createAdmin } = require('./new-admin');

async function main() {
  if (process.argv.length !== 2 || process.stdin.isTTY) {
    throw Error('Supply the admin profile via stdin. Use HakiJob-Cloud.ps1 -Action Admin for Supabase.');
  }
  await checkDatabase();
  await createAdmin(pool, JSON.parse(require('node:fs').readFileSync(0, 'utf8')));
  console.log('Administrator account created.');
}

main().catch(() => {
  console.error('Could not create administrator. Check the database and JSON on stdin (email, fullName, password).');
  process.exitCode = 1;
}).finally(() => pool.end());
