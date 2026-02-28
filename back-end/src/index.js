const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const pinoHttp = require('pino-http');

const { env } = require('./config/env');
const { limiter } = require('./middleware/rateLimit');
const { requestId } = require('./middleware/requestId');
const { notFound, errorHandler } = require('./middleware/errors');

const { healthRoutes } = require('./modules/health/health.routes');
const { authRoutes } = require('./modules/auth/auth.routes');
const testRoutes = require('./modules/test/test.controller');

const app = express();

// ---- security headers (OK behind reverse proxy)
app.use(
  helmet({
    crossOriginOpenerPolicy: false,
    crossOriginResourcePolicy: false,
  })
);

// ---- request id
app.use(requestId);

// ---- logging
app.use(
    pinoHttp({
        customProps: (req) => ({ requestId: req.requestId }),
    })
);

// ---- body
app.use(express.json({ limit: '1mb' }));

// ---- CORS (KANON)
const corsOptions = {
  origin: true, // <<< KLUCZ
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id'],
};


app.use(cors(corsOptions));

// Express 5 / path-to-regexp v6 safe pattern for preflight:
app.options(/.*/, cors(corsOptions));

// ---- Rate limit (after CORS; OPTIONS skipped inside limiter)
app.use(limiter);

// ---- Base route
app.get('/api', (req, res) => {
    res.json({ ok: true });
});

// ---- Modules
app.use('/api', healthRoutes);
app.use('/api/mobile/auth', authRoutes);
app.use('/api/mobile/internal', testRoutes);

// ---- 404 + error
app.use(notFound);
app.use(errorHandler);

// ---- Start HTTP only
app.listen(env.port, '0.0.0.0', () => {
    // IMPORTANT: backend never serves HTTPS
    // It is exposed via reverse proxy only.
    console.log(`API listening on http://127.0.0.1:${env.port}`);
});
