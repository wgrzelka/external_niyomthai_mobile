const nodemailer = require('nodemailer');
const { env } = require('../config/env'); // ✅ POPRAWNY IMPORT

// ============================
// SMTP TRANSPORT
// ============================
const transporter = nodemailer.createTransport({
  host: env.smtp.host,          // np. server428669.nazwa.pl
  port: env.smtp.port,          // 465
  secure: env.smtp.secure,      // true dla 465
  auth: {
    user: env.smtp.user,
    pass: env.smtp.pass,
  },
  tls: {
    rejectUnauthorized: false,  // wymagane na nazwa.pl
  },
});

// ============================
// SEND MAIL
// ============================
async function sendMail({ to, subject, html }) {
  const info = await transporter.sendMail({
    from: env.smtp.from,
    to,
    subject,
    html,
  });

  console.log('[MAIL SENT]', info.messageId);
  return info;
}

module.exports = { sendMail };
