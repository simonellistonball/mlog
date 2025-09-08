import { FastifyInstance } from 'fastify';
import fp from 'fastify-plugin';
import { redisService, RedisService } from '../services/redis';

declare module 'fastify' {
  interface FastifyInstance {
    redis: RedisService;
  }
}

async function redisPlugin(fastify: FastifyInstance) {
  // Register Redis service
  fastify.decorate('redis', redisService);

  // Test Redis connection on startup
  try {
    const isHealthy = await redisService.healthCheck();
    if (!isHealthy) {
      throw new Error('Redis health check failed');
    }
    fastify.log.info('Redis connection established');
  } catch (error) {
    fastify.log.error('Failed to connect to Redis:', error);
    throw error;
  }

  // Close Redis connection on server shutdown
  fastify.addHook('onClose', async () => {
    fastify.log.info('Closing Redis connection...');
    await redisService.close();
  });
}

export default fp(redisPlugin, {
  name: 'redis',
});