const db = require('../../config/db');
const crypto = require('crypto');
const bcrypt = require('bcrypt');
const { signAccessToken, signRefreshToken } = require('../../utils/jwt');
const { env } = require('../../config/env');
const { verifyRefreshToken } = require('../../utils/jwt');




function businessError(code, statusCode, message) {
    const err = new Error(message || code);
    err.code = code;
    err.statusCode = statusCode;
    return err;
}

async function loginGoogle({
    email,
    googleId,
    firstName,
    lastName,
    avatarUrl,
    deviceInfo,
    ipAddress,
    userAgent,
}) {
    if (!email || !googleId) {
        throw businessError('INVALID_GOOGLE_PAYLOAD', 400, 'Invalid Google payload');
    }

    const normalizedEmail = email.toLowerCase();

    // =========================================================
    // 1️⃣ Szukamy identity po GOOGLE ID (najpierw!)
    // =========================================================
    const { rows: identityRows } = await db.query(
        `
        SELECT *
        FROM mobile_customer_identity
        WHERE provider = 'GOOGLE'
          AND provider_user_id = $1
          AND revoked_at IS NULL
        `,
        [googleId]
    );

    let customer;

    if (identityRows[0]) {
        customer = await getCustomerById(identityRows[0].customer_id);
    } else {
        // =========================================================
        // 2️⃣ Nie ma identity → sprawdzamy czy email istnieje
        // =========================================================
        customer = await getCustomerByEmail(normalizedEmail);

        if (customer) {
            // Konto istnieje, ale bez Google identity
            // Możesz tu wybrać politykę:
            // A) blokuj
            // B) automatycznie linkuj

            // 🔒 Bezpieczna opcja:
            throw businessError(
                'ACCOUNT_EXISTS_LOCAL',
                409,
                'Account exists with different provider'
            );
        }

        // =========================================================
        // 3️⃣ Tworzymy nowego customer
        // =========================================================
        const { rows } = await db.query(
            `
            INSERT INTO mobile_customer
              (first_name, last_name, email, is_email_verified, registration_status, status)
            VALUES
              ($1, $2, $3, true, 'ACTIVE', 'ACTIVE')
            RETURNING *
            `,
            [
                firstName ?? '',
                lastName ?? '',
                normalizedEmail,
            ]
        );

        customer = rows[0];

        // =========================================================
        // 4️⃣ Tworzymy identity GOOGLE
        // =========================================================
        await db.query(
            `
            INSERT INTO mobile_customer_identity
              (customer_id, provider, provider_user_id, email, is_primary)
            VALUES
              ($1, 'GOOGLE', $2, $3, true)
            `,
            [customer.id, googleId, normalizedEmail]
        );
    }

    // =========================================================
    // 🔐 ACCOUNT STATUS CHECK
    // =========================================================
    if (
        !customer ||
        customer.deleted_at ||
        customer.status !== 'ACTIVE' ||
        customer.registration_status !== 'ACTIVE'
    ) {
        throw businessError('ACCOUNT_NOT_ACTIVE', 403, 'Account not active');
    }


    // =========================================================
    // 5️⃣ Generujemy JWT
    // =========================================================
    const accessToken = signAccessToken({
        customerId: customer.id,
        provider: 'GOOGLE',
    });

    const refreshToken = signRefreshToken({
        customerId: customer.id,
    });

    const refreshHash = crypto.createHash('sha256').update(refreshToken).digest('hex');

    await db.query(
        `
        INSERT INTO mobile_customer_refresh_token
          (customer_id, token_hash, expires_at, device_info)
        VALUES ($1, $2, NOW() + interval '30 days', $3)
        `,
        [customer.id, refreshHash, deviceInfo ?? null]
    );

    await db.query(
        `
    UPDATE mobile_customer_identity
    SET last_used_at = NOW()
    WHERE provider = 'GOOGLE'
      AND provider_user_id = $1
      AND revoked_at IS NULL
    `,
        [googleId]
    );


    await logLoginAttempt(customer.id, 'GOOGLE', true, ipAddress, userAgent);

    return {
        accessToken,
        refreshToken,
        customer: {
            id: customer.id,
            firstName: customer.first_name,
            lastName: customer.last_name,
            email: customer.email,
            avatar: avatarUrl ?? null,
        },
    };
}



