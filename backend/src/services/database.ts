import { Pool, PoolClient, QueryResult, QueryResultRow } from 'pg';
import { config } from '../config';
import {
  SqliteDatabaseService,
  createSqliteDatabaseService,
  SqliteQueryResult,
} from './sqlite-database';

let pool: Pool | null = null;

// Common database client interface for transactions
export interface DatabaseClient {
  query<T extends QueryResultRow = any>(
    text: string,
    params?: any[]
  ): Promise<QueryResult<T> | SqliteQueryResult<T>>;
}

export interface DatabaseService {
  query<T extends QueryResultRow = any>(
    text: string,
    params?: any[]
  ): Promise<QueryResult<T> | SqliteQueryResult<T>>;
  transaction<T>(callback: (client: DatabaseClient) => Promise<T>): Promise<T>;
  healthCheck(): Promise<boolean>;
  close(): Promise<void>;
}

// PostgreSQL-specific interface that includes getClient
export interface PostgresDatabaseService extends DatabaseService {
  getClient(): Promise<PoolClient>;
}

function getWorkerAwareDatabaseUrl(): string {
  // In test environment, use worker-specific database if Jest worker ID is available
  if (process.env.NODE_ENV === 'test' && process.env.JEST_WORKER_ID) {
    try {
      const dbUrl = new URL(config.DATABASE_URL!);
      const baseDbName = dbUrl.pathname.slice(1); // Remove leading slash
      const workerId = process.env.JEST_WORKER_ID;
      const workerDbName = `${baseDbName}_worker_${workerId}`;

      // Replace database name in the URL
      dbUrl.pathname = `/${workerDbName}`;
      return dbUrl.toString();
    } catch (error) {
      console.warn(
        'Failed to parse DATABASE_URL for worker, using original:',
        error
      );
      return config.DATABASE_URL!;
    }
  }

  // Production and non-worker test environments use original URL
  return config.DATABASE_URL!;
}

export function createPostgresDatabaseService(): PostgresDatabaseService {
  if (!pool) {
    pool = new Pool({
      connectionString: getWorkerAwareDatabaseUrl(),
      // Connection pool configuration
      min: 2, // Minimum number of connections
      max: 20, // Maximum number of connections
      idleTimeoutMillis: 30000, // Close idle connections after 30 seconds
      connectionTimeoutMillis: 5000, // Timeout when acquiring connection
      // Connection configuration
      // Statement timeout
      statement_timeout: 30000, // 30 seconds
      query_timeout: 30000, // 30 seconds
      // Keep alive
      keepAlive: true,
      keepAliveInitialDelayMillis: 10000,
    });

    // Handle pool errors
    pool.on('error', err => {
      console.error('PostgreSQL pool error:', err);
    });

    // Handle client connection events
    pool.on('connect', client => {
      if (process.env.NODE_ENV !== 'test') {
        console.debug('New PostgreSQL client connected');
      }
    });

    pool.on('acquire', client => {
      if (process.env.NODE_ENV !== 'test') {
        console.debug('PostgreSQL client acquired from pool');
      }
    });

    pool.on('remove', client => {
      if (process.env.NODE_ENV !== 'test') {
        console.debug('PostgreSQL client removed from pool');
      }
    });
  }

  return {
    async query<T extends QueryResultRow = any>(
      text: string,
      params?: any[]
    ): Promise<QueryResult<T>> {
      if (!pool) {
        throw new Error('Database pool not initialized');
      }

      const start = Date.now();

      try {
        const result = await pool.query<T>(text, params);
        const duration = Date.now() - start;

        if (process.env.NODE_ENV !== 'test') {
          console.debug('Executed query', {
            text: text.slice(0, 100),
            duration,
            rows: result.rowCount,
          });
        }

        return result;
      } catch (error) {
        const duration = Date.now() - start;
        console.error('Database query error', {
          text: text.slice(0, 100),
          duration,
          error: error instanceof Error ? error.message : error,
        });
        throw error;
      }
    },

    async getClient(): Promise<PoolClient> {
      if (!pool) {
        throw new Error('Database pool not initialized');
      }
      return pool.connect();
    },

    async transaction<T>(
      callback: (client: DatabaseClient) => Promise<T>
    ): Promise<T> {
      const poolClient = await this.getClient();

      try {
        await poolClient.query('BEGIN');
        const result = await callback(poolClient);
        await poolClient.query('COMMIT');
        return result;
      } catch (error) {
        await poolClient.query('ROLLBACK');
        throw error;
      } finally {
        poolClient.release();
      }
    },

    async healthCheck(): Promise<boolean> {
      try {
        const result = await this.query('SELECT 1 as health_check');
        return result.rows.length === 1 && result.rows[0].health_check === 1;
      } catch (error) {
        console.error('Database health check failed:', error);
        return false;
      }
    },

    async close(): Promise<void> {
      if (pool) {
        await pool.end();
        pool = null;
        if (process.env.NODE_ENV !== 'test') {
          console.info('Database pool closed');
        }
      }
    },
  };
}

// Factory function to create the appropriate database service
export function createDatabaseService(): DatabaseService {
  if (config.DB_TYPE === 'sqlite') {
    return createSqliteDatabaseService();
  } else {
    return createPostgresDatabaseService();
  }
}

// Global database instance
export const db = createDatabaseService();
