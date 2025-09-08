import { db } from '../../src/services/database';
import { redisService } from '../../src/services/redis';
import { Pool } from 'pg';
import { config } from '../../src/config';

/**
 * Database test utilities for setup, teardown, and isolation
 * Supports both transaction-based and cleanup-based isolation
 */
export class DatabaseTestHelper {
  private static workerDbPool: Pool | null = null;
  private static transactionClient: any = null;
  private static isolationStrategy: 'transaction' | 'cleanup' = 'transaction';
  private static readonly isPostgres = config.DB_TYPE === 'postgres';

  /**
   * Initialize worker-specific database connection
   */
  static async initializeWorker(): Promise<void> {
    // SQLite doesn't need worker pool initialization
    if (!DatabaseTestHelper.isPostgres) {
      return;
    }

    const workerId = process.env.JEST_WORKER_ID || '1';
    let connectionString: string;
    
    // Extract database parameters from DATABASE_URL or use individual env vars as fallback
    if (process.env.DATABASE_URL) {
      try {
        const dbUrl = new URL(process.env.DATABASE_URL);
        const baseDbName = dbUrl.pathname.slice(1) || 'mlog_test'; // Remove leading slash
        const workerDbName = `${baseDbName}_worker_${workerId}`;
        
        // Replace database name in the URL
        dbUrl.pathname = `/${workerDbName}`;
        connectionString = dbUrl.toString();
      } catch (error) {
        console.warn('⚠️  Failed to parse DATABASE_URL, falling back to individual env vars:', error);
        // Fallback to individual env vars
        const baseDbName = process.env.TEST_DB_NAME || 'mlog_test';
        const dbUser = process.env.TEST_DB_USER || 'mlog_user';
        const dbPassword = process.env.TEST_DB_PASSWORD || 'mlog_password';
        const dbHost = process.env.TEST_DB_HOST || 'localhost';
        const dbPort = process.env.TEST_DB_PORT || '5432';
        const workerDbName = `${baseDbName}_worker_${workerId}`;
        connectionString = `postgresql://${dbUser}:${dbPassword}@${dbHost}:${dbPort}/${workerDbName}`;
      }
    } else {
      // Fallback to individual env vars when DATABASE_URL is not provided
      const baseDbName = process.env.TEST_DB_NAME || 'mlog_test';
      const dbUser = process.env.TEST_DB_USER || 'mlog_user';
      const dbPassword = process.env.TEST_DB_PASSWORD || 'mlog_password';
      const dbHost = process.env.TEST_DB_HOST || 'localhost';
      const dbPort = process.env.TEST_DB_PORT || '5432';
      const workerDbName = `${baseDbName}_worker_${workerId}`;
      connectionString = `postgresql://${dbUser}:${dbPassword}@${dbHost}:${dbPort}/${workerDbName}`;
    }
    
    if (!DatabaseTestHelper.workerDbPool) {
      DatabaseTestHelper.workerDbPool = new Pool({
        connectionString,
        max: 5, // Limit connections per worker
        idleTimeoutMillis: 30000,
      });
    }
  }

  /**
   * Get worker-specific database client
   */
  static async getWorkerClient(): Promise<any> {
    if (!DatabaseTestHelper.isPostgres) {
      // For SQLite, return a mock client that uses the main db service
      return {
        query: (text: string, params?: any[]) => db.query(text, params),
        release: () => Promise.resolve(),
      };
    }

    if (!DatabaseTestHelper.workerDbPool) {
      await DatabaseTestHelper.initializeWorker();
    }
    return DatabaseTestHelper.workerDbPool!.connect();
  }

  /**
   * Begin transaction for test isolation
   */
  static async beginTransaction(): Promise<void> {
    if (DatabaseTestHelper.isolationStrategy !== 'transaction') {
      return;
    }

    // SQLite doesn't support nested transactions in the same way, use cleanup strategy
    if (!DatabaseTestHelper.isPostgres) {
      DatabaseTestHelper.isolationStrategy = 'cleanup';
      return;
    }

    try {
      DatabaseTestHelper.transactionClient = await DatabaseTestHelper.getWorkerClient();
      await DatabaseTestHelper.transactionClient.query('BEGIN');
    } catch (error) {
      console.error('Failed to begin transaction:', error);
      // Fallback to cleanup strategy
      DatabaseTestHelper.isolationStrategy = 'cleanup';
    }
  }

