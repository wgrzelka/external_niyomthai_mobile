const dotenv = require('dotenv');

/**
 * Load .env ONCE, at config level
 */
dotenv.config();

// ============================
// HELPERS
// ============================
function required(name) {
  const v = process.env[name];
  if (!v) {
    throw new Error(`Missing env var: ${name}`);
  }
  return v;
}

function int(name, def) {
  const v = process.env[name];
  if (v === undefined) return def;

  const n = Number(v);
  if (!Number.isFinite(n)) {
    throw new Error(`Invalid int env var: ${name}`);
  }
  return n;
}

function csv(name, def = '') {
  const v = process.env[name] ?? def;
  return v
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

// ============================
// ENV OBJECT (SINGLE SOURCE)
// ============================
const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: int('PORT', 3005),

  db: {
    host: required('DB_HOST'),
    port: int('DB_PORT', 5432),
    name: required('DB_NAME'),
    user: required('DB_USER'),
    password: required('DB_PASSWORD'),
  },

  jwt: {
    accessSecret: required('JWT_ACCESS_SECRET'),
    refreshSecret: required('JWT_REFRESH_SECRET'),
    registrationSecret: required('JWT_REGISTRATION_SECRET'),  // 🔥 DODAJ
    accessTtl: process.env.JWT_ACCESS_TTL || '15m',
    refreshTtl: process.env.JWT_REFRESH_TTL || '30d',
    registrationTtl: process.env.JWT_REGISTRATION_TTL || '1h', // 🔥 DODAJ
  },

  cors: {
    origins: csv('CORS_ORIGINS'),
  },

  rateLimit: {
    windowMs: int('RATE_LIMIT_WINDOW_MS', 60_000),
    max: int('RATE_LIMIT_MAX', 300),
  },

  smtp: {
    host: required('SMTP_HOST'),
    port: int('SMTP_PORT', 465),
    secure: required('SMTP_SECURE') === 'true',
    user: required('SMTP_USER'),
    pass: required('SMTP_PASS'),
    from: required('SMTP_FROM'),
  },

  google: {
    clientId: required('GOOGLE_CLIENT_ID'),
  },

  app: {
    frontendUrl: required('FRONTEND_URL'),
  },
};

module.exports = { env };
