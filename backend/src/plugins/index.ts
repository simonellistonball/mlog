import { FastifyInstance } from 'fastify';
import {
  hasZodFastifySchemaValidationErrors,
  isResponseSerializationError,
  ZodTypeProvider,
} from 'fastify-type-provider-zod';
import { config } from '../config';
import databasePlugin from './database';
import redisPlugin from './redis';
import { registerSwagger } from './swagger';
import helmet from '@fastify/helmet';

export async function registerPlugins(
  server: FastifyInstance<any, any, any, any, ZodTypeProvider>
) {
  // Database connection
  await server.register(databasePlugin);

  // Redis connection
  await server.register(redisPlugin);

  // Swagger documentation
  await registerSwagger(server);

  // CORS
  await server.register(import('@fastify/cors'), {
    origin: config.CORS_ORIGIN ? [config.CORS_ORIGIN] : true,
    credentials: true,
  });

  // Security headers
  // await server.register(helmet, {
  //   contentSecurityPolicy:
  //     config.NODE_ENV === 'production'
  //       ? undefined
  //       : {
  //           directives: {
  //             ...helmet.contentSecurityPolicy.getDefaultDirectives(),
  //             'form-action': ["'self'"],
  //             'img-src': ["'self'", 'data:', 'validator.swagger.io'],
  //             'script-src': ["'self'"].concat(server.swaggerCSP.script),
  //             'style-src': ["'self'", 'https:'].concat(server.swaggerCSP.style),
  //           },
  //         },
  // });

  // Rate limiting (disabled in test environment to allow custom rate limiting)
  if (config.NODE_ENV !== 'test') {
    await server.register(import('@fastify/rate-limit'), {
      max: 100,
      timeWindow: '1 minute',
      skipOnError: true,
    });
  }

  // Request ID
  await server.register(import('@fastify/request-context'));

  // Error handler
  server.setErrorHandler(async (error, request, reply) => {
    request.log.error(error);

    if (hasZodFastifySchemaValidationErrors(error)) {
      const formattedDetails = error.validation.map((issue: any) => {
        const fieldPath = issue.instancePath
          .replace(/^\/[^\/]+\//, '') // Remove "/body/" or "/params/" prefix
          .replace(/\//g, '.'); // Replace remaining slashes with dots for nested fields
        return {
          field: fieldPath || issue.instancePath,
          message: issue.message,
          keyword: issue.keyword,
          params: issue.params,
        };
      });

      const response = {
        error: 'Validation Error',
        message: `${formattedDetails.length} validation error(s). ${formattedDetails.map(detail => `${detail.field}: ${detail.message}`).join(', ')}`,
        statusCode: 400,
        details: formattedDetails.map(detail => ({
          field: detail.field,
          message: detail.message,
          keyword: detail.keyword,
          params: detail.params,
        })),
        validation: error.validation,
      };
      
      // Debug log to check what we're sending
      request.log.info({ response }, 'Sending validation error response');
      
      return reply.code(400).send(response);
    }

    if (isResponseSerializationError(error)) {
      return reply.code(500).send({
        error: 'Internal Server Error',
        message: "Response doesn't match the schema",
        statusCode: 500,
        details: {
          issues: error.cause.issues,
          method: request.method,
          url: request.url,
        },
      });
    }

    // if (error.validation) {
    //   // Format validation errors to include Zod error details
    //   const formattedDetails = error.validation.map((issue: any) => {
    //     // Extract field path from instancePath (e.g., "/body/name" -> "name")
    //     const fieldPath = issue.instancePath
    //       .replace(/^\/[^\/]+\//, '') // Remove "/body/" or "/params/" prefix
    //       .replace(/\//g, '.'); // Replace remaining slashes with dots for nested fields

    //     return {
    //       field: fieldPath || issue.instancePath,
    //       message: issue.message,
    //       keyword: issue.keyword,
    //       params: issue.params,
    //     };
    //   });

    //   return reply.status(400).send({
    //     error: 'Validation Error',
    //     message: error.message,
    //     details: formattedDetails,
    //   });
    // }

    if (error.statusCode) {
      return reply.status(error.statusCode).send({
        error: error.name,
        message: error.message,
      });
    }

    // Don't leak error details in production
    const message =
      config.NODE_ENV === 'production'
        ? 'Internal Server Error'
        : error.message;

    return reply.status(500).send({
      error: 'Internal Server Error',
      message,
    });
  });

  // Not found handler
  server.setNotFoundHandler(async (request, reply) => {
    return reply.status(404).send({
      error: 'Not Found',
      message: `Route ${request.method} ${request.url} not found`,
    });
  });
}
