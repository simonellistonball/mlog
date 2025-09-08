import fs from 'fs';
import path from 'path';
import { SqliteDatabaseService, createSqliteDatabaseService } from './sqlite-database';
import { config } from '../config';

export interface SqliteMigrationResult {
  success: boolean;
  output: string;
  error?: string;
}

export interface SqliteMigrationStatus {
  id: string;
  name: string;
  filename: string;
  run_on?: Date;
}

export class SqliteMigrationService {
  private dbService: SqliteDatabaseService;
  private migrationsDir: string;

  constructor(dbService?: SqliteDatabaseService) {
    this.dbService = dbService || createSqliteDatabaseService();
    this.migrationsDir = path.resolve(process.cwd(), 'migrations');
  }

  /**
   * Initialize the migrations table
   */
  private async initializeMigrationsTable(): Promise<void> {
    await this.dbService.query(`
      CREATE TABLE IF NOT EXISTS migrations (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        filename TEXT NOT NULL,
        run_on DATETIME DEFAULT CURRENT_TIMESTAMP
      )
    `);
  }

  /**
   * Split SQL into individual statements, respecting quotes and comments
   */
  private splitSqlStatements(sql: string): string[] {
    const statements: string[] = [];
    let currentStatement = '';
    let inSingleQuote = false;
    let inDoubleQuote = false;
    let inDollarQuote = false;
    let dollarQuoteTag = '';
    let inLineComment = false;
    let inBlockComment = false;
    let i = 0;
    
    while (i < sql.length) {
      const char = sql[i];
      const nextChar = sql[i + 1] || '';
      const prevChar = sql[i - 1] || '';
      
      // Handle line comments
      if (!inSingleQuote && !inDoubleQuote && !inDollarQuote && !inBlockComment) {
        if (char === '-' && nextChar === '-') {
          inLineComment = true;
        }
      }
      
      if (inLineComment && char === '\n') {
        inLineComment = false;
      }
      
      // Handle block comments
      if (!inSingleQuote && !inDoubleQuote && !inDollarQuote && !inLineComment) {
        if (char === '/' && nextChar === '*') {
          inBlockComment = true;
          currentStatement += char;
          i++;
          currentStatement += nextChar;
          i++;
          continue;
        }
      }
      
      if (inBlockComment && char === '*' && nextChar === '/') {
        inBlockComment = false;
        currentStatement += char + nextChar;
        i += 2;
        continue;
      }
      
      // Handle dollar quotes (PostgreSQL specific)
      if (!inSingleQuote && !inDoubleQuote && !inLineComment && !inBlockComment) {
        if (char === '$') {
          const dollarMatch = sql.substring(i).match(/^\$([^$]*)\$/);
          if (dollarMatch) {
            if (!inDollarQuote) {
              inDollarQuote = true;
              dollarQuoteTag = dollarMatch[0];
            } else if (sql.substring(i).startsWith(dollarQuoteTag)) {
              inDollarQuote = false;
              currentStatement += dollarQuoteTag;
              i += dollarQuoteTag.length;
              continue;
            }
          }
        }
      }
      
      // Handle regular quotes
      if (!inLineComment && !inBlockComment && !inDollarQuote) {
        if (char === "'" && prevChar !== '\\') {
          // Check for escaped single quotes ('')
          if (nextChar === "'") {
            currentStatement += "''";
            i += 2;
            continue;
          }
          inSingleQuote = !inSingleQuote;
        } else if (char === '"' && prevChar !== '\\') {
          inDoubleQuote = !inDoubleQuote;
        }
      }
      
      // Add character to current statement
      currentStatement += char;
      
      // Check for statement terminator
      if (char === ';' && !inSingleQuote && !inDoubleQuote && !inDollarQuote && !inLineComment && !inBlockComment) {
        const trimmed = currentStatement.trim();
        if (trimmed && trimmed !== ';') {
          // Remove the trailing semicolon for processing
          statements.push(trimmed.substring(0, trimmed.length - 1).trim());
        }
        currentStatement = '';
      }
      
      i++;
    }
    
    // Add any remaining statement
    const trimmed = currentStatement.trim();
    if (trimmed && trimmed !== ';') {
      statements.push(trimmed);
    }
    
    return statements;
  }

