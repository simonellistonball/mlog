import { config } from '../../src/config';

/**
 * Decorator function to mark tests that require PostgreSQL
 * Tests will be skipped if running with SQLite
 */
export function requiresPostgres(target: any, propertyKey: string, descriptor: PropertyDescriptor) {
  const originalMethod = descriptor.value;
  
  descriptor.value = function (...args: any[]) {
    if (config.DB_TYPE !== 'postgres') {
      console.log(`Skipping test "${propertyKey}" - requires PostgreSQL but running with ${config.DB_TYPE}`);
      return;
    }
    return originalMethod.apply(this, args);
  };
  
  return descriptor;
}

/**
 * Jest wrapper for PostgreSQL-only tests
 * Usage: testRequiresPostgres('test name', () => { ... })
 */
export function testRequiresPostgres(name: string, testFn: () => void | Promise<void>) {
  if (config.DB_TYPE !== 'postgres') {
    test.skip(`${name} (requires PostgreSQL)`, testFn);
  } else {
    test(name, testFn);
  }
}

/**
 * Jest describe wrapper for PostgreSQL-only test suites
 * Usage: describeRequiresPostgres('test suite', () => { ... })
 */
export function describeRequiresPostgres(name: string, testFn: () => void) {
  if (config.DB_TYPE !== 'postgres') {
    describe.skip(`${name} (requires PostgreSQL)`, testFn);
  } else {
    describe(name, testFn);
  }
}

/**
 * Check if current test environment is using PostgreSQL
 */
export function isUsingPostgres(): boolean {
  return config.DB_TYPE === 'postgres';
}

/**
 * Check if current test environment is using SQLite
 */
export function isUsingSqlite(): boolean {
  return config.DB_TYPE === 'sqlite';
}

/**
 * Switch database type for a specific test (use with caution)
 * Note: This doesn't actually change the database connection,
 * it only changes the config value temporarily
 */
export async function withDatabaseType<T>(
  dbType: 'postgres' | 'sqlite',
  testFn: () => Promise<T>
): Promise<T> {
  const originalDbType = config.DB_TYPE;
  
  try {
    // @ts-ignore - Temporarily override readonly property
    config.DB_TYPE = dbType;
    return await testFn();
  } finally {
    // @ts-ignore - Restore original value
    config.DB_TYPE = originalDbType;
  }
}

/**
 * Skip test if not using specified database type
 */
export function skipUnless(dbType: 'postgres' | 'sqlite', message?: string) {
  if (config.DB_TYPE !== dbType) {
    const skipMessage = message || `Test requires ${dbType} but running with ${config.DB_TYPE}`;
    return test.skip(skipMessage, () => {});
  }
}

/**
 * Get database-specific test timeout
 * SQLite tests typically run faster than PostgreSQL
 */
export function getDatabaseTimeout(): number {
  return config.DB_TYPE === 'sqlite' ? 5000 : 10000; // 5s for SQLite, 10s for PostgreSQL
}

/**
 * Example usage in tests:
 * 
 * import { testRequiresPostgres, describeRequiresPostgres, isUsingPostgres } from '../helpers/postgres-test-utils';
 * 
 * describe('User Service', () => {
 *   test('basic functionality works with any database', async () => {
 *     // This test runs with both SQLite and PostgreSQL
 *   });
 * 
 *   testRequiresPostgres('advanced PostgreSQL features', async () => {
 *     // This test only runs with PostgreSQL
 *   });
 * 
 *   describeRequiresPostgres('PostgreSQL-specific features', () => {
 *     test('array operations', async () => {
 *       // PostgreSQL array operations
 *     });
 * 
 *     test('JSON operations', async () => {
 *       // PostgreSQL JSON operations
 *     });
 *   });
 * 
 *   if (isUsingPostgres()) {
 *     test('conditional PostgreSQL test', async () => {
 *       // Alternative approach
 *     });
 *   }
 * });
 */