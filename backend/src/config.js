function recoveryEnabled(env = process.env) {
  if (env.PASSWORD_RECOVERY === 'disabled') return false;
  if (env.APP_ENV === 'production' || (env.NODE_ENV === 'production' && env.APP_ENV !== 'demo')) {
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
    const withoutMail = env.PASSWORD_RECOVERY === 'auto' && !env.RESEND_API_KEY && !env.MAIL_FROM;
    if (!withoutMail && env.PASSWORD_RECOVERY !== 'disabled' && (!recoveryEnabled(env) || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(env.SUPPORT_EMAIL || ''))) {
      throw Error('Configure RESEND_API_KEY, MAIL_FROM and SUPPORT_EMAIL before production');
    }
  }
  const port = Number(env.PORT || 3000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be an integer between 1 and 65535.');
  }
  return { port };
}

module.exports = { validateEnvironment, recoveryEnabled };