// ============================
// CUSTOMER
// ============================
async function getCustomerByEmail(email) {
    const { rows } = await db.query(
        `SELECT * FROM mobile_customer WHERE email = $1 AND deleted_at IS NULL`,
        [email.toLowerCase()]
    );
    return rows[0];
}

async function getCustomerById(id) {
    const { rows } = await db.query(
        `SELECT * FROM mobile_customer WHERE id = $1`,
        [id]
    );
    return rows[0];
}

async function hasPassword(customerId) {
    const { rows } = await db.query(
        `SELECT 1 FROM mobile_customer_password WHERE customer_id = $1 LIMIT 1`,
        [customerId]
    );
    return !!rows[0];
}

async function getMeProfile(customerId) {
    const customer = await getCustomerById(customerId);
    if (!customer) {
        const e = new Error('Customer not found');
        e.code = 'CUSTOMER_NOT_FOUND';
        e.statusCode = 404;
        throw e;
    }

    const passwordSet = await hasPassword(customerId);

    const { rows: identityRows } = await db.query(
        `
    SELECT provider
    FROM mobile_customer_identity
    WHERE customer_id = $1
      AND revoked_at IS NULL
    ORDER BY is_primary DESC, last_used_at DESC NULLS LAST, id ASC
    LIMIT 1
    `,
        [customerId]
    );

    return {
        customerId: Number(customerId),
        provider: identityRows[0]?.provider ?? 'LOCAL',
        hasPassword: passwordSet,
    };
}

async function setPasswordForCustomer({ customerId, passwordHash, email }) {
    const client = await db.pool.connect();
    try {
        await client.query('BEGIN');

        await client.query(
            `
      INSERT INTO mobile_customer_password (customer_id, password_hash)
      VALUES ($1, $2)
      `,
            [customerId, passwordHash]
        );

        await client.query(
            `
      INSERT INTO mobile_customer_identity
        (customer_id, provider, provider_user_id, email, is_primary)
      VALUES
        ($1, 'LOCAL', NULL, $2, false)
      ON CONFLICT DO NOTHING
      `,
            [customerId, email ?? null]
        );

        await client.query('COMMIT');
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }
}

async function createCustomer({
    firstName,
    lastName,
    email,
    phone,
    passwordHash,
}) {
    try {
        const { rows } = await db.query(
            `
      INSERT INTO mobile_customer
        (
          first_name,
          last_name,
          email,
          phone,
          is_email_verified,
          registration_status
        )
      VALUES
        ($1, $2, $3, $4, false, 'PENDING_CONSENTS')
      RETURNING *
      `,
            [
                firstName,
                lastName,
                email.toLowerCase(),
                phone ?? null,
            ]
        );

        const customer = rows[0];

        await db.query(
            `
      INSERT INTO mobile_customer_password
        (customer_id, password_hash)
      VALUES
        ($1, $2)
      `,
            [customer.id, passwordHash]
        );

        return customer;
    } catch (err) {
        // ============================
        // UNIQUE CONSTRAINTS
        // ============================
        if (err.code === '23505') {
            // email
            if (err.constraint === 'ux_mobile_customer_email_active') {
                const e = new Error('Email already exists');
                e.code = 'EMAIL_ALREADY_EXISTS';
                e.statusCode = 409;
                throw e;
            }

            // phone
            if (err.constraint === 'ux_mobile_customer_phone_active') {
                const e = new Error('Phone number already exists');
                e.code = 'PHONE_ALREADY_EXISTS';
                e.statusCode = 409;
                throw e;
            }
        }

        throw err; // inne błędy → 500
    }
}


// ============================
// CONSENTS
// ============================
async function saveConsents({ customerId, consents }) {
    const client = await db.pool.connect(); // ← TO JEST KLUCZ

    try {
        await client.query('BEGIN');

        for (const c of consents) {
            // 1) revoke previous active consent
            await client.query(
                `
        UPDATE mobile_customer_consents
        SET revoked_at = NOW()
        WHERE customer_id = $1
          AND consent_type = $2
          AND revoked_at IS NULL
        `,
                [customerId, c.type]
            );

            // 2) insert new consent record
            await client.query(
                `
        INSERT INTO mobile_customer_consents (
          customer_id,
          consent_type,
          granted,
          granted_at,
          source
        ) VALUES ($1, $2, $3, $4, 'MOBILE_APP')
        `,
                [
                    customerId,
                    c.type,
                    c.granted,
                    c.granted ? new Date() : null,
                ]
            );
        }

        await client.query('COMMIT');
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release(); // ← OBOWIĄZKOWE
    }
}



