const express = require('express');

const router = express.Router();

router.get('/health', (req, res) => {
  res.json({
    ok: true,
    service: 'external-niyomthai-mobile-backend',
    ts: new Date().toISOString(),
  });
});

module.exports = { healthRoutes: router };
