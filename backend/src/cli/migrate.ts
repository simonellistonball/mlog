#!/usr/bin/env node

/**
 * Migration CLI utility for mLog
 * Usage: npm run migrate -- <command> [args]
 */

import dotenv from 'dotenv';
import path from 'path';

// Load appropriate env file based on NODE_ENV BEFORE any other imports
// Preserve worker-specific DATABASE_URL if already set
const existingDatabaseUrl = process.env.DATABASE_URL;

if (process.env.NODE_ENV === 'test') {
  const envPath = path.resolve(__dirname, '../../.env.test');
  dotenv.config({ path: envPath, override: true });
} else {
  dotenv.config();
}

// Restore worker-specific DATABASE_URL if it was previously set
if (existingDatabaseUrl) {
  process.env.DATABASE_URL = existingDatabaseUrl;
}

// Import after env is loaded
const { migrationService } = require('../services/migration');

async function main() {
  const args = process.argv.slice(2);
  const command = args[0];

  try {
    switch (command) {
      case 'up':
        console.log('Running migrations...');
        const upResult = await migrationService.up();
        console.log(upResult.output);
        if (!upResult.success) {
          console.error('Migration failed:', upResult.error);
          process.exit(1);
        }
        console.log('✅ Migrations completed successfully');
        break;

      case 'down':
        const count = parseInt(args[1]) || 1;
        console.log(`Rolling back ${count} migration(s)...`);
        const downResult = await migrationService.down(count);
        console.log(downResult.output);
        if (!downResult.success) {
          console.error('Rollback failed:', downResult.error);
          process.exit(1);
        }
        console.log('✅ Rollback completed successfully');
        break;

      case 'create':
        const name = args[1];
        if (!name) {
          console.error('Migration name is required');
          console.log('Usage: npm run migrate -- create <migration-name>');
          process.exit(1);
        }

        console.log(`Creating migration: ${name}`);
        const createResult = await migrationService.create(name);
        console.log(createResult.output);
        if (!createResult.success) {
          console.error('Failed to create migration:', createResult.error);
          process.exit(1);
        }
        console.log('✅ Migration file created successfully');
        break;

      case 'reset':
        if (process.env.NODE_ENV === 'production') {
          console.error('❌ Database reset is not allowed in production');
          process.exit(1);
        }

        console.log('⚠️  Resetting database (this will destroy all data)...');
        const resetResult = await migrationService.reset();
        console.log(resetResult.output);
        if (!resetResult.success) {
          console.error('Reset failed:', resetResult.error);
          process.exit(1);
        }
        console.log('✅ Database reset completed successfully');
        break;

      case 'check':
        console.log('Checking for pending migrations...');
        const hasPending = await migrationService.hasPendingMigrations();
        if (hasPending) {
          console.log('⚠️  Pending migrations found');
          process.exit(1);
        } else {
          console.log('✅ No pending migrations');
        }
        break;

      default:
        console.log('mLog Migration CLI');
        console.log('==================');
        console.log('');
        console.log('Available commands:');
        console.log('  up              - Run all pending migrations');
        console.log('  down [count]    - Rollback migrations (default: 1)');
        console.log('  status          - Show migration status');
        console.log('  create <name>   - Create a new migration file');
        console.log('  reset           - Reset database (development only)');
        console.log(
          '  check           - Check for pending migrations (exits 1 if found)'
        );
        console.log('');
        console.log('Examples:');
        console.log('  npm run migrate -- up');
        console.log('  npm run migrate -- down 2');
        console.log('  npm run migrate -- create add-user-preferences');
        console.log('  npm run migrate -- status');

        if (command && command !== 'help') {
          console.error(`\n❌ Unknown command: ${command}`);
          process.exit(1);
        }
        break;
    }
  } catch (error) {
    console.error(
      '❌ Migration error:',
      error instanceof Error ? error.message : error
    );
    process.exit(1);
  }
}

// Run if called directly
if (require.main === module) {
  main();
}
