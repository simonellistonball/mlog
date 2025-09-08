import { spawn } from 'child_process';
import { config } from '../config';
import { SqliteMigrationService, sqliteMigrationService } from './sqlite-migration';

/**
 * Migration service for managing database schema changes
 */

export interface MigrationResult {
  success: boolean;
  output: string;
  error?: string;
}

export interface MigrationStatus {
  id: string;
  name: string;
  filename: string;
  run_on?: Date;
}

export class MigrationService {
  private sqliteService?: SqliteMigrationService;

  constructor() {
    if (config.DB_TYPE === 'sqlite') {
      this.sqliteService = new SqliteMigrationService();
    }
  }

  private getDatabaseUrl(): string {
    // Prefer environment variable (allows override for test workers) over config
    return process.env.DATABASE_URL || config.DATABASE_URL!;
  }

  /**
   * Run all pending migrations
   */
  async up(): Promise<MigrationResult> {
    if (config.DB_TYPE === 'sqlite' && this.sqliteService) {
      return this.sqliteService.up();
    }
    return this.runMigrationCommand(['up']);
  }

  /**
   * Run down migrations (rollback)
   */
  async down(count = 1): Promise<MigrationResult> {
    if (config.DB_TYPE === 'sqlite' && this.sqliteService) {
      return this.sqliteService.down(count);
    }
    return this.runMigrationCommand(['down', count.toString()]);
  }

  /**
   * Get migration status
   */
  async status(): Promise<{
    success: boolean;
    migrations: MigrationStatus[];
    error?: string;
  }> {
    if (config.DB_TYPE === 'sqlite' && this.sqliteService) {
      return this.sqliteService.status();
    }

    const result = await this.runMigrationCommand(['status', '--json']);

    if (!result.success) {
      return { success: false, migrations: [], error: result.error };
    }

    try {
      const migrations = JSON.parse(result.output);
      return { success: true, migrations };
    } catch (error) {
      return {
        success: false,
        migrations: [],
        error: `Failed to parse migration status: ${error}`,
      };
    }
  }

  /**
   * Create a new migration file
   */
  async create(name: string): Promise<MigrationResult> {
    return this.runMigrationCommand(['create', name]);
  }

  /**
   * Reset database (dangerous - only for development)
   */
  async reset(): Promise<MigrationResult> {
    if (config.NODE_ENV === 'production') {
      return {
        success: false,
        output: '',
        error: 'Database reset is not allowed in production',
      };
    }

    if (config.DB_TYPE === 'sqlite' && this.sqliteService) {
      return this.sqliteService.reset();
    }

    // Drop and recreate database with permissions
    const dropResult = await this.dropAndRecreateDatabase();
    if (!dropResult.success) {
      return dropResult;
    }

    // Then run up all migrations
    return this.up();
  }

