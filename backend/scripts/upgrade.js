require('dotenv').config();
const { transactionBody } = require('./sql-body');
const fs = require('node:fs/promises');
const path = require('node:path');
const { pool, trongGiaoDich } = require('../src/db');
const { bindDatabase } = require('../src/environment');

async function upgrade() {
  if (!process.env.DATABASE_URL || !process.env.APP_ENV) throw Error('Set DATABASE_URL and APP_ENV explicitly');
  await trongGiaoDich(async client => {
    for (const file of ['upgrade-1.2.sql', 'upgrade-1.3.sql']) {
      const sql = await fs.readFile(path.join(__dirname, '../database/api-v1', file), 'utf8');
      await client.query(transactionBody(sql));
    }
    await bindDatabase(client);
  });
  console.log('Database upgraded to 1.3.');
}
upgrade().catch(e => { console.error(e.message); process.exitCode = 1; }).finally(() => pool.end());
