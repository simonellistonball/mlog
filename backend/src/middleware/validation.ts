import { FastifyRequest, FastifyReply } from 'fastify';
import { ZodSchema } from 'zod';
import { 
  ValidationSchemas, 
  createValidationMiddleware, 
  createRequestSizeMiddleware,
  createContentTypeMiddleware,
  createSecurityHeadersMiddleware,
  ValidationConstraints 
} from '../lib/validation';

/**
 * Pre-built validation middleware functions
 */

/**
 * Standard request validation middleware
 */
export function validateRequest(schemas: ValidationSchemas) {
  return createValidationMiddleware(schemas);
}

/**
 * JSON-only content type middleware
 */
export const jsonContentType = createContentTypeMiddleware(['application/json']);

/**
 * Multipart content type middleware (for file uploads)
 */
export const multipartContentType = createContentTypeMiddleware([
  'application/json',
  'multipart/form-data'
]);

/**
 * Any content type middleware (for flexible endpoints)
 */
export const anyContentType = createContentTypeMiddleware([
  'application/json',
  'multipart/form-data',
  'application/x-www-form-urlencoded',
  'text/plain'
]);

/**
 * Standard request size limit (1MB)
 */
export const standardRequestSize = createRequestSizeMiddleware(ValidationConstraints.REQUEST_SIZE_MAX);

/**
 * Large request size limit (10MB) for file uploads
 */
export const largeRequestSize = createRequestSizeMiddleware(ValidationConstraints.FILE_SIZE_MAX);

/**
 * Small request size limit (100KB) for simple endpoints
 */
export const smallRequestSize = createRequestSizeMiddleware(100 * 1024);

/**
 * Security headers validation
 */
export const securityHeaders = createSecurityHeadersMiddleware();

/**
 * Combined standard validation stack
 */
export function standardValidation(schemas: ValidationSchemas) {
  return [
    securityHeaders,
    jsonContentType,
    standardRequestSize,
    validateRequest(schemas)
  ];
}

/**
 * Combined file upload validation stack
 */
export function fileUploadValidation(schemas: ValidationSchemas) {
  return [
    securityHeaders,
    multipartContentType,
    largeRequestSize,
    validateRequest(schemas)
  ];
}

/**
 * Combined minimal validation stack (for public endpoints)
 */
export function minimalValidation(schemas: ValidationSchemas) {
  return [
    securityHeaders,
    anyContentType,
    smallRequestSize,
    validateRequest(schemas)
  ];
}

/**
 * Authentication required middleware
 */
export async function requireAuth(request: FastifyRequest, reply: FastifyReply) {
  try {
    await (request as any).jwtVerify();
  } catch (error) {
    return reply.status(401).send({
      error: 'Unauthorized',
      message: 'Valid authentication token required',
      code: 'AUTH_REQUIRED'
    });
  }
}

/**
 * Optional authentication middleware (sets user if token is present)
 */
export async function optionalAuth(request: FastifyRequest, reply: FastifyReply) {
  try {
    await (request as any).jwtVerify();
  } catch (error) {
    // Ignore authentication errors for optional auth
    (request as any).user = null;
  }
}

/**
 * Admin role required middleware
 */
export async function requireAdmin(request: FastifyRequest, reply: FastifyReply) {
  const user = (request as any).user;
  
  if (!user || user.role !== 'admin') {
    return reply.status(403).send({
      error: 'Forbidden',
      message: 'Admin access required',
      code: 'ADMIN_REQUIRED'
    });
  }
}

/**
 * Account ownership verification middleware
 */
export function requireOwnership(userIdParam: string = 'userId') {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    const currentUser = (request as any).user;
    const targetUserId = (request.params as any)[userIdParam];
    
    if (!currentUser) {
      return reply.status(401).send({
        error: 'Unauthorized',
        message: 'Authentication required',
        code: 'AUTH_REQUIRED'
      });
    }
    
    if (currentUser.id !== targetUserId && currentUser.role !== 'admin') {
      return reply.status(403).send({
        error: 'Forbidden',
        message: 'Access denied to this resource',
        code: 'ACCESS_DENIED'
      });
    }
  };
}

/**
 * Email verification required middleware
 */
export async function requireEmailVerification(request: FastifyRequest, reply: FastifyReply) {
  const user = (request as any).user;
  
  if (!user || !user.emailVerified) {
    return reply.status(403).send({
      error: 'Email Verification Required',
      message: 'Please verify your email address to access this resource',
      code: 'EMAIL_VERIFICATION_REQUIRED'
    });
  }
}

/**
 * Two-factor authentication required middleware
 */
export async function requireTwoFactor(request: FastifyRequest, reply: FastifyReply) {
  const user = (request as any).user;
  
  if (!user || !user.twoFactorEnabled) {
    return reply.status(403).send({
      error: 'Two-Factor Authentication Required',
      message: 'Two-factor authentication must be enabled to access this resource',
      code: 'TWO_FACTOR_REQUIRED'
    });
  }
}

/**
 * Account status validation middleware
 */
