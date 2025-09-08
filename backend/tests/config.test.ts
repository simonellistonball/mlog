import { DatabaseTestHelper } from './helpers/database-helpers';

describe('Config Loading', () => {
  afterAll(async () => {});
  it('should load all required environment variables from .env.test', () => {
    // Test that env vars are loaded before config module is imported
    expect(process.env.NODE_ENV).toBe('test');
    expect(process.env.DATABASE_URL).toBe(
      'postgresql://mlog_user:mlog_password@postgres:5432/mlog_test'
    );
    expect(process.env.REDIS_URL).toBe('redis://redis:6379/1');
    expect(process.env.JWT_SECRET).toHaveLength(76);
    expect(process.env.JWT_REFRESH_SECRET).toHaveLength(79);
  });

  it('should validate config successfully', async () => {
    // Dynamically import config after env vars are set
    const { config } = await import('../src/config');

    expect(config.NODE_ENV).toBe('test');
    expect(config.DATABASE_URL).toBe(
      'postgresql://mlog_user:mlog_password@postgres:5432/mlog_test'
    );
    expect(config.REDIS_URL).toBe('redis://redis:6379/1');
    expect(config.JWT_SECRET).toHaveLength(76);
    expect(config.PORT).toBe(3001);
  });
});
