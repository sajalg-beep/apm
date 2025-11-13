// Initialize tracing BEFORE any other imports
require('./tracing');

const express = require('express');
const axios = require('axios');
const { trace, context, SpanStatusCode } = require('@opentelemetry/api');
const winston = require('winston');

// Configure logger
const logger = winston.createLogger({
  level: 'info',
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.json()
  ),
  transports: [
    new winston.transports.Console()
  ],
});

const app = express();
const PORT = process.env.PORT || 3000;
const PYTHON_SERVICE_URL = process.env.PYTHON_SERVICE_URL || 'http://localhost:5000';

app.use(express.json());

// Middleware to log requests
app.use((req, res, next) => {
  logger.info('Incoming request', {
    method: req.method,
    path: req.path,
    query: req.query,
  });
  next();
});

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    service: 'api-service',
    timestamp: new Date().toISOString(),
  });
});

// Root endpoint
app.get('/', (req, res) => {
  const tracer = trace.getTracer('api-service');
  const span = tracer.startSpan('handle-root-request');

  span.addEvent('Processing root request');
  span.setAttribute('http.route', '/');

  res.json({
    message: 'Welcome to the APM Demo API',
    service: 'api-service',
    endpoints: {
      '/': 'This endpoint',
      '/health': 'Health check',
      '/users': 'Get user list',
      '/users/:id': 'Get user by ID',
      '/process': 'Process data (calls Python service)',
      '/slow': 'Slow endpoint (simulates delay)',
      '/error': 'Error endpoint (simulates error)',
    },
  });

  span.setStatus({ code: SpanStatusCode.OK });
  span.end();
});

// Users endpoint
app.get('/users', async (req, res) => {
  const tracer = trace.getTracer('api-service');
  const span = tracer.startSpan('fetch-users');

  try {
    span.addEvent('Fetching users from database');

    // Simulate database query delay
    await new Promise(resolve => setTimeout(resolve, Math.random() * 100));

    const users = [
      { id: 1, name: 'Alice Johnson', email: 'alice@example.com', role: 'admin' },
      { id: 2, name: 'Bob Smith', email: 'bob@example.com', role: 'user' },
      { id: 3, name: 'Charlie Brown', email: 'charlie@example.com', role: 'user' },
      { id: 4, name: 'Diana Prince', email: 'diana@example.com', role: 'moderator' },
    ];

    span.setAttribute('user.count', users.length);
    span.addEvent('Users fetched successfully');

    logger.info('Users fetched', { count: users.length });

    res.json({ users, count: users.length });
    span.setStatus({ code: SpanStatusCode.OK });
  } catch (error) {
    span.recordException(error);
    span.setStatus({ code: SpanStatusCode.ERROR, message: error.message });
    logger.error('Error fetching users', { error: error.message });
    res.status(500).json({ error: 'Internal server error' });
  } finally {
    span.end();
  }
});

// Get user by ID
app.get('/users/:id', async (req, res) => {
  const tracer = trace.getTracer('api-service');
  const span = tracer.startSpan('fetch-user-by-id');

  try {
    const userId = parseInt(req.params.id);
    span.setAttribute('user.id', userId);

    // Simulate database query
    await new Promise(resolve => setTimeout(resolve, Math.random() * 50));

    const users = {
      1: { id: 1, name: 'Alice Johnson', email: 'alice@example.com', role: 'admin' },
      2: { id: 2, name: 'Bob Smith', email: 'bob@example.com', role: 'user' },
      3: { id: 3, name: 'Charlie Brown', email: 'charlie@example.com', role: 'user' },
      4: { id: 4, name: 'Diana Prince', email: 'diana@example.com', role: 'moderator' },
    };

    const user = users[userId];

    if (!user) {
      span.setAttribute('user.found', false);
      span.setStatus({ code: SpanStatusCode.ERROR, message: 'User not found' });
      logger.warn('User not found', { userId });
      return res.status(404).json({ error: 'User not found' });
    }

    span.setAttribute('user.found', true);
    span.setAttribute('user.role', user.role);
    logger.info('User fetched', { userId, role: user.role });

    res.json(user);
    span.setStatus({ code: SpanStatusCode.OK });
  } catch (error) {
    span.recordException(error);
    span.setStatus({ code: SpanStatusCode.ERROR, message: error.message });
    logger.error('Error fetching user', { error: error.message });
    res.status(500).json({ error: 'Internal server error' });
  } finally {
    span.end();
  }
});

