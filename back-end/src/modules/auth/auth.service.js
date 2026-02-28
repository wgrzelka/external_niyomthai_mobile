const repo = require('./auth.repo');
const bcrypt = require('bcrypt');
const crypto = require('crypto');
const { env } = require('../../config/env');
const { sendMail } = require('../../utils/email');
const { OAuth2Client } = require('google-auth-library');
const googleClient = new OAuth2Client(env.google.clientId);



// ============================
// BUSINESS ERROR HELPER
// ============================
function businessError(code, statusCode, message) {
  const err = new Error(message || code);
  err.code = code;
  err.statusCode = statusCode;
  return err;
}

// ============================
// REGISTER – STEP 1 (EMAIL + PHONE + PASSWORD)
// ============================
async function registerEmail({
  firstName,
  lastName,
  email,
  phone,
  password,
  acceptTerms,
}) {
  if (!acceptTerms) {
    throw businessError(
      'TERMS_NOT_ACCEPTED',
      400,
      'Terms must be accepted'
    );
  }

  const normalizedEmail = email.toLowerCase();

  // ============================
  // 1️⃣ EMAIL CHECK (RESUME LOGIC)
  // ============================
  const existingByEmail = await repo.getCustomerByEmail(normalizedEmail);

  if (existingByEmail) {
    if (existingByEmail.registration_status === 'ACTIVE') {
      throw businessError(
        'EMAIL_ALREADY_EXISTS',
        409,
        'Email already exists'
      );
    }

    // 🔥 RESUME REGISTRATION
    return {
      status: existingByEmail.registration_status,
      customerId: Number(existingByEmail.id),
    };
  }

  // ============================
  // 3️⃣ CREATE NEW CUSTOMER
  // ============================
  const passwordHash = await bcrypt.hash(password, 12);

  const customer = await repo.createCustomer({
    firstName,
    lastName,
    email: normalizedEmail,
    phone,
    passwordHash,
  });

  return {
    status: 'PENDING_CONSENTS',
    customerId: Number(customer.id),
  };
}

// ============================
// REGISTER – STEP 2 (CONSENTS)
// ============================
async function registerConsents({ customerId, consents }) {
  const customer = await repo.getCustomerById(customerId);

  if (!customer) {
    throw businessError(
      'CUSTOMER_NOT_FOUND',
      404,
      'Customer not found'
    );
  }

  if (customer.registration_status !== 'PENDING_CONSENTS') {
    throw businessError(
      'INVALID_REGISTRATION_STATE',
      409,
      'Invalid registration state'
    );
  }

  // ✅ jeżeli consenty są – zapisujemy
  if (Array.isArray(consents) && consents.length > 0) {
    const types = consents.map((c) => c.type);
    const uniq = new Set(types);

    if (uniq.size !== types.length) {
      throw businessError(
        'DUPLICATE_CONSENTS',
        400,
        'Duplicate consent types'
      );
    }

    await repo.saveConsents({ customerId, consents });
  }

  // ✅ ZAWSZE przechodzimy dalej
  await repo.updateRegistrationStatus({
    customerId,
    status: 'PENDING_EMAIL_VERIFICATION',
  });

  const token = await repo.createEmailVerificationToken(customerId);

  await sendMail({
    to: customer.email,
    subject: 'Potwierdź konto – Niyomthai',
    html: `
      <p>Cześć,</p>
      <p>Dziękujemy za rejestrację w Niyomthai.</p>
      <p>Kliknij w link, aby potwierdzić konto:</p>
      <p>
        <a href="${env.app.frontendUrl}/verify-email?token=${token}">
          Potwierdź konto
        </a>
      </p>
      <p>Jeżeli to nie Ty – zignoruj tę wiadomość.</p>
    `,
  });

  if (env.nodeEnv !== 'production') {
    console.log('[DEV] EMAIL VERIFICATION TOKEN:', token);
  }

  return {
    status: 'PENDING_EMAIL_VERIFICATION',
  };
}

// ============================
// EMAIL ACTIVATION
// ============================
async function activateEmail({ token }) {
  const tokenHash = crypto
    .createHash('sha256')
    .update(token)
    .digest('hex');

  const ok = await repo.useEmailVerificationToken(tokenHash);

  if (!ok) {
    throw businessError(
      'INVALID_TOKEN',
      400,
      'Invalid or expired token'
    );
  }
}

// ============================
// LOGIN / TOKENS
// ============================
async function loginEmail({ email, password, ipAddress, userAgent }) {
  return repo.loginEmail({
    email,
    password,
    ipAddress,
    userAgent,
  });
}