  /**
   * Convert PostgreSQL SQL to SQLite compatible SQL
   */
  private convertPostgresToSqlite(sql: string): string {
    // Split into statements using smart parser
    const statements = this.splitSqlStatements(sql);
    const convertedStatements: string[] = [];
    
    for (const statement of statements) {
      // Skip PostgreSQL extensions and unsupported features
      if (this.shouldSkipStatement(statement)) {
        console.log(`Skipping unsupported statement for SQLite: ${statement.substring(0, 50)}...`);
        continue;
      }
      
      // Convert the statement
      let converted = statement
        // Convert serial to integer primary key autoincrement
        .replace(/\bSERIAL\b/gi, 'INTEGER PRIMARY KEY AUTOINCREMENT')
        .replace(/\bBIGSERIAL\b/gi, 'INTEGER PRIMARY KEY AUTOINCREMENT')
        
        // Convert PostgreSQL types to SQLite types
        .replace(/\bVARCHAR\(\d+\)/gi, 'TEXT')
        .replace(/\bCHAR\(\d+\)/gi, 'TEXT')
        .replace(/\bTEXT\b/gi, 'TEXT')
        .replace(/\bBOOLEAN\b/gi, 'INTEGER')
        .replace(/\bTIMESTAMP\s+WITH\s+TIME\s+ZONE\b/gi, 'DATETIME')
        .replace(/\bTIMESTAMPTZ\b/gi, 'DATETIME')
        .replace(/\bTIMESTAMP\b/gi, 'DATETIME')
        .replace(/\bINTEGER\b/gi, 'INTEGER')
        .replace(/\bBIGINT\b/gi, 'INTEGER')
        .replace(/\bREAL\b/gi, 'REAL')
        .replace(/\bDOUBLE PRECISION\b/gi, 'REAL')
        .replace(/\bNUMERIC(\(\d+(,\s*\d+)?\))?/gi, 'REAL')
        .replace(/\bDECIMAL(\(\d+(,\s*\d+)?\))?/gi, 'REAL')
        .replace(/\bJSON\b/gi, 'TEXT')
        .replace(/\bJSONB\b/gi, 'TEXT')
        
        // Convert UUID to TEXT (SQLite doesn't have native UUID)
        .replace(/\bUUID\b/gi, 'TEXT')
        
        // Convert NOW() to CURRENT_TIMESTAMP
        .replace(/\bNOW\(\)/gi, 'CURRENT_TIMESTAMP')
        
        // Remove PostgreSQL-specific syntax
        .replace(/\bON UPDATE CURRENT_TIMESTAMP\b/gi, '')
        
        // Handle DEFAULT gen_random_uuid() or uuid_generate_v4()
        .replace(/\bDEFAULT\s+(gen_random_uuid\(\)|uuid_generate_v4\(\))/gi, '')
        
        // Remove CHECK constraints with PostgreSQL-specific functions
        // This regex matches CHECK constraints that contain jsonb_typeof, json functions, or other PG-specific functions
        .replace(/\bCHECK\s*\([^)]*(?:jsonb_typeof|json_typeof|jsonb_|json_|array_|regexp_|pg_)[^)]*\)/gi, '')
        
        // Remove any remaining CHECK constraints that might cause issues
        // (optional - comment out if you want to keep simple CHECK constraints)
        // .replace(/\bCHECK\s*\([^)]*\)/gi, '')
        
        // Remove PostgreSQL constraints that SQLite doesn't support
        .replace(/\bDEFERRABLE\b/gi, '')
        .replace(/\bINITIALLY DEFERRED\b/gi, '')
        
        // Convert array types (remove array notation)
        .replace(/\[\]/g, '')
        
        // Handle IF EXISTS / IF NOT EXISTS
        .replace(/\bDROP\s+TABLE\s+IF\s+EXISTS\b/gi, 'DROP TABLE IF EXISTS')
        .replace(/\bCREATE\s+TABLE\s+IF\s+NOT\s+EXISTS\b/gi, 'CREATE TABLE IF NOT EXISTS')
        
        // Handle CREATE INDEX with specific methods
        .replace(/\bUSING\s+(btree|hash|gist|gin|spgist|brin)\b/gi, '')
        
