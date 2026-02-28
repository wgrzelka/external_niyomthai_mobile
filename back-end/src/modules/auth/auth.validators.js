const { z } = require('zod');

const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const phoneRegex = /^[0-9+()\-\s]{7,}$/;

const registerEmailSchema = z.object({
  firstName: z.string().trim().min(2),
  lastName: z.string().trim().min(2),
  email: z.string().trim().toLowerCase().regex(emailRegex),
  phone: z.string().trim().regex(phoneRegex),
  password: z.string().min(8),
  acceptTerms: z.boolean().refine((v) => v === true, 'TERMS_REQUIRED'),
});

const activateEmailSchema = z.object({
  token: z.string().min(20),
});

const loginEmailSchema = z.object({
  email: z.string().trim().toLowerCase().regex(emailRegex),
  password: z.string().min(1),
});

const refreshSchema = z.object({
  refreshToken: z.string().min(20),
});

const registerGoogleSchema = z.object({
  idToken: z.string().min(20),
});

const loginGoogleSchema = z.object({
  idToken: z.string().min(20),
});

module.exports = {
  registerEmailSchema,
  activateEmailSchema,
  loginEmailSchema,
  refreshSchema,
  registerGoogleSchema,
  loginGoogleSchema,
};