async function loginGoogle({ idToken, deviceInfo, ipAddress, userAgent }) {
  if (!idToken) {
    throw businessError('ID_TOKEN_REQUIRED', 400, 'idToken is required');
  }

  // 1) verify token with Google
  let payload;
  try {
    const ticket = await googleClient.verifyIdToken({
      idToken,
      audience: env.google.clientId
    });
    payload = ticket.getPayload();
  } catch (e) {
    throw businessError('INVALID_GOOGLE_TOKEN', 401, 'Invalid Google token');
  }

  // 2) payload -> identity
  const email = (payload.email || '').toLowerCase();
  const googleId = payload.sub;

  if (!email || !googleId) {
    throw businessError('INVALID_GOOGLE_TOKEN', 401, 'Google token payload invalid');
  }

  // 3) login/register in DB + JWT
  return repo.loginGoogle({
    email,
    googleId,
    firstName: payload.given_name ?? '',
    lastName: payload.family_name ?? '',
    avatarUrl: payload.picture ?? null,
    deviceInfo,
    ipAddress,
    userAgent,
  });
}


async function refresh(data) {
  return repo.refresh(data);
}

async function logout(data) {
  return repo.logout(data);
}

function validateStrongPassword(password) {
  if (typeof password !== 'string' || password.length < 8) {
    throw businessError(
      'WEAK_PASSWORD',
      400,
      'Password must be at least 8 characters long'
    );
  }

  const hasUpper = /[A-Z]/.test(password);
  const hasLower = /[a-z]/.test(password);
  const hasDigit = /\d/.test(password);
  const hasSpecial = /[!@#$%^&*(),.?":{}|<>_\-\\[\]\/+=~`]/.test(password);
  const noTripleRepeat = !/(.)\1\1/.test(password);
  const weakPatterns = ['12345678', 'password', 'qwerty', '11111111', '00000000'];
  const noWeakPattern = !weakPatterns.some((w) => password.toLowerCase().includes(w));

  if (!hasUpper || !hasLower || !hasDigit || !hasSpecial || !noTripleRepeat || !noWeakPattern) {
    throw businessError('WEAK_PASSWORD', 400, 'Password does not meet security requirements');
  }
}

async function requestPasswordReset({ email }) {
  if (typeof email !== 'string' || !email.trim()) {
    return { ok: true };
  }

  const normalizedEmail = email.trim().toLowerCase();
  const customer = await repo.getCustomerByEmail(normalizedEmail);

  // Never reveal whether account exists.
  if (!customer || customer.deleted_at || customer.status !== 'ACTIVE') {
    return { ok: true };
  }

  const token = await repo.createPasswordResetToken(customer.id);

  await sendMail({
    to: customer.email,
    subject: 'Reset hasła - Niyomthai',
    html: `
      <p>Cześć,</p>
      <p>Otrzymaliśmy prośbę o zresetowanie hasła.</p>
      <p>Kliknij link, aby ustawić nowe hasło:</p>
      <p>
        <a href="${env.app.frontendUrl}/change-password?token=${token}">
          Ustaw nowe hasło
        </a>
      </p>
      <p>Jeżeli to nie Ty, zignoruj tę wiadomość.</p>
    `,
  });

  if (env.nodeEnv !== 'production') {
    console.log('[DEV] PASSWORD RESET TOKEN:', token);
  }

  return { ok: true };
}

async function confirmPasswordReset({ token, password }) {
  if (typeof token !== 'string' || token.length < 20) {
    throw businessError('INVALID_OR_EXPIRED_TOKEN', 400, 'Invalid or expired token');
  }

  validateStrongPassword(password);

  const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
  const passwordHash = await bcrypt.hash(password, 12);
  const ok = await repo.usePasswordResetTokenAndSetPassword({ tokenHash, passwordHash });

  if (!ok) {
    throw businessError('INVALID_OR_EXPIRED_TOKEN', 400, 'Invalid or expired token');
  }

  return { ok: true };
}

async function me({ customerId }) {
  return repo.getMeProfile(customerId);
}

async function setPassword({ customerId, password }) {
  validateStrongPassword(password);

  const customer = await repo.getCustomerById(customerId);
  if (!customer || customer.deleted_at || customer.status !== 'ACTIVE') {
    throw businessError('ACCOUNT_NOT_ACTIVE', 403, 'Account not active');
  }

  const hasPassword = await repo.hasPassword(customerId);
  if (hasPassword) {
    throw businessError('PASSWORD_ALREADY_SET', 409, 'Password already set');
  }

  const passwordHash = await bcrypt.hash(password, 12);
  await repo.setPasswordForCustomer({ customerId, passwordHash, email: customer.email });

  return { ok: true };
}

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
