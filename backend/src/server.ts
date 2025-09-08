import Fastify from 'fastify';
import { ZodTypeProvider, serializerCompiler, validatorCompiler } from 'fastify-type-provider-zod';
import { config } from './config';
import { registerPlugins } from './plugins';
import { registerRoutes } from './routes';

export async function createServer() {
  const server = Fastify({
    logger: {
      level: config.LOG_LEVEL,
      transport: config.NODE_ENV === 'development' ? {
        target: 'pino-pretty',
        options: {
          colorize: true,
          translateTime: 'HH:MM:ss Z',
          ignore: 'pid,hostname',
        },
      } : undefined,
    },
  });

  // Add Zod type provider
  server.setValidatorCompiler(validatorCompiler);
  server.setSerializerCompiler(serializerCompiler);

  const serverWithZod = server.withTypeProvider<ZodTypeProvider>();

  // Register plugins
  await registerPlugins(serverWithZod);

  // Register routes
  await registerRoutes(serverWithZod);

  return serverWithZod;
}

export async function startServer() {
  const server = await createServer();

  try {
    await server.listen({
      port: config.PORT,
      host: config.HOST,
    });

    server.log.info(`Server listening on ${config.HOST}:${config.PORT}`);
    
    // Set up graceful shutdown
    const gracefulShutdown = async () => {
      server.log.info('Received shutdown signal, closing server...');
      
      try {
        await server.close();
        server.log.info('Server closed successfully');
        process.exit(0);
      } catch (err) {
        server.log.error('Error during shutdown:', err);
        process.exit(1);
      }
    };

    process.on('SIGTERM', gracefulShutdown);
    process.on('SIGINT', gracefulShutdown);
    
    return server;
  } catch (err) {
    server.log.error(err);
    process.exit(1);
  }
}

