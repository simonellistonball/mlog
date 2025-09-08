const { exec } = require('child_process');
const { promisify } = require('util');
const fs = require('fs');
const path = require('path');
const execAsync = promisify(exec);

/**
 * Global teardown for Jest parallel execution
 * Cleans up isolated worker databases
 */
module.exports = async () => {
  console.log('🧹 Cleaning up parallel test environment...');
  
  const config = global.__TEST_CONFIG__;
  if (!config) {
    console.log('No test configuration found, skipping cleanup');
    return;
  }
  
  const { maxWorkers, dbType } = config;
  
  try {
    if (dbType === 'sqlite') {
      // Clean up SQLite worker databases
      const { sqlitePath } = config;
      const ext = path.extname(sqlitePath);
      const name = path.basename(sqlitePath, ext);
      const dir = path.dirname(sqlitePath);
      
      for (let workerId = 1; workerId <= maxWorkers; workerId++) {
        const workerDbPath = path.join(dir, `${name}_worker_${workerId}${ext}`);
        
        try {
          if (fs.existsSync(workerDbPath)) {
            fs.unlinkSync(workerDbPath);
            console.log(`✅ Cleaned up SQLite worker database: ${workerDbPath}`);
          }
          
          // Also remove any associated WAL and SHM files
          const walPath = `${workerDbPath}-wal`;
          const shmPath = `${workerDbPath}-shm`;
          
          if (fs.existsSync(walPath)) {
            fs.unlinkSync(walPath);
          }
          if (fs.existsSync(shmPath)) {
            fs.unlinkSync(shmPath);
          }
        } catch (error) {
          console.warn(`⚠️  Failed to cleanup SQLite worker database ${workerDbPath}:`, error.message);
          // Continue with other workers even if one fails
        }
      }
    } else {
      // Clean up PostgreSQL worker databases
      const { baseDbName, dbUser, dbPassword, dbHost, dbPort } = config;
      
      for (let workerId = 1; workerId <= maxWorkers; workerId++) {
        const workerDbName = `${baseDbName}_worker_${workerId}`;
        
        try {
          // Drop worker database
          await execAsync(`dropdb -h ${dbHost} -p ${dbPort} -U ${dbUser} --if-exists ${workerDbName}`, {
            env: { ...process.env, PGPASSWORD: dbPassword }
          });
          
          console.log(`✅ Cleaned up PostgreSQL worker database: ${workerDbName}`);
        } catch (error) {
          console.warn(`⚠️  Failed to cleanup PostgreSQL worker database ${workerDbName}:`, error.message);
          // Continue with other workers even if one fails
        }
      }
    }
    
    console.log('✅ Global teardown completed successfully');
    
  } catch (error) {
    console.error('❌ Global teardown failed:', error);
    // Don't throw in teardown to avoid masking test failures
  }
};