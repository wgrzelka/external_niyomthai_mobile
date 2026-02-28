const crypto = require('crypto');

function requestId(req, res, next) {
  const id =
    req.headers['x-request-id'] ||
    crypto.randomUUID(); // Node 20 – idealne

  req.requestId = id;
  res.setHeader('X-Request-Id', id);
  next();
}

module.exports = { requestId };
