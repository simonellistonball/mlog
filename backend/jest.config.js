const { createDefaultPreset } = require('ts-jest');

const tsJestTransformCfg = createDefaultPreset().transform;

/** @type {import("jest").Config} **/
module.exports = {
  testEnvironment: 'node',
  transform: {
    ...tsJestTransformCfg,
  },

  moduleNameMapper: {
    '^@mlog/shared$': '<rootDir>/../shared/src',
    '^@/(.*)$': '<rootDir>/src/$1',
  },
  // Test organization
  testSequencer: '<rootDir>/tests/test-sequencer.js',

  // Global setup for parallel workers
  setupFiles: ['<rootDir>/tests/env-setup.js'],
  globalSetup: '<rootDir>/tests/global-setup.js',
  globalTeardown: '<rootDir>/tests/global-teardown.js',
  setupFilesAfterEnv: ['<rootDir>/tests/setup.ts'],

  testMatch: ['**/tests/**/*.test.ts', '**/tests/**/*.spec.ts'],

  testTimeout: 30000,
  //detectOpenHandles: true,
  forceExit: true,

  // Parallel execution configuration
  maxWorkers: (() => {
    if (process.env.CI) return 2;

    // Check if we're running a small number of tests
    const testPattern = process.argv.find(
      arg =>
        arg.includes('--testNamePattern') ||
        arg.includes(
          '--testPathPattern' || arg.includes('--test-path-patterns')
        )
    );
    const singleTestFile = process.argv.find(
      arg => arg.endsWith('.test.ts') || arg.endsWith('.spec.ts')
    );

    // Use single worker for small test runs to reduce overhead
    if (testPattern || singleTestFile) return 1;

    return Math.max(Math.floor(require('os').cpus().length / 2), 1);
  })(),
  workerIdleMemoryLimit: '1GB',

  // Optimize test execution
  cache: true,
  //cacheDirectory: '<rootDir>/node_modules/.cache/jest',

  // Better error reporting
  verbose: process.env.JEST_VERBOSE === 'true',
  bail: process.env.JEST_BAIL === 'true' ? 1 : 0,
};
