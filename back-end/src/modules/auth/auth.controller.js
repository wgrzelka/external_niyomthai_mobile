const service = require('./auth.service');
const asyncHandler = require('../../utils/asyncHandler');

// ============================
// REGISTER – STEP 1 (DATA)
// ============================
const registerEmail = asyncHandler(async (req, res) => {
  const { firstName, lastName, email, phone, password, acceptTerms } = req.body;

  const result = await service.registerEmail({
    firstName,
    lastName,
    email,
    phone,
    password,
    acceptTerms,
  });

  res.status(201).json(result);
});

// ============================
// REGISTER – STEP 2 (CONSENTS)
// ============================
const registerConsents = asyncHandler(async (req, res) => {
  const { customerId, consents } = req.body;

  if (!customerId) {
    return res.status(400).json({
      error: 'CUSTOMER_ID_REQUIRED',
      message: 'customerId is required for consents step',
    });
  }

  const result = await service.registerConsents({
    customerId,
    consents,
  });

  res.json(result);
});

// ============================
// EMAIL ACTIVATION
// ============================
const activateEmail = asyncHandler(async (req, res) => {
  const { token } = req.body;

  await service.activateEmail({ token });

  res.json({ ok: true });
});

// ============================
// LOGIN / TOKENS
// ============================
const loginEmail = asyncHandler(async (req, res) => {
  const result = await service.loginEmail({
    email: req.body.email,
    password: req.body.password,
    ipAddress: req.ip,
    userAgent: req.headers['user-agent'],
  });

  res.json(result);
});


const loginGoogle = asyncHandler(async (req, res) => {
  const { idToken } = req.body;

  if (!idToken) {
    return res.status(400).json({
      error: 'ID_TOKEN_REQUIRED',
    });
  }

  const result = await service.loginGoogle({
    idToken,
    deviceInfo: req.body.deviceInfo,
    ipAddress: req.ip,
    userAgent: req.headers['user-agent'],
  });

  res.json(result);
});

const refresh = asyncHandler(async (req, res) => {
  const result = await service.refresh(req.body);
  res.json(result);
});

const logout = asyncHandler(async (req, res) => {
  await service.logout(req.body);
  res.json({ ok: true });
});

const requestPasswordReset = asyncHandler(async (req, res) => {
  const result = await service.requestPasswordReset({
    email: req.body.email,
  });
  res.json(result);
});

const confirmPasswordReset = asyncHandler(async (req, res) => {
  const result = await service.confirmPasswordReset({
    token: req.body.token,
    password: req.body.password,
  });
  res.json(result);
});

const me = asyncHandler(async (req, res) => {
  const profile = await service.me({ customerId: req.user.customerId });

  res.json({
    customerId: profile.customerId,
    provider: profile.provider,
    hasPassword: profile.hasPassword,
  });
});

const setPassword = asyncHandler(async (req, res) => {
  const result = await service.setPassword({
    customerId: req.user.customerId,
    password: req.body.password,
  });

  res.json(result);
});

module.exports = {
  registerEmail,
  registerConsents,
  activateEmail,
  loginEmail,
  loginGoogle,
  refresh,
  logout,
  requestPasswordReset,
  confirmPasswordReset,
  me,
  setPassword,
};
