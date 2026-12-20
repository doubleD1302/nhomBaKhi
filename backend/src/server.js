require('dotenv').config();
const { validateEnvironment } = require('./config');
const { port } = validateEnvironment(process.env);
const app = require('./app');
const { pool } = require('./db');

let server;
require('./environment').checkDatabase().then(() => {
  server = app.listen(port, () => console.log(`API listening on port ${port}`));
}).catch(async error => {
  console.error('Database unavailable or incompatible.', error.code || error.message);
  await pool.end();
  process.exitCode = 1;
});

async function shutdown(signal) {
  console.log(`Received ${signal}; shutting down.`);
  if (!server) return;
  server.close(async (error) => {
    try {
      await pool.end();
    } catch (closeError) {
      console.error('Failed to close the database pool.', closeError);
      process.exitCode = 1;
    }
    if (error) {
      console.error('Failed to close the HTTP server.', error);
      process.exitCode = 1;
    }
  });
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
