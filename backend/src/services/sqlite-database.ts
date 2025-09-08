import Database from 'better-sqlite3';
import path from 'path';
import fs from 'fs';
import { config } from '../config';
import { DatabaseClient } from './database';

export interface SqliteQueryResult<T = any> {
  rows: T[];
  rowCount: number;
}

export interface SqliteDatabaseService {
  query<T = any>(text: string, params?: any[]): Promise<SqliteQueryResult<T>>;
  transaction<T>(callback: (client: DatabaseClient) => Promise<T>): Promise<T>;
  healthCheck(): Promise<boolean>;
  close(): Promise<void>;
  getDatabase(): Database.Database;
}

let database: Database.Database | null = null;

function getWorkerAwareSqlitePath(): string {
  let sqlitePath = config.SQLITE_PATH || './test.db';
  
  // In test environment, use worker-specific database if Jest worker ID is available
  if (process.env.NODE_ENV === 'test' && process.env.JEST_WORKER_ID) {
    const workerId = process.env.JEST_WORKER_ID;
    const ext = path.extname(sqlitePath);
    const name = path.basename(sqlitePath, ext);
    const dir = path.dirname(sqlitePath);
    sqlitePath = path.join(dir, `${name}_worker_${workerId}${ext}`);
  }
  
  return path.resolve(sqlitePath);
}

export function createSqliteDatabaseService(): SqliteDatabaseService {
  if (!database) {
    const dbPath = getWorkerAwareSqlitePath();
    
    // Ensure directory exists
    const dbDir = path.dirname(dbPath);
    if (!fs.existsSync(dbDir)) {
      fs.mkdirSync(dbDir, { recursive: true });
    }
    
    database = new Database(dbPath, {
      verbose: process.env.NODE_ENV !== 'test' ? console.log : undefined,
      fileMustExist: false,
    });
    
    // Configure SQLite for better performance and compatibility
    database.pragma('journal_mode = WAL');
    database.pragma('synchronous = NORMAL');
    database.pragma('cache_size = 1000');
    database.pragma('foreign_keys = ON');
    database.pragma('temp_store = MEMORY');
    
    // Log database connection (SQLite doesn't have events like PostgreSQL)
    if (process.env.NODE_ENV !== 'test') {
      console.debug(`SQLite database opened: ${dbPath}`);
    }
  }
  
  return {
    async query<T = any>(text: string, params: any[] = []): Promise<SqliteQueryResult<T>> {
      if (!database) {
        throw new Error('SQLite database not initialized');
      }
      
      const start = Date.now();
      
      try {
        // Convert PostgreSQL-style parameters ($1, $2) to SQLite-style (?, ?)
        const sqliteQuery = text.replace(/\$\d+/g, '?');
        
        let result: any;
        const isSelect = sqliteQuery.trim().toLowerCase().startsWith('select');
        
        if (isSelect) {
          const stmt = database.prepare(sqliteQuery);
          const rows = stmt.all(params) as T[];
          result = {
            rows,
            rowCount: rows.length,
          };
        } else {
          const stmt = database.prepare(sqliteQuery);
          const info = stmt.run(params);
          result = {
            rows: [],
            rowCount: info.changes,
          };
        }
        
        const duration = Date.now() - start;
        
        if (process.env.NODE_ENV !== 'test') {
          console.debug('Executed SQLite query', {
            text: sqliteQuery.slice(0, 100),
            duration,
            rows: result.rowCount,
          });
        }
        
        return result;
      } catch (error) {
        const duration = Date.now() - start;
        console.error('SQLite query error', {
          text: text.slice(0, 100),
          duration,
          error: error instanceof Error ? error.message : error,
        });
        throw error;
      }
    },
    
    async transaction<T>(callback: (client: DatabaseClient) => Promise<T>): Promise<T> {
      if (!database) {
        throw new Error('SQLite database not initialized');
      }
      
      // Create a wrapper that provides DatabaseClient interface
      const client: DatabaseClient = {
        query: async (text: string, params?: any[]) => {
          return this.query(text, params);
        }
      };
      
      // SQLite transactions with explicit BEGIN/COMMIT/ROLLBACK
      try {
        // Start transaction
        await this.query('BEGIN');
        const result = await callback(client);
        // Commit transaction
        await this.query('COMMIT');
        return result;
      } catch (error) {
        // Rollback on error
        await this.query('ROLLBACK');
        throw error;
      }
    },
    
    async healthCheck(): Promise<boolean> {
      try {
        const result = await this.query('SELECT 1 as health_check');
        return result.rows.length === 1 && result.rows[0].health_check === 1;
      } catch (error) {
        console.error('SQLite health check failed:', error);
        return false;
      }
    },
    
    async close(): Promise<void> {
      if (database) {
        database.close();
        database = null;
        if (process.env.NODE_ENV !== 'test') {
          console.info('SQLite database closed');
        }
      }
    },
    
    getDatabase(): Database.Database {
      if (!database) {
        throw new Error('SQLite database not initialized');
      }
      return database;
    },
  };
}

// Global SQLite database instance
export const sqliteDb = createSqliteDatabaseService();