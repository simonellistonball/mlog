const { exec } = require('child_process');
const { promisify } = require('util');
const fs = require('fs');
const path = require('path');
const execAsync = promisify(exec);

// Load test environment variables
require('dotenv').config({ 
  path: require('path').resolve(__dirname, '../.env.test'),
  override: true
});

/**
 * Extract database configuration from DATABASE_URL or fallback to individual env vars
 */
function getDatabaseConfig() {
  if (process.env.DATABASE_URL) {
    try {
      const dbUrl = new URL(process.env.DATABASE_URL);
      return {
        baseDbName: dbUrl.pathname.slice(1) || 'mlog_test',
        dbUser: dbUrl.username || 'mlog_user',
        dbPassword: dbUrl.password || 'mlog_password',
        dbHost: dbUrl.hostname || 'localhost',
        dbPort: dbUrl.port || '5432',
      };
    } catch (error) {
      console.warn(
        '⚠️  Failed to parse DATABASE_URL, falling back to individual env vars:',
        error.message
      );
    }
  }

  // Fallback to individual env vars
  return {
    baseDbName: process.env.TEST_DB_NAME || 'mlog_test',
    dbUser: process.env.TEST_DB_USER || 'mlog_user',
    dbPassword: process.env.TEST_DB_PASSWORD || 'mlog_password',
    dbHost: process.env.TEST_DB_HOST || 'localhost',
    dbPort: process.env.TEST_DB_PORT || '5432',
  };
}

/**
 * Setup a single worker database (PostgreSQL)
 */
async function setupWorkerDatabase(workerId, dbConfig) {
  const { baseDbName, dbUser, dbPassword, dbHost, dbPort } = dbConfig;
  const workerDbName = `${baseDbName}_worker_${workerId}`;

  try {
    // Drop existing worker database if it exists
    await execAsync(
      `dropdb -h ${dbHost} -p ${dbPort} -U ${dbUser} --if-exists ${workerDbName}`,
      { env: { ...process.env, PGPASSWORD: dbPassword } }
    );

    // Create worker database
    await execAsync(
      `createdb -h ${dbHost} -p ${dbPort} -U ${dbUser} -O ${dbUser} ${workerDbName}`,
      { env: { ...process.env, PGPASSWORD: dbPassword } }
    );

    // Run migrations on worker database
    const migrationCmd = `NODE_ENV=test DATABASE_URL=postgresql://${dbUser}:${dbPassword}@${dbHost}:${dbPort}/${workerDbName} npm run migrate:up`;
    const { stdout, stderr } = await execAsync(migrationCmd, {
      cwd: __dirname + '/..', // Adjust path to your project root
    });

    console.log(`✅ Created worker database: ${workerDbName}`);
  } catch (error) {
    console.warn(
      `⚠️  Failed to setup worker database ${workerDbName}:`,
      error.message
    );
    // Continue with other workers even if one fails
  }
}

/**
 * Setup a single worker database (SQLite)
 */
async function setupSqliteWorkerDatabase(workerId, sqlitePath) {
  try {
    const ext = path.extname(sqlitePath);
    const name = path.basename(sqlitePath, ext);
    const dir = path.dirname(sqlitePath);
    const workerDbPath = path.join(dir, `${name}_worker_${workerId}${ext}`);
    
    // Remove existing worker database if it exists
    if (fs.existsSync(workerDbPath)) {
      fs.unlinkSync(workerDbPath);
    }
    
    // Ensure directory exists
    const dbDir = path.dirname(workerDbPath);
    if (!fs.existsSync(dbDir)) {
      fs.mkdirSync(dbDir, { recursive: true });
    }
    
    // Run migrations on worker database
    const migrationCmd = `NODE_ENV=test DB_TYPE=sqlite SQLITE_PATH=${workerDbPath} npm run migrate:up`;
    const { stdout, stderr } = await execAsync(migrationCmd, {
      cwd: __dirname + '/..', // Adjust path to your project root
    });

    console.log(`✅ Created SQLite worker database: ${workerDbPath}`);
  } catch (error) {
    console.warn(
      `⚠️  Failed to setup SQLite worker database for worker ${workerId}:`,
      error.message
    );
    // Continue with other workers even if one fails
  }
}

/**
 * Global setup for Jest parallel execution
 * Creates isolated databases for each worker
 */
module.exports = async () => {
  console.log('🚀 Setting up parallel test environment...');

  const maxWorkers =
    process.env.JEST_MAX_WORKERS ||
    Math.max(Math.floor(require('os').cpus().length / 2), 1);
  console.log(`Using ${maxWorkers} worker(s) for parallel tests`);

  // Determine database type from environment
  const dbType = process.env.DB_TYPE || 'sqlite'; // Default to SQLite for tests
  console.log(`Using database type: ${dbType}`);

  try {
    // Create worker databases sequentially to avoid migration lock conflicts
    const workerIds = Array.from({ length: maxWorkers }, (_, i) => i + 1);

    if (dbType === 'sqlite') {
      const sqlitePath = process.env.SQLITE_PATH || './test.db';
      
      for (const workerId of workerIds) {
        await setupSqliteWorkerDatabase(workerId, sqlitePath);
      }
      
      // Store configuration for workers
      global.__TEST_CONFIG__ = {
        maxWorkers,
        dbType,
        sqlitePath,
      };
    } else {
      const dbConfig = getDatabaseConfig();
      
      for (const workerId of workerIds) {
        await setupWorkerDatabase(workerId, dbConfig);
      }
      
      // Store configuration for workers
      global.__TEST_CONFIG__ = {
        maxWorkers,
        dbType,
        ...dbConfig,
      };
    }

    console.log('✅ Global setup completed successfully');
  } catch (error) {
    console.error('❌ Global setup failed:', error);
    throw error;
  }
};