// ============================
// REGISTRATION STATUS
// ============================
async function updateRegistrationStatus({ customerId, status }) {
    await db.query(
        `
    UPDATE mobile_customer
    SET registration_status = $2
    WHERE id = $1
    `,
        [customerId, status]
    );
}

// ============================
// EMAIL VERIFICATION
// ============================
async function createEmailVerificationToken(customerId) {
    const token = crypto.randomBytes(32).toString('hex');
    const tokenHash = crypto
        .createHash('sha256')
        .update(token)
        .digest('hex');

    const expiresAt = new Date(Date.now() + 1000 * 60 * 60 * 24); // 24h

    const client = await db.pool.connect();

    try {
        await client.query('BEGIN');

        // 1️⃣ unieważnij poprzedni aktywny token (jeśli istnieje)
        await client.query(
            `
      UPDATE mobile_customer_email_verification
      SET used_at = NOW()
      WHERE customer_id = $1
        AND used_at IS NULL
      `,
            [customerId]
        );

        // 2️⃣ wstaw nowy token
        await client.query(
            `
      INSERT INTO mobile_customer_email_verification (
        customer_id,
        token_hash,
        expires_at
      ) VALUES ($1, $2, $3)
      `,
            [customerId, tokenHash, expiresAt]
        );

        await client.query('COMMIT');
        return token;
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }
}

async function createPasswordResetToken(customerId) {
    const token = crypto.randomBytes(32).toString('hex');
    const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
    const expiresAt = new Date(Date.now() + 1000 * 60 * 60); // 1h

    const client = await db.pool.connect();
    try {
        await client.query('BEGIN');

        await client.query(
            `
      UPDATE mobile_customer_password_reset
      SET used_at = NOW()
      WHERE customer_id = $1
        AND used_at IS NULL
      `,
            [customerId]
        );

        await client.query(
            `
      INSERT INTO mobile_customer_password_reset
        (customer_id, token_hash, expires_at)
      VALUES
        ($1, $2, $3)
      `,
            [customerId, tokenHash, expiresAt]
        );

        await client.query('COMMIT');
        return token;
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }
}

async function usePasswordResetTokenAndSetPassword({ tokenHash, passwordHash }) {
    const client = await db.pool.connect();
    try {
        await client.query('BEGIN');

        const { rows } = await client.query(
            `
      SELECT pr.id, pr.customer_id, c.email
      FROM mobile_customer_password_reset pr
      JOIN mobile_customer c ON c.id = pr.customer_id
      WHERE pr.token_hash = $1
        AND pr.used_at IS NULL
        AND pr.expires_at > NOW()
        AND c.deleted_at IS NULL
        AND c.status = 'ACTIVE'
      LIMIT 1
      `,
            [tokenHash]
        );

        const row = rows[0];
        if (!row) {
            await client.query('ROLLBACK');
            return false;
        }

        await client.query(
            `
      INSERT INTO mobile_customer_password
        (customer_id, password_hash, password_updated_at, failed_attempts, locked_until, updated_at)
      VALUES
        ($1, $2, NOW(), 0, NULL, NOW())
      ON CONFLICT (customer_id)
      DO UPDATE SET
        password_hash = EXCLUDED.password_hash,
        password_updated_at = NOW(),
        failed_attempts = 0,
        locked_until = NULL,
        updated_at = NOW()
      `,
            [row.customer_id, passwordHash]
        );

        await client.query(
            `
      INSERT INTO mobile_customer_identity
        (customer_id, provider, provider_user_id, email, is_primary)
      VALUES
        ($1, 'LOCAL', NULL, $2, false)
      ON CONFLICT DO NOTHING
      `,
            [row.customer_id, row.email ?? null]
        );

        await client.query(
            `
      UPDATE mobile_customer_password_reset
      SET used_at = NOW()
      WHERE id = $1
      `,
            [row.id]
        );

        await client.query('COMMIT');
        return true;
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }
}


