const express = require('express');
const { requireAuth } = require('../../middleware/auth');


const router = express.Router();

router.get('/test', requireAuth, (req, res) => {
  res.json({
    ok: true,
    customerId: req.user.customerId,
  });
});

module.exports = router;