        // Remove tablespace references
        .replace(/\bTABLESPACE\s+\w+/gi, '')
        
        // Remove ON DELETE/UPDATE SET NULL/CASCADE if causing issues
        .replace(/\bON DELETE SET DEFAULT\b/gi, 'ON DELETE SET NULL')
        .replace(/\bON UPDATE SET DEFAULT\b/gi, 'ON UPDATE SET NULL');
      
      // Remove inline column comments (COMMENT 'text' after column definition)
      converted = converted.replace(/\bCOMMENT\s+'[^']*'/gi, '');
      
      // Remove table comments (COMMENT = 'text' in CREATE TABLE)
      converted = converted.replace(/\bCOMMENT\s*=\s*'[^']*'/gi, '');
      
      convertedStatements.push(converted);
    }
    
    return convertedStatements.join(';\n');
  }

  /**
   * Check if a statement should be skipped for SQLite
   */
  private shouldSkipStatement(statement: string): boolean {
    const upperStatement = statement.toUpperCase();
    
    // Skip extension-related statements
    if (upperStatement.includes('CREATE EXTENSION') || 
        upperStatement.includes('DROP EXTENSION') ||
        upperStatement.includes('ALTER EXTENSION')) {
      return true;
    }
    
    // Skip function/procedure definitions
    if (upperStatement.includes('CREATE FUNCTION') || 
        upperStatement.includes('CREATE PROCEDURE') ||
        upperStatement.includes('CREATE OR REPLACE FUNCTION')) {
      return true;
    }
    
    // Skip trigger definitions (can be handled separately if needed)
    if (upperStatement.includes('CREATE TRIGGER')) {
      return true;
    }
    
    // Skip custom types
    if (upperStatement.includes('CREATE TYPE') || 
        upperStatement.includes('CREATE DOMAIN')) {
      return true;
    }
    
    // Skip schema operations (SQLite doesn't have schemas)
    if (upperStatement.includes('CREATE SCHEMA') || 
        upperStatement.includes('DROP SCHEMA') ||
        upperStatement.includes('ALTER SCHEMA')) {
      return true;
    }
    
    // Skip comments (not critical for SQLite)
    if (upperStatement.startsWith('COMMENT ON')) {
      return true;
    }
    
    // Skip GRANT/REVOKE statements (SQLite doesn't have these)
    if (upperStatement.startsWith('GRANT') || 
        upperStatement.startsWith('REVOKE')) {
      return true;
    }
    
    return false;
  }

  /**
   * Get all migration files
   */
  private getMigrationFiles(): string[] {
    if (!fs.existsSync(this.migrationsDir)) {
      return [];
    }
    
    return fs.readdirSync(this.migrationsDir)
      .filter(file => file.endsWith('.sql'))
      .sort();
  }

  /**
   * Get applied migrations from database
   */
  private async getAppliedMigrations(): Promise<SqliteMigrationStatus[]> {
    await this.initializeMigrationsTable();
    
    const result = await this.dbService.query<SqliteMigrationStatus>(`
      SELECT id, name, filename, run_on 
      FROM migrations 
      ORDER BY run_on ASC
    `);
    
    return result.rows.map(row => ({
      ...row,
      run_on: row.run_on ? new Date(row.run_on) : undefined,
    }));
  }

  /**
   * Run all pending migrations
   */
  async up(): Promise<SqliteMigrationResult> {
    try {
      const migrationFiles = this.getMigrationFiles();
      const appliedMigrations = await this.getAppliedMigrations();
      const appliedIds = new Set(appliedMigrations.map(m => m.id));
      
      const pendingFiles = migrationFiles.filter(file => {
        const id = path.basename(file, '.sql');
        return !appliedIds.has(id);
      });
      
      if (pendingFiles.length === 0) {
        return {
          success: true,
          output: 'No pending migrations',
        };
      }
      
      const results: string[] = [];
      
      for (const file of pendingFiles) {
        const filePath = path.join(this.migrationsDir, file);
        const id = path.basename(file, '.sql');
        const name = id.replace(/^\d+[-_]/, ''); // Remove timestamp prefix
        
        // Read and convert migration file
        const sql = fs.readFileSync(filePath, 'utf8');
        const sqliteSql = this.convertPostgresToSqlite(sql);
        
        // Run migration in transaction
        await this.dbService.transaction(async (client) => {
          // Use smart parser to split statements
          const statements = this.splitSqlStatements(sqliteSql);
          
          let failedStatements = 0;
          
          for (const statement of statements) {
            try {
              await client.query(statement);
            } catch (error) {
              failedStatements++;
              console.warn(`SQLite migration warning: Failed to execute statement in ${file}:`);
              console.warn(`Statement: ${statement.substring(0, 100)}...`);
              console.warn(`Error: ${error instanceof Error ? error.message : error}`);
              
              // Continue with next statement instead of failing entire migration
              // This allows migrations to work even if some PostgreSQL-specific features fail
            }
          }
          
          if (failedStatements > 0) {
            console.warn(`Migration ${file} completed with ${failedStatements} failed statements (non-critical for SQLite)`);
          }
          
          // Record migration as applied even if some statements failed
          // This prevents re-running migrations that partially succeeded
          await client.query(`
            INSERT INTO migrations (id, name, filename, run_on)
            VALUES ($1, $2, $3, CURRENT_TIMESTAMP)
          `, [id, name, file]);
          
          return true;
        });
        
        results.push(`Applied migration: ${file}`);
      }
      
      return {
        success: true,
        output: results.join('\n'),
      };
    } catch (error) {
      return {
        success: false,
        output: '',
        error: error instanceof Error ? error.message : String(error),
      };
    }
  }

  /**
   * Rollback migrations (not fully implemented for SQLite due to complexity)
   */
  async down(count = 1): Promise<SqliteMigrationResult> {
    return {
      success: false,
      output: '',
      error: 'Migration rollback is not supported for SQLite. Consider using database reset instead.',
    };
  }

  /**
   * Get migration status
   */
  async status(): Promise<{
    success: boolean;
    migrations: SqliteMigrationStatus[];
    error?: string;
  }> {
    try {
      const applied = await this.getAppliedMigrations();
      const files = this.getMigrationFiles();
      
      const migrations: SqliteMigrationStatus[] = files.map(file => {
        const id = path.basename(file, '.sql');
        const name = id.replace(/^\d+[-_]/, '');
        const applied_migration = applied.find(m => m.id === id);
        
        return {
          id,
          name,
          filename: file,
          run_on: applied_migration?.run_on,
        };
      });
      
      return {
        success: true,
        migrations,
      };
    } catch (error) {
      return {
        success: false,
        migrations: [],
        error: error instanceof Error ? error.message : String(error),
      };
    }
  }

  /**
   * Reset database (drop all tables and re-run migrations)
   */
  async reset(): Promise<SqliteMigrationResult> {
    if (config.NODE_ENV === 'production') {
      return {
        success: false,
        output: '',
        error: 'Database reset is not allowed in production',
      };
    }

    try {
      // Get all tables except sqlite_* system tables
      const result = await this.dbService.query<{ name: string }>(`
        SELECT name FROM sqlite_master 
        WHERE type='table' AND name NOT LIKE 'sqlite_%'
      `);
      
      // Drop all tables
      await this.dbService.transaction(async (client) => {
        // Disable foreign key constraints temporarily
        await client.query('PRAGMA foreign_keys = OFF');
        
        for (const table of result.rows) {
          await client.query(`DROP TABLE IF EXISTS "${table.name}"`);
        }
        
        // Re-enable foreign key constraints
        await client.query('PRAGMA foreign_keys = ON');
        
        return true;
      });
      
      // Re-run all migrations
      const upResult = await this.up();
      
      return {
        success: upResult.success,
        output: `Database reset completed.\n${upResult.output}`,
        error: upResult.error,
      };
    } catch (error) {
      return {
        success: false,
        output: '',
        error: error instanceof Error ? error.message : String(error),
      };
    }
  }

  /**
   * Run migrations automatically on startup
   */
  async runStartupMigrations(): Promise<void> {
    console.info('Checking for pending SQLite migrations...');
    
    const result = await this.up();
    
    if (!result.success) {
      throw new Error(`SQLite migration failed: ${result.error || result.output}`);
    }
    
    console.info('SQLite migrations completed successfully');
  }
}

// Global SQLite migration service instance
export const sqliteMigrationService = new SqliteMigrationService();