async function useEmailVerificationToken(tokenHash) {
    const { rowCount } = await db.query(
        `
    UPDATE mobile_customer_email_verification ev
    SET used_at = NOW()
    FROM mobile_customer c
    WHERE ev.customer_id = c.id
      AND ev.token_hash = $1
      AND ev.used_at IS NULL
      AND ev.expires_at > NOW()
    `,
        [tokenHash]
    );

    if (rowCount === 0) return false;

    await db.query(
        `
    UPDATE mobile_customer
    SET is_email_verified = true,
        registration_status = 'ACTIVE'
    WHERE id = (
      SELECT customer_id
      FROM mobile_customer_email_verification
      WHERE token_hash = $1
    )
    `,
        [tokenHash]
    );

    return true;

}

async function loginEmail({ email, password, ipAddress, userAgent }) {
    const normalizedEmail = email.toLowerCase();

    const customer = await getCustomerByEmail(normalizedEmail);

    if (!customer) {
        await logLoginAttempt(null, 'LOCAL', false, ipAddress, userAgent);
        throwAuthError();
    }

    // 1️⃣ Konto musi być aktywne
    if (
        customer.status !== 'ACTIVE' ||
        customer.registration_status !== 'ACTIVE' ||
        !customer.is_email_verified
    ) {
        throw businessError(
            'ACCOUNT_NOT_ACTIVE',
            403,
            'Account not active'
        );
    }

    // 2️⃣ Pobierz hasło
    const { rows } = await db.query(
        `SELECT password_hash, failed_attempts, locked_until
     FROM mobile_customer_password
     WHERE customer_id = $1`,
        [customer.id]
    );

    if (!rows[0]) {
        throwAuthError();
    }

    const pwd = rows[0];

    // 3️⃣ Sprawdź lock
    if (pwd.locked_until && new Date(pwd.locked_until) > new Date()) {
        throw businessError(
            'ACCOUNT_LOCKED',
            423,
            'Account temporarily locked'
        );
    }

    const valid = await bcrypt.compare(password, pwd.password_hash);

    if (!valid) {
        await handleFailedLogin(customer.id);
        await logLoginAttempt(customer.id, 'LOCAL', false, ipAddress, userAgent);
        throwAuthError();
    }

    // reset failed attempts
    await db.query(
        `UPDATE mobile_customer_password
     SET failed_attempts = 0,
         locked_until = NULL
     WHERE customer_id = $1`,
        [customer.id]
    );

    // ==========================
    // JWT
    // ==========================

    const accessToken = signAccessToken({
        customerId: customer.id,
        provider: 'LOCAL',
    });

    const refreshToken = signRefreshToken({
        customerId: customer.id,
    });

    const refreshHash = crypto
        .createHash('sha256')
        .update(refreshToken)
        .digest('hex');

    await db.query(
        `
    INSERT INTO mobile_customer_refresh_token
      (customer_id, token_hash, expires_at)
    VALUES ($1, $2, NOW() + interval '30 days')
    `,
        [customer.id, refreshHash]
    );

    await logLoginAttempt(customer.id, 'LOCAL', true, ipAddress, userAgent);


    return {
        accessToken,
        refreshToken,
        customer: {
            id: customer.id,
            firstName: customer.first_name,
            lastName: customer.last_name,
            email: customer.email,
        },
    };
}
function throwAuthError() {
    const e = new Error('Invalid credentials');
    e.code = 'INVALID_CREDENTIALS';
    e.statusCode = 401;
    throw e;
}

async function handleFailedLogin(customerId) {
    await db.query(
        `
    UPDATE mobile_customer_password
    SET failed_attempts = failed_attempts + 1,
        locked_until =
          CASE
            WHEN failed_attempts + 1 >= 5
            THEN NOW() + interval '15 minutes'
            ELSE locked_until
          END
    WHERE customer_id = $1
    `,
        [customerId]
    );
}

async function logLoginAttempt(customerId, provider, success, ip, userAgent) {
    await db.query(
        `
    INSERT INTO mobile_customer_login_history
      (customer_id, provider, ip_address, user_agent, success)
    VALUES ($1, $2, $3, $4, $5)
    `,
        [customerId, provider ?? 'LOCAL', ip ?? null, userAgent ?? null, success]
    );
}



