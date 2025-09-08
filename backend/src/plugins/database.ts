import { FastifyInstance } from 'fastify';
import fp from 'fastify-plugin';
import { db, DatabaseService, PostgresDatabaseService } from '../services/database';
import { migrationService } from '../services/migration';
import { config } from '../config';

declare module 'fastify' {
  interface FastifyInstance {
    db: DatabaseService;
  }
}

async function databasePlugin(fastify: FastifyInstance) {
  // Register database service
  fastify.decorate('db', db);

  // Run migrations on startup (if enabled)
  if ((config.NODE_ENV !== 'production' && config.NODE_ENV !== 'test') || process.env.AUTO_MIGRATE === 'true') {
    try {
      fastify.log.info('Running database migrations...');
      await migrationService.runStartupMigrations();
    } catch (error) {
      fastify.log.error('Failed to run migrations:', error);
      throw error;
    }
  }

  // Test database connection on startup
  try {
    const isHealthy = await db.healthCheck();
    if (!isHealthy) {
      throw new Error('Database health check failed');
    }
    fastify.log.info('Database connection established');
  } catch (error) {
    fastify.log.error('Failed to connect to database:', error);
    throw error;
  }

  // Close database connection on server shutdown
  fastify.addHook('onClose', async () => {
    fastify.log.info('Closing database connection...');
    await db.close();
  });
}

export default fp(databasePlugin, {
  name: 'database',
});