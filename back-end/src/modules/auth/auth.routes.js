const express = require('express');
const ctrl = require('./auth.controller');
const { requireAuth } = require('../../middleware/auth');

const router = express.Router();

// ============================
// REGISTER
// ============================
router.post('/register/email', ctrl.registerEmail);
router.post('/register/consents', ctrl.registerConsents);

// ============================
// EMAIL ACTIVATION
// ============================
router.post('/activate-email', ctrl.activateEmail);

// ============================
// LOGIN
// ============================
router.post('/login/email', ctrl.loginEmail);
router.post('/login/google', ctrl.loginGoogle);

// ============================
// TOKEN
// ============================
router.post('/refresh', ctrl.refresh);
router.post('/logout', ctrl.logout);
router.post('/password/reset/request', ctrl.requestPasswordReset);
router.post('/password/reset/confirm', ctrl.confirmPasswordReset);

// ============================
// PROTECTED
// ============================
router.get('/me', requireAuth, ctrl.me);
router.post('/password/set', requireAuth, ctrl.setPassword);

module.exports = { authRoutes: router };
