// This file runs before any test files are loaded
// Load test environment variables before anything else
require('dotenv').config({ 
  path: require('path').resolve(__dirname, '../.env.test'),
  override: true // Force override existing env vars
});