  /**
   * Rollback transaction for test isolation
   */
  static async rollbackTransaction(): Promise<void> {
    if (DatabaseTestHelper.isolationStrategy !== 'transaction' || !DatabaseTestHelper.transactionClient) {
      return;
    }

    try {
      await DatabaseTestHelper.transactionClient.query('ROLLBACK');
      DatabaseTestHelper.transactionClient.release();
      DatabaseTestHelper.transactionClient = null;
    } catch (error) {
      console.error('Failed to rollback transaction:', error);
      // Release the client anyway
      if (DatabaseTestHelper.transactionClient) {
        DatabaseTestHelper.transactionClient.release();
        DatabaseTestHelper.transactionClient = null;
      }
    }
  }

  /**
   * Commit transaction (for explicit commits in tests)
   */
  static async commitTransaction(): Promise<void> {
    if (DatabaseTestHelper.isolationStrategy !== 'transaction' || !DatabaseTestHelper.transactionClient) {
      return;
    }

    try {
      await DatabaseTestHelper.transactionClient.query('COMMIT');
      DatabaseTestHelper.transactionClient.release();
      DatabaseTestHelper.transactionClient = null;
    } catch (error) {
      console.error('Failed to commit transaction:', error);
      if (DatabaseTestHelper.transactionClient) {
        DatabaseTestHelper.transactionClient.release();
        DatabaseTestHelper.transactionClient = null;
      }
      throw error;
    }
  }

  /**
   * Fast test isolation - uses transactions when possible, cleanup as fallback
   */
  static async isolateTest(): Promise<void> {
    if (DatabaseTestHelper.isolationStrategy === 'transaction') {
      await DatabaseTestHelper.beginTransaction();
    } else {
      await DatabaseTestHelper.cleanup();
    }
  }

  /**
   * End test isolation - rollback transaction or cleanup
   */
  static async endTestIsolation(): Promise<void> {
    if (DatabaseTestHelper.isolationStrategy === 'transaction') {
      await DatabaseTestHelper.rollbackTransaction();
    }
    // Cleanup strategy doesn't need end action as it cleans at start
  }

  /**
   * Clean up all test data from the database
   */
  static async cleanup(): Promise<void> {
    try {
      await db.query('BEGIN');
      
      // Delete in proper order to respect foreign key constraints
      await db.query('DELETE FROM session_activities WHERE 1=1');
      await db.query('DELETE FROM device_sessions WHERE 1=1');
      await db.query('DELETE FROM verification_tokens WHERE 1=1');
      await db.query('DELETE FROM entries WHERE 1=1');
      await db.query('DELETE FROM metrics WHERE 1=1');
      await db.query('DELETE FROM sync_state WHERE 1=1');
      await db.query('DELETE FROM users WHERE 1=1');
      
      await db.query('COMMIT');
    } catch (error) {
      await db.query('ROLLBACK');
      throw error;
    }
  }

  /**
   * Clean up Redis test data - uses worker-specific database
   */
  static async cleanupRedis(): Promise<void> {
    try {
      const workerId = process.env.JEST_WORKER_ID || '1';
      const redisDb = parseInt(workerId) % 16; // Redis has 16 databases (0-15)
      
      // Switch to worker-specific Redis database
      await redisService.getClient().select(redisDb);
      
      // Flush only the worker's Redis database
      await redisService.getClient().flushdb();
    } catch (error) {
      console.error('Redis cleanup failed:', error);
      // Don't throw, as Redis might not be available in all test environments
    }
  }

  /**
   * Full cleanup - both database and Redis
   */
  static async fullCleanup(): Promise<void> {
    await Promise.all([
      DatabaseTestHelper.cleanup(),
      DatabaseTestHelper.cleanupRedis(),
    ]);
  }

  /**
   * Close Redis connection (for test teardown)
   */
  static async closeRedis(): Promise<void> {
    try {
      await redisService.close();
    } catch (error) {
      console.error('Redis close failed:', error);
      // Don't throw, as Redis might already be closed
    }
  }

