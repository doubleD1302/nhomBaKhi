const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const authRoutes = require('./routes/auth');
const jobRoutes = require('./routes/jobs');
const studentRoutes = require('./routes/students');
const employerRoutes = require('./routes/employers');
const shiftRoutes = require('./routes/shifts');
const adminRoutes = require('./routes/admin');
const notificationRoutes = require('./routes/notifications');
const commentRoutes = require('./routes/comments');
const { notFound, errorHandler } = require('./middleware/errors');
const { recoveryEnabled } = require('./config');

const app = express();
app.set('json spaces', 2);
if (process.env.NODE_ENV === 'production') app.set('trust proxy', 1);
const allowedOrigins = process.env.CORS_ORIGIN === '*'
  ? true
  : (process.env.CORS_ORIGIN || '').split(',').map((origin) => origin.trim()).filter(Boolean);

app.use(helmet({ contentSecurityPolicy: {
  directives: { 'upgrade-insecure-requests': process.env.NODE_ENV === 'production' ? [] : null },
} }));
app.use(cors({ origin: allowedOrigins === true ? true : (allowedOrigins.length ? allowedOrigins : false) }));
app.use(express.json({ limit: '1mb' }));
app.get('/', (req, res) => res.status(200).json({
  service: 'Nhóm Bá Khí · Backend REST API (Đề 25 - INT4211)',
  status: 'online',
  endpoints: {
    health: '/health',
    ready: '/ready',
    categories: '/api/jobs/categories',
    jobs: '/api/jobs',
    jobDetail: '/api/jobs/:id',
    login: 'POST /api/auth/login',
    adminDashboard: '/api/admin/dashboard',
    adminAnalytics: '/api/admin/analytics',
  },
}));
app.get('/health', (req, res) => res.status(200).json({ status: 'ok' }));
app.get('/ready', async (req, res) => {
  try {
    const { environment, checkDatabase } = require('./environment');
    await checkDatabase();
    res.json({ status: 'ready', database: 'ok', environment: environment(), version: require('../package.json').version,
      ...(/^[a-f0-9]{40}$/.test(process.env.RENDER_GIT_COMMIT || '') ? { commit: process.env.RENDER_GIT_COMMIT } : {}),
      passwordRecovery: recoveryEnabled() });
  } catch {
    res.status(503).json({ status: 'not_ready', database: 'unavailable' });
  }
});
app.use(require('./routes/policy'));
app.use('/api/auth', rateLimit({ windowMs: 15 * 60 * 1000, limit: 30 }), authRoutes);
app.use('/api/jobs', jobRoutes);
app.use('/api/students', studentRoutes);
app.use('/api/employer', require('./routes/timesheets'));
app.use('/api/employer', employerRoutes);
app.use('/api/shifts', shiftRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/notifications', notificationRoutes);
app.use('/api', commentRoutes);
app.use(notFound);
app.use(errorHandler);

module.exports = app;