// Process data endpoint (calls Python service)
app.post('/process', async (req, res) => {
  const tracer = trace.getTracer('api-service');
  const span = tracer.startSpan('process-data-request');

  try {
    const { data } = req.body;

    if (!data) {
      span.setStatus({ code: SpanStatusCode.ERROR, message: 'Missing data field' });
      return res.status(400).json({ error: 'Missing data field' });
    }

    span.setAttribute('data.length', data.length || 0);
    span.addEvent('Calling Python data processor service');

    logger.info('Processing data request', { dataLength: data.length || 0 });

    // Call Python service
    const response = await axios.post(`${PYTHON_SERVICE_URL}/analyze`, {
      data,
      timestamp: new Date().toISOString(),
    }, {
      timeout: 5000,
      headers: {
        'Content-Type': 'application/json',
      },
    });

    span.addEvent('Python service responded successfully');
    span.setAttribute('processing.success', true);

    logger.info('Data processed successfully', {
      resultLength: response.data.result?.length || 0
    });

    res.json({
      success: true,
      processed: response.data,
    });

    span.setStatus({ code: SpanStatusCode.OK });
  } catch (error) {
    span.recordException(error);
    span.setStatus({ code: SpanStatusCode.ERROR, message: error.message });

    logger.error('Error processing data', {
      error: error.message,
      code: error.code,
      pythonServiceUrl: PYTHON_SERVICE_URL,
    });

    res.status(500).json({
      error: 'Failed to process data',
      message: error.message,
    });
  } finally {
    span.end();
  }
});

// Slow endpoint to demonstrate latency tracking
app.get('/slow', async (req, res) => {
  const tracer = trace.getTracer('api-service');
  const span = tracer.startSpan('slow-operation');

  try {
    const delay = Math.random() * 3000 + 1000; // 1-4 seconds
    span.setAttribute('delay.ms', delay);

    logger.warn('Slow operation started', { delayMs: delay });

    await new Promise(resolve => setTimeout(resolve, delay));

    res.json({
      message: 'This was a slow operation',
      delay: `${Math.round(delay)}ms`,
    });

    span.setStatus({ code: SpanStatusCode.OK });
  } catch (error) {
    span.recordException(error);
    span.setStatus({ code: SpanStatusCode.ERROR, message: error.message });
    res.status(500).json({ error: 'Internal server error' });
  } finally {
    span.end();
  }
});

// Error endpoint to demonstrate error tracking
app.get('/error', (req, res) => {
  const tracer = trace.getTracer('api-service');
  const span = tracer.startSpan('error-operation');

  try {
    logger.error('Intentional error triggered');
    span.addEvent('Throwing intentional error');

    throw new Error('This is an intentional error for testing');
  } catch (error) {
    span.recordException(error);
    span.setStatus({ code: SpanStatusCode.ERROR, message: error.message });

    res.status(500).json({
      error: error.message,
      stack: process.env.NODE_ENV === 'development' ? error.stack : undefined,
    });
  } finally {
    span.end();
  }
});

// 404 handler
app.use((req, res) => {
  logger.warn('Route not found', { path: req.path, method: req.method });
  res.status(404).json({ error: 'Not found' });
});

// Error handler
app.use((err, req, res, next) => {
  logger.error('Unhandled error', { error: err.message, stack: err.stack });
  res.status(500).json({ error: 'Internal server error' });
});

// Start server
app.listen(PORT, () => {
  logger.info(`🚀 API Service started on port ${PORT}`);
  logger.info(`🔗 Python service URL: ${PYTHON_SERVICE_URL}`);
  console.log(`\n📊 API Service running at http://localhost:${PORT}`);
  console.log(`📈 Metrics and traces being sent to OpenTelemetry Collector\n`);
});