  /**
   * Close database connection (for test teardown)
   */
  static async closeDatabase(): Promise<void> {
    try {
      await db.close();
    } catch (error) {
      console.error('Database close failed:', error);
      // Don't throw, as database might already be closed
    }
  }

  /**
   * Close worker database pool
   */
  static async closeWorkerPool(): Promise<void> {
    try {
      if (DatabaseTestHelper.transactionClient) {
        await DatabaseTestHelper.rollbackTransaction();
      }
      
      if (DatabaseTestHelper.isPostgres && DatabaseTestHelper.workerDbPool) {
        await DatabaseTestHelper.workerDbPool.end();
        DatabaseTestHelper.workerDbPool = null;
      }
    } catch (error) {
      console.error('Worker pool close failed:', error);
    }
  }

  /**
   * Close all connections (for test teardown)
   */
  static async closeAllConnections(): Promise<void> {
    await Promise.all([
      DatabaseTestHelper.closeRedis(),
      DatabaseTestHelper.closeDatabase(),
      DatabaseTestHelper.closeWorkerPool(),
    ]);
  }

  /**
   * Reset auto-increment sequences
   */
  static async resetSequences(): Promise<void> {
    // SQLite handles auto-increment differently, no need to reset sequences
    if (!DatabaseTestHelper.isPostgres) {
      return;
    }

    try {
      // Reset all sequences to start from 1
      const sequences = [
        'users_id_seq',
        'device_sessions_id_seq',
        'session_activities_id_seq',
        'verification_tokens_id_seq',
        'metrics_id_seq',
        'entries_id_seq',
        'entries_sync_version_seq',
      ];

      for (const sequence of sequences) {
        try {
          await db.query(`ALTER SEQUENCE ${sequence} RESTART WITH 1`);
        } catch (error) {
          // Sequence might not exist, which is okay
          console.warn(`Could not reset sequence ${sequence}:`, error);
        }
      }
    } catch (error) {
      console.error('Failed to reset sequences:', error);
    }
  }

  /**
   * Get all users from database (for verification)
   */
  static async getAllUsers(): Promise<any[]> {
    const result = await db.query('SELECT * FROM users ORDER BY created_at');
    return result.rows;
  }

  /**
   * Get user by email (for verification)
   */
  static async getUserByEmail(email: string): Promise<any | null> {
    const result = await db.query('SELECT * FROM users WHERE email = $1', [email]);
    return result.rows[0] || null;
  }

  /**
   * Get user by ID (for verification)
   */
  static async getUserById(id: string): Promise<any | null> {
    const result = await db.query('SELECT * FROM users WHERE id = $1', [id]);
    return result.rows[0] || null;
  }

  /**
   * Get all verification tokens for a user
   */
  static async getVerificationTokens(userId: string): Promise<any[]> {
    const result = await db.query(
      'SELECT * FROM verification_tokens WHERE user_id = $1 ORDER BY created_at',
      [userId]
    );
    return result.rows;
  }

  /**
   * Get all device sessions for a user
   */
  static async getDeviceSessions(userId: string): Promise<any[]> {
    const result = await db.query(
      'SELECT * FROM device_sessions WHERE user_id = $1 ORDER BY created_at',
      [userId]
    );
    return result.rows;
  }

  /**
   * Get session activities for a user
   */
  static async getSessionActivities(userId: string): Promise<any[]> {
    const result = await db.query(
      'SELECT * FROM session_activities WHERE user_id = $1 ORDER BY created_at',
      [userId]
    );
    return result.rows;
  }

  /**
   * Check if database is empty (useful for test isolation verification)
   */
  static async isDatabaseClean(): Promise<boolean> {
    try {
      const tables = ['users', 'device_sessions', 'verification_tokens', 'session_activities', 'metrics', 'entries', 'sync_state'];
      
      for (const table of tables) {
        const result = await db.query(`SELECT COUNT(*) FROM ${table}`);
        const count = parseInt(result.rows[0].count);
        if (count > 0) {
          console.warn(`Table ${table} has ${count} rows`);
          return false;
        }
      }
      
      return true;
    } catch (error) {
      console.error('Failed to check database cleanliness:', error);
      return false;
    }
  }

