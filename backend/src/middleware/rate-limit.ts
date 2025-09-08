import { FastifyRequest, FastifyReply } from 'fastify';
import { rateLimitService, RATE_LIMIT_CONFIGS } from '../services/rate-limit';

export interface RateLimitOptions {
  action: keyof typeof RATE_LIMIT_CONFIGS;
  skipSuccessfulRequests?: boolean;
  onLimitReached?: (request: FastifyRequest, reply: FastifyReply) => Promise<void>;
}

/**
 * Rate limiting middleware factory
 */
export function createRateLimitMiddleware(options: RateLimitOptions) {
  return async function rateLimitMiddleware(
    request: FastifyRequest,
    reply: FastifyReply
  ): Promise<void> {
    try {
      // Check rate limits
      const result = await rateLimitService.checkMultipleRateLimits(request, options.action);

      // Add rate limit headers
      Object.entries(result.headers).forEach(([key, value]) => {
        reply.header(key, value);
      });

      // If rate limit exceeded
      if (!result.allowed) {
        if (options.onLimitReached) {
          await options.onLimitReached(request, reply);
        } else {
          // Default rate limit response
          let message = 'Too many requests';
          let retryAfter: number | undefined;

          if (result.ipLimit.isBlocked) {
            message = 'IP address temporarily blocked due to too many failed attempts';
            retryAfter = result.ipLimit.retryAfter;
          } else if (result.userLimit?.isBlocked) {
            message = 'Account temporarily locked due to too many failed attempts';
            retryAfter = result.userLimit.retryAfter;
          } else if (result.ipLimit.retryAfter) {
            message = 'Rate limit exceeded. Please try again later';
            retryAfter = result.ipLimit.retryAfter;
          }

          return reply.status(429).send({
            error: 'Too Many Requests',
            message,
            retryAfter,
            reason: result.reason,
          });
        }
        return;
      }

      // Store rate limit context for potential success handling
      (request as any).rateLimitContext = {
        action: options.action,
        skipSuccessfulRequests: options.skipSuccessfulRequests,
      };

    } catch (error) {
      request.log.error('Rate limiting error:', error);
      // Don't block request if rate limiting fails
    }
  };
}

/**
 * Helper to reset rate limits on successful requests
 */
export async function resetRateLimitOnSuccess(request: FastifyRequest): Promise<void> {
  const context = (request as any).rateLimitContext;
  if (context && context.skipSuccessfulRequests) {
    try {
      await rateLimitService.resetMultipleRateLimits(request, context.action);
    } catch (error) {
      request.log.warn('Failed to reset rate limit on success:', error);
    }
  }
}

/**
 * Pre-configured rate limit middleware for common endpoints
 */
export const rateLimitMiddlewares = {
  login: createRateLimitMiddleware({
    action: 'LOGIN',
    skipSuccessfulRequests: true,
  }),

  register: createRateLimitMiddleware({
    action: 'REGISTER',
  }),

  passwordReset: createRateLimitMiddleware({
    action: 'PASSWORD_RESET',
  }),

  emailVerification: createRateLimitMiddleware({
    action: 'EMAIL_VERIFICATION',
  }),

  apiCall: createRateLimitMiddleware({
    action: 'API_CALL',
  }),

  bulkOperation: createRateLimitMiddleware({
    action: 'BULK_OPERATION',
  }),
};