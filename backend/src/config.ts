import { z } from 'zod';
import { config as dotenvConfig } from 'dotenv';
import path from 'path';

// Load environment variables from the backend directory
// Skip loading .env in test environment as it's already loaded by Jest setup
if (process.env.NODE_ENV !== 'test') {
  dotenvConfig({
    path: path.resolve(__dirname, '../.env'),
    override: true,
  });
}

const configSchema = z.object({
  NODE_ENV: z
    .enum(['development', 'production', 'test'])
    .default('development'),
  PORT: z.coerce.number().default(3000),
  HOST: z.string().default('0.0.0.0'),

  // Database
  DB_TYPE: z.enum(['postgres', 'sqlite']).default('postgres'),
  DATABASE_URL: z.string().optional(),
  SQLITE_PATH: z.string().optional(),

  // Redis
  REDIS_URL: z.url(),

  // JWT
  JWT_SECRET: z.string().min(32),
  JWT_REFRESH_SECRET: z.string().min(32).optional(),
  JWT_EXPIRES_IN: z.string().default('15m'),
  JWT_REFRESH_EXPIRES_IN: z.string().default('7d'),

  // Logging
  LOG_LEVEL: z
    .enum(['fatal', 'error', 'warn', 'info', 'debug', 'trace'])
    .default('info'),

  // CORS
  CORS_ORIGIN: z
    .string()
    .optional()
    .transform(val => {
      if (!val) return [];
      return val
        .split(',')
        .map(origin => origin.trim())
        .filter(Boolean);
    })
    .pipe(z.array(z.string())),
}).refine(
  (data) => {
    // Ensure DATABASE_URL is provided when DB_TYPE is postgres
    if (data.DB_TYPE === 'postgres' && !data.DATABASE_URL) {
      return false;
    }
    return true;
  },
  {
    message: 'DATABASE_URL is required when DB_TYPE is postgres',
    path: ['DATABASE_URL'],
  }
);

function validateConfig() {
  try {
    const config = configSchema.parse(process.env);

    // Additional validation and defaults
    if (config.DB_TYPE === 'postgres' && config.DATABASE_URL) {
      // Validate URL format
      try {
        new URL(config.DATABASE_URL);
      } catch {
        throw new Error('DATABASE_URL must be a valid URL');
      }
    } else if (config.DB_TYPE === 'sqlite') {
      if (!config.SQLITE_PATH) {
        // Default SQLite path for different environments
        const defaultPath =
          config.NODE_ENV === 'test'
            ? './test.db'
            : config.NODE_ENV === 'production'
              ? './data/production.db'
              : './development.db';
        config.SQLITE_PATH = defaultPath;
      }
    }

    return config;
  } catch (error) {
    console.error('❌ Invalid configuration:');
    if (error instanceof z.ZodError) {
      error.issues.forEach((err: any) => {
        console.error(`  ${err.path.join('.')}: ${err.message}`);
      });
    } else {
      console.error(`  ${error instanceof Error ? error.message : error}`);
    }

    process.exit(1);
  }
}

export const config = validateConfig();

export type Config = typeof config;