async function refresh({ refreshToken, deviceInfo }) {
    if (!refreshToken) {
        const e = new Error('refreshToken required');
        e.code = 'REFRESH_TOKEN_REQUIRED';
        e.statusCode = 400;
        throw e;
    }

    let payload;
    try {
        payload = verifyRefreshToken(refreshToken);
    } catch (err) {
        const e = new Error('Invalid refresh token');
        e.code = 'INVALID_REFRESH_TOKEN';
        e.statusCode = 401;
        throw e;
    }

    const customerId = payload.customerId;
    if (!customerId) {
        const e = new Error('Invalid refresh token');
        e.code = 'INVALID_REFRESH_TOKEN';
        e.statusCode = 401;
        throw e;
    }

    const tokenHash = crypto.createHash('sha256').update(refreshToken).digest('hex');

    // 1) Sprawdź w DB czy token istnieje i nie jest revoked i nie wygasł
    const { rows } = await db.query(
        `
    SELECT id, customer_id, expires_at, revoked_at
    FROM mobile_customer_refresh_token
    WHERE token_hash = $1
    LIMIT 1
    `,
        [tokenHash]
    );

    const row = rows[0];
    if (!row) {
        const e = new Error('Refresh token not found');
        e.code = 'REFRESH_TOKEN_NOT_FOUND';
        e.statusCode = 401;
        throw e;
    }

    if (row.revoked_at) {
        const e = new Error('Refresh token revoked');
        e.code = 'REFRESH_TOKEN_REVOKED';
        e.statusCode = 401;
        throw e;
    }

    if (new Date(row.expires_at) <= new Date()) {
        const e = new Error('Refresh token expired');
        e.code = 'REFRESH_TOKEN_EXPIRED';
        e.statusCode = 401;
        throw e;
    }

    if (Number(row.customer_id) !== Number(customerId)) {
        const e = new Error('Refresh token mismatch');
        e.code = 'INVALID_REFRESH_TOKEN';
        e.statusCode = 401;
        throw e;
    }

    // 2) Sprawdź customer status (ACTIVE + email verified)
    const customer = await getCustomerById(customerId);
    if (
        !customer ||
        customer.deleted_at ||
        customer.status !== 'ACTIVE' ||
        customer.registration_status !== 'ACTIVE' ||
        !customer.is_email_verified
    ) {
        const e = new Error('Account not active');
        e.code = 'ACCOUNT_NOT_ACTIVE';
        e.statusCode = 403;
        throw e;
    }

    // =========================================================
    // USTAL PROVIDER Z IDENTITY
    // =========================================================
    const { rows: identityRows } = await db.query(
        `
    SELECT provider
    FROM mobile_customer_identity
    WHERE customer_id = $1
      AND revoked_at IS NULL
    ORDER BY is_primary DESC, last_used_at DESC NULLS LAST, id ASC
    LIMIT 1
    `,
        [customer.id]
    );

    const provider = identityRows[0]?.provider ?? 'LOCAL';

    const accessToken = signAccessToken({
        customerId: customer.id,
        provider,
    });

    const newRefreshToken = signRefreshToken({
        customerId: customer.id,
    });

    const newHash = crypto.createHash('sha256').update(newRefreshToken).digest('hex');

    const client = await db.pool.connect();
    try {
        await client.query('BEGIN');

        await client.query(
            `
      UPDATE mobile_customer_refresh_token
      SET revoked_at = NOW()
      WHERE id = $1 AND revoked_at IS NULL
      `,
            [row.id]
        );

        await client.query(
            `
      INSERT INTO mobile_customer_refresh_token
        (customer_id, token_hash, expires_at, device_info)
      VALUES
        ($1, $2, NOW() + interval '30 days', $3)
      `,
            [customer.id, newHash, deviceInfo ?? null]
        );

        await client.query('COMMIT');
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }

    return { accessToken, refreshToken: newRefreshToken };
}

async function logout({ refreshToken }) {
    if (!refreshToken) {
        const e = new Error('refreshToken required');
        e.code = 'REFRESH_TOKEN_REQUIRED';
        e.statusCode = 400;
        throw e;
    }

    const tokenHash = crypto.createHash('sha256').update(refreshToken).digest('hex');

    await db.query(
        `
    UPDATE mobile_customer_refresh_token
    SET revoked_at = NOW()
    WHERE token_hash = $1 AND revoked_at IS NULL
    `,
        [tokenHash]
    );

    return { ok: true };
}

module.exports = {
    getCustomerByEmail,
    getCustomerById,
    hasPassword,
    getMeProfile,
    setPasswordForCustomer,
    createCustomer,
    saveConsents,
    updateRegistrationStatus,
    createEmailVerificationToken,
    createPasswordResetToken,
    useEmailVerificationToken,
    usePasswordResetTokenAndSetPassword,

    loginEmail,
    loginGoogle,
    refresh,
    logout,
};