  /**
   * Get database table counts (for debugging)
   */
  static async getTableCounts(): Promise<Record<string, number>> {
    try {
      const tables = ['users', 'device_sessions', 'verification_tokens', 'session_activities', 'metrics', 'entries', 'sync_state'];
      const counts: Record<string, number> = {};
      
      for (const table of tables) {
        const result = await db.query(`SELECT COUNT(*) FROM ${table}`);
        counts[table] = parseInt(result.rows[0].count);
      }
      
      return counts;
    } catch (error) {
      console.error('Failed to get table counts:', error);
      return {};
    }
  }

  /**
   * Execute raw SQL query (for test setup)
   */
  static async query(sql: string, params: any[] = []): Promise<any> {
    return db.query(sql, params);
  }

  /**
   * Check database connection
   */
  static async checkConnection(): Promise<boolean> {
    try {
      await db.query('SELECT 1');
      return true;
    } catch (error) {
      console.error('Database connection check failed:', error);
      return false;
    }
  }

  /**
   * Check Redis connection
   */
  static async checkRedisConnection(): Promise<boolean> {
    try {
      await redisService.healthCheck();
      return true;
    } catch (error) {
      console.error('Redis connection check failed:', error);
      return false;
    }
  }

  /**
   * Wait for database to be ready
   */
  static async waitForDatabase(maxRetries = 10, delayMs = 1000): Promise<void> {
    for (let i = 0; i < maxRetries; i++) {
      if (await DatabaseTestHelper.checkConnection()) {
        return;
      }
      
      if (i < maxRetries - 1) {
        await new Promise(resolve => setTimeout(resolve, delayMs));
      }
    }
    
    throw new Error('Database connection timeout');
  }

  /**
   * Wait for Redis to be ready
   */
  static async waitForRedis(maxRetries = 10, delayMs = 1000): Promise<void> {
    for (let i = 0; i < maxRetries; i++) {
      if (await DatabaseTestHelper.checkRedisConnection()) {
        return;
      }
      
      if (i < maxRetries - 1) {
        await new Promise(resolve => setTimeout(resolve, delayMs));
      }
    }
    
    throw new Error('Redis connection timeout');
  }

  /**
   * Create test isolation transaction (legacy method - for compatibility)
   */
  static async beginLegacyTransaction(): Promise<void> {
    await db.query('BEGIN');
  }

  /**
   * Rollback test transaction (legacy method - for compatibility)
   */
  static async rollbackLegacyTransaction(): Promise<void> {
    await db.query('ROLLBACK');
  }

  /**
   * Commit test transaction (legacy method - for compatibility)
   */
  static async commitLegacyTransaction(): Promise<void> {
    await db.query('COMMIT');
  }

  /**
   * Get all metrics for a user (for verification)
   */
  static async getMetricsForUser(userId: string): Promise<any[]> {
    const result = await db.query(
      'SELECT * FROM metrics WHERE user_id = $1 AND deleted_at IS NULL ORDER BY created_at',
      [userId]
    );
    return result.rows;
  }

  /**
   * Get all entries for a user (for verification)
   */
  static async getEntriesForUser(userId: string): Promise<any[]> {
    const result = await db.query(
      'SELECT * FROM entries WHERE user_id = $1 AND deleted_at IS NULL ORDER BY created_at',
      [userId]
    );
    return result.rows;
  }

  /**
   * Get metric by ID (for verification)
   */
  static async getMetricById(metricId: string): Promise<any | null> {
    const result = await db.query(
      'SELECT * FROM metrics WHERE id = $1 AND deleted_at IS NULL',
      [metricId]
    );
    return result.rows[0] || null;
  }

  /**
   * Get all metrics across all users (for isolation testing)
   */
  static async getAllMetrics(): Promise<any[]> {
    const result = await db.query(
      'SELECT * FROM metrics WHERE deleted_at IS NULL ORDER BY user_id, created_at'
    );
    return result.rows;
  }

  /**
   * Check if metric belongs to user (for isolation verification)
   */
  static async doesMetricBelongToUser(metricId: string, userId: string): Promise<boolean> {
    const result = await db.query(
      'SELECT 1 FROM metrics WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL',
      [metricId, userId]
    );
    return result.rows.length > 0;
  }
}