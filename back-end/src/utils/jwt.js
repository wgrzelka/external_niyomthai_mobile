const jwt = require('jsonwebtoken');
const { env } = require('../config/env');

function signAccessToken(payload) {
  return jwt.sign(payload, env.jwt.accessSecret, { expiresIn: env.jwt.accessTtl });
}

function signRefreshToken(payload) {
  return jwt.sign(payload, env.jwt.refreshSecret, { expiresIn: env.jwt.refreshTtl });
}

function verifyAccessToken(token) {
  return jwt.verify(token, env.jwt.accessSecret);
}

function verifyRefreshToken(token) {
  return jwt.verify(token, env.jwt.refreshSecret);
}

// ============================
// REGISTRATION TOKEN (STEP FLOW)
// ============================
// used ONLY for: register/consents + activate-email (before login)
function signRegistrationToken(payload) {
  return jwt.sign(payload, env.jwt.registrationSecret, { expiresIn: env.jwt.registrationTtl });
}

function verifyRegistrationToken(token) {
  return jwt.verify(token, env.jwt.registrationSecret);
}

module.exports = {
  signAccessToken,
  signRefreshToken,
  verifyAccessToken,
  verifyRefreshToken,
  signRegistrationToken,
  verifyRegistrationToken,
};
