const nodemailer = require('nodemailer');
const { env } = require('../config/env');

const transporter = nodemailer.createTransport({
  host: env.smtp.host,
  port: env.smtp.port,
  secure: env.smtp.secure,
  auth: env.smtp.user
    ? {
        user: env.smtp.user,
        pass: env.smtp.pass,
      }
    : undefined,
});

async function sendVerificationEmail({ to, token }) {
  const verifyUrl = `${env.app.frontendUrl}/verify-email?token=${token}`;

  await transporter.sendMail({
    from: env.smtp.from,
    to,
    subject: 'Potwierdzenie rejestracji – Niyomthai',
    html: `
      <h2>Witaj!</h2>
      <p>Dziękujemy za rejestrację.</p>
      <p>Kliknij w link poniżej, aby aktywować konto:</p>
      <p>
        <a href="${verifyUrl}">Potwierdź konto</a>
      </p>
      <p>Jeżeli to nie Ty – zignoruj tę wiadomość.</p>
    `,
  });
}

module.exports = {
  sendVerificationEmail,
};
