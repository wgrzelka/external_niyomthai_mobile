const { verifyRegistrationToken } = require('../utils/jwt');

function requireRegistrationAuth(req, res, next) {
  const header = req.headers['authorization'] || '';
  const [type, token] = header.split(' ');

  if (type !== 'Bearer' || !token) {
    return res.status(401).json({
      error: 'UNAUTHORIZED',
      message: 'Missing registration token',
    });
  }

  try {
    const decoded = verifyRegistrationToken(token);
    req.user = decoded; // { customerId, stage: 'REGISTRATION', ... }
    return next();
  } catch (e) {
    return res.status(401).json({
      error: 'UNAUTHORIZED',
      message: 'Invalid or expired registration token',
    });
  }
}

module.exports = { requireRegistrationAuth };
