import { db } from '../src/services/database';
import { redisService } from '../src/services/redis';
import { DatabaseTestHelper } from './helpers/database-helpers';

// Global test timeout
jest.setTimeout(30000);

// Global test setup
beforeAll(async () => {
  const workerId = process.env.JEST_WORKER_ID || '1';
  console.log(
    `🔧 Worker ${workerId} initializing for file: ${expect.getState().testPath || 'unknown'}`
  );

  // Initialize worker-specific database connection
  await DatabaseTestHelper.initializeWorker();

  // Wait for database connection
  try {
    await db.query('SELECT 1');
  } catch (error) {
    console.error('Database connection failed:', error);
    throw error;
  }

  // Wait for Redis connection and select worker-specific database
  try {
    await redisService.healthCheck();

    // Switch to worker-specific Redis database
    const workerId = process.env.JEST_WORKER_ID || '1';
    const redisDb = parseInt(workerId) % 16;
    await redisService.getClient().select(redisDb);
  } catch (error) {
    console.error('Redis connection failed:', error);
    throw error;
  }
});

// Global test cleanup
afterAll(async () => {
  try {
    await DatabaseTestHelper.closeAllConnections();
  } catch (error) {
    console.error('Cleanup error:', error);
  }
});

// Increase error trace size for better debugging
Error.stackTraceLimit = 20;

// Global test isolation hooks for individual tests
beforeEach(async () => {
  const workerId = process.env.JEST_WORKER_ID || '1';
  console.log(`🧪 Worker ${workerId} starting test isolation`);
  await DatabaseTestHelper.isolateTest();
});

afterEach(async () => {
  await DatabaseTestHelper.endTestIsolation();
});
