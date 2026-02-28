function notFound(req, res) {
  res.status(404).json({
    error: 'NOT_FOUND',
    message: 'Route not found',
    path: req.originalUrl,
    requestId: req.requestId,
  });
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  const status = err.statusCode || 500;

  // log techniczny (zostaje w logach)
  if (status >= 500) {
    console.error(err);
  }

  res.status(status).json({
    error: err.code || 'INTERNAL_ERROR',
    message: err.message || 'Unexpected error',
    requestId: req.requestId,
  });
}

module.exports = { notFound, errorHandler };
