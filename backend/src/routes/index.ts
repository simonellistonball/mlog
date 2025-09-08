import { FastifyInstance } from 'fastify';
import { ZodTypeProvider } from 'fastify-type-provider-zod';
import { healthRoutes } from './health';
import { authRoutes } from './auth';
import { metricsRoutes } from './metrics';
// import { entriesRoutes } from './entries';

export async function registerRoutes(server: FastifyInstance<any, any, any, any, ZodTypeProvider>) {
  // Health check routes
  await server.register(healthRoutes);

  // API v1 routes
  await server.register(async function (server) {
    // Auth routes
    await server.register(authRoutes, { prefix: '/auth' });
    
    // Metrics routes
    await server.register(metricsRoutes);
    
    // Entries routes - commented out temporarily
    // await server.register(entriesRoutes);
  }, { prefix: '/api/v1' });
}