import { FastifyPluginAsyncZod } from 'fastify-type-provider-zod';
import { config } from '../config';
import {
  healthResponseSchema,
  readyResponseSchema,
  liveResponseSchema,
  detailedHealthResponseSchema,
} from '../schemas/health-fastify';
import { FastifyReply, FastifyRequest } from 'fastify';

export const healthRoutes: FastifyPluginAsyncZod = async server => {
  // Basic health check
  server.get(
    '/health',
    {
      schema: {
        tags: ['health'],
        summary: 'Basic health check',
        response: {
          200: healthResponseSchema,
        },
      },
    },
    async (request, reply) => {
      let database, redis;

      // Database health check
      try {
        const dbHealthy = await request.server.db.healthCheck();
        database = dbHealthy ? 'ok' : 'error';
      } catch (error) {
        database = 'error';
      }

      // Redis health check
      try {
        const redisHealthy = await request.server.redis.healthCheck();
        redis = redisHealthy ? 'ok' : 'error';
      } catch (error) {
        redis = 'error';
      }

      const checks = { server: 'ok', database, redis };

      const allHealthy = Object.values(checks).every(status => status === 'ok');

      return {
        status: allHealthy ? 'ok' : 'degraded',
        timestamp: new Date(),
        uptime: process.uptime(),
        checks,
      };
    }
  );

  // Readiness probe (for Kubernetes)
  server.get(
    '/health/ready',
    {
      schema: {
        tags: ['health'],
        summary: 'Readiness probe',
        response: {
          200: readyResponseSchema,
          503: readyResponseSchema,
        },
      },
    },
    async (request, reply) => {
      let database, redis;

      // Database health check
      try {
        const dbHealthy = await request.server.db.healthCheck();
        database = dbHealthy ? 'ok' : 'error';
      } catch (error) {
        database = 'error';
      }

      // Redis health check
      try {
        const redisHealthy = await request.server.redis.healthCheck();
        redis = redisHealthy ? 'ok' : 'error';
      } catch (error) {
        redis = 'error';
      }

      const checks = {
        server: 'ok',
        database,
        redis,
      };
      const allHealthy = Object.values(checks).every(status => status === 'ok');

      return reply.status(allHealthy ? 200 : 503).send({
        status: allHealthy ? 'ready' : 'not ready',
        checks,
      });
    }
  );

  // Liveness probe (for Kubernetes)
  server.get(
    '/health/live',
    {
      schema: {
        tags: ['health'],
        summary: 'Liveness probe',
        response: {
          200: liveResponseSchema,
        },
      },
    },
    async (request, reply) => {
      return {
        status: 'alive',
        timestamp: new Date(),
      };
    }
  );

  // Detailed health information
  server.get(
    '/health/detailed',
    {
      schema: {
        tags: ['health'],
        summary: 'Detailed health information',
        response: {
          200: detailedHealthResponseSchema,
        },
      },
    },
    async (request: FastifyRequest, reply: FastifyReply) => {
      const memoryUsage = process.memoryUsage();
      const cpuUsage = process.cpuUsage();

      return {
        status: 'ok',
        timestamp: new Date(),
        version: process.env.npm_package_version || '1.0.0',
        environment: config.NODE_ENV,
        uptime: process.uptime(),
        memory: {
          rss: Math.round(memoryUsage.rss / 1024 / 1024),
          heapTotal: Math.round(memoryUsage.heapTotal / 1024 / 1024),
          heapUsed: Math.round(memoryUsage.heapUsed / 1024 / 1024),
          external: Math.round(memoryUsage.external / 1024 / 1024),
          unit: 'MB',
        },
        cpu: {
          user: cpuUsage.user,
          system: cpuUsage.system,
          unit: 'microseconds',
        },
      };
    }
  );
};