export async function requireActiveAccount(request: FastifyRequest, reply: FastifyReply) {
  const user = (request as any).user;
  
  if (!user) {
    return reply.status(401).send({
      error: 'Unauthorized',
      message: 'Authentication required',
      code: 'AUTH_REQUIRED'
    });
  }
  
  if (user.status === 'suspended') {
    return reply.status(403).send({
      error: 'Account Suspended',
      message: 'Your account has been suspended. Please contact support.',
      code: 'ACCOUNT_SUSPENDED'
    });
  }
  
  if (user.status === 'banned') {
    return reply.status(403).send({
      error: 'Account Banned',
      message: 'Your account has been permanently banned.',
      code: 'ACCOUNT_BANNED'
    });
  }
  
  if (user.status !== 'active') {
    return reply.status(403).send({
      error: 'Account Inactive',
      message: 'Your account is not active. Please contact support.',
      code: 'ACCOUNT_INACTIVE'
    });
  }
}

/**
 * API key validation middleware
 */
export async function validateApiKey(request: FastifyRequest, reply: FastifyReply) {
  const apiKey = request.headers['x-api-key'] as string;
  
  if (!apiKey) {
    return reply.status(401).send({
      error: 'API Key Required',
      message: 'X-API-Key header is required',
      code: 'API_KEY_REQUIRED'
    });
  }
  
  // TODO: Implement API key validation logic
  // This would typically involve:
  // 1. Parsing the API key
  // 2. Looking up the key in the database
  // 3. Checking if it's active and not expired
  // 4. Checking rate limits for the key
  // 5. Setting user context based on the key
  
  return reply.status(501).send({
    error: 'Not Implemented',
    message: 'API key validation not yet implemented',
    code: 'NOT_IMPLEMENTED'
  });
}

/**
 * CORS validation middleware
 */
export function validateCORS(allowedOrigins: string[] = []) {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    const origin = request.headers.origin;
    
    if (!origin) {
      return; // No origin header, allow the request
    }
    
    if (allowedOrigins.length === 0) {
      return; // No restrictions
    }
    
    if (!allowedOrigins.includes(origin)) {
      return reply.status(403).send({
        error: 'CORS Violation',
        message: `Origin ${origin} is not allowed`,
        code: 'CORS_VIOLATION'
      });
    }
  };
}

/**
 * Request ID middleware (for tracking and logging)
 */
export async function addRequestId(request: FastifyRequest, reply: FastifyReply) {
  const requestId = request.headers['x-request-id'] || 
                   `req_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
  
  (request as any).requestId = requestId;
  reply.header('X-Request-ID', requestId);
}

/**
 * Request logging middleware
 */
export async function logRequest(request: FastifyRequest, reply: FastifyReply) {
  const startTime = Date.now();
  const requestId = (request as any).requestId;
  const user = (request as any).user;
  
  request.log.info({
    requestId,
    method: request.method,
    url: request.url,
    userAgent: request.headers['user-agent'],
    ip: request.ip,
    userId: user?.id,
  }, 'Request started');
  
  (reply as any).addHook('onSend', async () => {
    const duration = Date.now() - startTime;
    
    request.log.info({
      requestId,
      method: request.method,
      url: request.url,
      statusCode: reply.statusCode,
      duration,
      userId: user?.id,
    }, 'Request completed');
  });
}

/**
 * Error handling middleware
 */
export async function handleErrors(error: Error, request: FastifyRequest, reply: FastifyReply) {
  const requestId = (request as any).requestId;
  
  request.log.error({
    requestId,
    error: error.message,
    stack: error.stack,
    method: request.method,
    url: request.url,
  }, 'Request error');
  
  // Don't expose internal errors in production
  if (process.env.NODE_ENV === 'production') {
    return reply.status(500).send({
      error: 'Internal Server Error',
      message: 'An unexpected error occurred',
      code: 'INTERNAL_ERROR',
      requestId,
    });
  }
  
  return reply.status(500).send({
    error: 'Internal Server Error',
    message: error.message,
    stack: error.stack,
    code: 'INTERNAL_ERROR',
    requestId,
  });
}

/**
 * Deprecation warning middleware
 */
export function deprecationWarning(message: string, version?: string) {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    const warning = version 
      ? `This endpoint is deprecated and will be removed in version ${version}. ${message}`
      : `This endpoint is deprecated. ${message}`;
    
    reply.header('Warning', `299 - "Deprecated API" "${warning}"`);
    
    request.log.warn({
      method: request.method,
      url: request.url,
      deprecationMessage: message,
      deprecationVersion: version,
    }, 'Deprecated endpoint accessed');
  };
}

/**
 * Feature flag middleware
 */
export function requireFeatureFlag(flagName: string) {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    // TODO: Implement feature flag checking logic
    // This would typically involve:
    // 1. Getting the user's feature flags
    // 2. Checking if the specific flag is enabled
    // 3. Allowing or denying access based on the flag
    
    const user = (request as any).user;
    const userFlags = user?.featureFlags || [];
    
    if (!userFlags.includes(flagName)) {
      return reply.status(403).send({
        error: 'Feature Not Available',
        message: `The feature '${flagName}' is not available for your account`,
        code: 'FEATURE_NOT_AVAILABLE'
      });
    }
  };
}

/**
 * Maintenance mode middleware
 */
export function maintenanceMode(message: string = 'The service is temporarily unavailable for maintenance') {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    // Allow health check endpoints during maintenance
    if (request.url === '/health' || request.url === '/status') {
      return;
    }
    
    return reply.status(503).send({
      error: 'Service Unavailable',
      message,
      code: 'MAINTENANCE_MODE'
    });
  };
}