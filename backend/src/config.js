const { validScript } = require('./google-mail');

function recoveryEnabled(env = process.env) {
  if (env.PASSWORD_RECOVERY === 'disabled') return false;
  if (env.APP_ENV === 'production' || (env.NODE_ENV === 'production' && env.APP_ENV !== 'demo')) {
    if (env.APPS_SCRIPT_URL || env.APPS_SCRIPT_SECRET) return validScript(env);
    return Boolean(env.RESEND_API_KEY && env.MAIL_FROM);
  }
  return true;
}

function validateEnvironment(env) {
  if (!env.JWT_SECRET || env.JWT_SECRET.length < 32
      || /nhomBaKhi_DeTai25_SecretKey|CHANGE_ME|your_|replace/i.test(env.JWT_SECRET)) {
    throw new Error('JWT_SECRET must be a private random value of at least 32 characters.');
  }
  let databaseUrl;
  try { databaseUrl = new URL(env.DATABASE_URL); } catch {
    throw new Error('DATABASE_URL must be a PostgreSQL connection URL.');
  }
  if (!['postgres:', 'postgresql:'].includes(databaseUrl.protocol)
      || /YOUR_|CHANGE_ME|placeholder/i.test(env.DATABASE_URL)) {
    throw new Error('DATABASE_URL must contain the real PostgreSQL connection settings.');
  }
  if (env.CHECK_IN_RADIUS_METERS && !(Number(env.CHECK_IN_RADIUS_METERS) > 0 && Number.isFinite(Number(env.CHECK_IN_RADIUS_METERS)))) {
    throw Error('CHECK_IN_RADIUS_METERS must be a positive number');
  }
  if (env.PASSWORD_RECOVERY !== undefined && !['disabled', 'email', 'auto'].includes(env.PASSWORD_RECOVERY)) {
    throw Error('PASSWORD_RECOVERY must be disabled, auto or email');
  }
  if (env.NODE_ENV === 'production' && env.APP_ENV !== 'demo') {
    if (env.CORS_ORIGIN?.split(',').some(origin => origin.trim() === '*')) throw Error('CORS_ORIGIN must be a list of trusted origins or empty');
    const google = Boolean(env.APPS_SCRIPT_URL || env.APPS_SCRIPT_SECRET);
    const resend = Boolean(env.RESEND_API_KEY || env.MAIL_FROM);
    const withoutMail = env.PASSWORD_RECOVERY === 'auto' && !google && !resend;
    if (env.PASSWORD_RECOVERY !== 'disabled' && google) {
      if (resend) throw Error('Choose one mail provider: Apps Script or Resend.');
      if (!validScript(env)) throw Error('Check APPS_SCRIPT_URL and APPS_SCRIPT_SECRET.');
      if (env.APPS_SCRIPT_SECRET === env.JWT_SECRET) throw Error('Use a separate Apps Script secret.');
    }
    if (!withoutMail && env.PASSWORD_RECOVERY !== 'disabled' && (!recoveryEnabled(env) || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(env.SUPPORT_EMAIL || ''))) {
      throw Error('Set SUPPORT_EMAIL and configure Apps Script or both RESEND_API_KEY and MAIL_FROM.');
    }
  }
  const port = Number(env.PORT || 3000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be an integer between 1 and 65535.');
  }
  return { port };
}

module.exports = { validateEnvironment, recoveryEnabled };