  /**
   * Drop and recreate database with permissions
   */
  private async dropAndRecreateDatabase(): Promise<MigrationResult> {
    const databaseUrl = this.getDatabaseUrl();
    let dbUrl: URL;
    
    try {
      dbUrl = new URL(databaseUrl);
    } catch (error) {
      return {
        success: false,
        output: '',
        error: `Invalid DATABASE_URL format: ${error}`,
      };
    }

    const dbName = dbUrl.pathname.slice(1); // Remove leading slash
    const username = dbUrl.username;
    const password = dbUrl.password;
    const host = dbUrl.hostname;
    const port = dbUrl.port || '5432';

    // Create connection URL to postgres database (for admin operations)
    const adminUrl = `postgresql://${username}:${password}@${host}:${port}/postgres`;

    try {
      // Terminate all connections to the database before dropping
      const terminateQuery = `
        SELECT pg_terminate_backend(pid)
        FROM pg_stat_activity
        WHERE datname = '${dbName}' AND pid <> pg_backend_pid()
      `;
      const terminateResult = await this.runPsqlCommand(adminUrl, terminateQuery);
      if (!terminateResult.success) {
        return {
          success: false,
          output: terminateResult.output,
          error: `Failed to terminate connections: ${terminateResult.error}`,
        };
      }

      // Drop the database if it exists
      const dropResult = await this.runPsqlCommand(adminUrl, `DROP DATABASE IF EXISTS "${dbName}"`);
      if (!dropResult.success) {
        return {
          success: false,
          output: dropResult.output,
          error: `Failed to drop database: ${dropResult.error}`,
        };
      }

      // Create the database
      const createResult = await this.runPsqlCommand(adminUrl, `CREATE DATABASE "${dbName}"`);
      if (!createResult.success) {
        return {
          success: false,
          output: createResult.output,
          error: `Failed to create database: ${createResult.error}`,
        };
      }

      // Grant permissions to the user on the database
      const grantResult = await this.runPsqlCommand(adminUrl, `GRANT ALL PRIVILEGES ON DATABASE "${dbName}" TO "${username}"`);
      if (!grantResult.success) {
        return {
          success: false,
          output: grantResult.output,
          error: `Failed to grant permissions: ${grantResult.error}`,
        };
      }

      return {
        success: true,
        output: `Database ${dbName} dropped and recreated successfully with permissions for ${username}`,
      };
    } catch (error) {
      return {
        success: false,
        output: '',
        error: `Database recreation failed: ${error}`,
      };
    }
  }

  /**
   * Run migrations automatically on startup
   */
  async runStartupMigrations(): Promise<void> {
    if (config.DB_TYPE === 'sqlite' && this.sqliteService) {
      return this.sqliteService.runStartupMigrations();
    }

    console.info('Checking for pending migrations...');

    console.info('Running pending migrations...');
    const result = await this.up();

    if (!result.success) {
      throw new Error(`Migration failed: ${result.error || result.output}`);
    }

    console.info('Migrations completed successfully');
  }

  /**
   * Run a PostgreSQL command using psql
   */
  private async runPsqlCommand(connectionUrl: string, command: string): Promise<MigrationResult> {
    return new Promise(resolve => {
      const child = spawn('psql', [connectionUrl, '-c', command], {
        cwd: process.cwd(),
        stdio: ['pipe', 'pipe', 'pipe'],
      });

      let stdout = '';
      let stderr = '';

      child.stdout.on('data', data => {
        stdout += data.toString();
      });

      child.stderr.on('data', data => {
        stderr += data.toString();
      });

      child.on('close', code => {
        const success = code === 0;
        const output = stdout.trim();
        const error = stderr.trim();

        resolve({
          success,
          output: success ? output : `Exit code: ${code}\n${output}`,
          error: error || undefined,
        });
      });

      child.on('error', error => {
        resolve({
          success: false,
          output: '',
          error: `Failed to spawn psql process: ${error.message}`,
        });
      });
    });
  }

  /**
   * Run a migration command and capture output
   */
  private async runMigrationCommand(args: string[]): Promise<MigrationResult> {
    return new Promise(resolve => {
      const env = {
        ...process.env,
        DATABASE_URL: this.getDatabaseUrl(),
      };

      const child = spawn('node-pg-migrate', args, {
        cwd: process.cwd(),
        env,
        stdio: ['pipe', 'pipe', 'pipe'],
      });

      let stdout = '';
      let stderr = '';

      child.stdout.on('data', data => {
        stdout += data.toString();
      });

      child.stderr.on('data', data => {
        stderr += data.toString();
      });

      child.on('close', code => {
        const success = code === 0;
        const output = stdout.trim();
        const error = stderr.trim();

        resolve({
          success,
          output: success ? output : `Exit code: ${code}\n${output}`,
          error: error || undefined,
        });
      });

      child.on('error', error => {
        resolve({
          success: false,
          output: '',
          error: `Failed to spawn migration process: ${error.message}`,
        });
      });
    });
  }
}

// Global migration service instance
export const migrationService = new MigrationService();
