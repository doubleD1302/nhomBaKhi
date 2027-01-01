const test = require('node:test');
const assert = require('node:assert/strict');
const { PGlite } = require('@electric-sql/pglite');
const { readFile } = require('node:fs/promises');
const path = require('node:path');
const { transactionBody } = require('../scripts/sql-body');
const { bindDatabase, checkDatabase } = require('../src/environment');
const load = file => readFile(path.join(__dirname, '../database/api-v1',file),'utf8');

test('Setup and upgrade apply the actual DDL inside an outer transaction, including comments', async () => {
  const db = new PGlite();
  try {
    for (const file of ['schema.sql','upgrade-1.2.sql','upgrade-1.3.sql']) {
      const sql = transactionBody(await load(file));
      await db.exec('BEGIN;');
      await db.exec(sql);
      await bindDatabase(db);
      await db.exec('COMMIT;');
      await checkDatabase(db);
    }
    await db.query("UPDATE moi_truong SET ten='production'");
    await assert.rejects(checkDatabase(db),/mismatch/);
  } finally { await db.close(); }
});
