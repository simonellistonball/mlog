import { FastifyRequest, FastifyReply } from 'fastify';
import { ZodError, ZodIssue, ZodSchema } from 'zod';

/**
 * Custom validation error class
 */
export class ValidationError extends Error {
  public readonly issues: ZodIssue[];
  public readonly statusCode: number = 400;

  constructor(issues: ZodIssue[]) {
    const message = formatValidationErrors(issues);
    super(message);
    this.name = 'ValidationError';
    this.issues = issues;
  }
}

/**
 * Request validation targets
 */
export type ValidationTarget = 'body' | 'query' | 'params' | 'headers';

/**
 * Validation schemas for different request parts
 */
export interface ValidationSchemas {
  body?: ZodSchema;
  query?: ZodSchema;
  params?: ZodSchema;
  headers?: ZodSchema;
}

/**
 * Format validation errors into a readable message
 */
function formatValidationErrors(issues: ZodIssue[]): string {
  const errorsByField = issues.reduce(
    (acc, issue) => {
      const field = issue.path.join('.');
      if (!acc[field]) {
        acc[field] = [];
      }
      acc[field].push(issue.message);
      return acc;
    },
    {} as Record<string, string[]>
  );

  const messages = Object.entries(errorsByField).map(([field, errors]) => {
    return `${field}: ${errors.join(', ')}`;
  });

  return `Validation failed: ${messages.join('; ')}`;
}

/**
 * Sanitize string input by trimming whitespace and removing control characters
 */
export function sanitizeString(input: string): string {
  return input
    .trim()
    .replace(/[\x00-\x1F\x7F-\x9F]/g, '') // Remove control characters
    .replace(/\s+/g, ' '); // Normalize whitespace
}

/**
 * Sanitize object recursively
 */
export function sanitizeObject(obj: any): any {
  if (typeof obj === 'string') {
    return sanitizeString(obj);
  }

  if (Array.isArray(obj)) {
    return obj.map(sanitizeObject);
  }

  if (obj && typeof obj === 'object') {
    const sanitized: any = {};
    for (const [key, value] of Object.entries(obj)) {
      sanitized[key] = sanitizeObject(value);
    }
    return sanitized;
  }

  return obj;
}

/**
 * Validate request data against schemas
 */
export function validateRequest<T = any>(
  request: FastifyRequest,
  schemas: ValidationSchemas
): T {
  const validated: any = {};

  // Validate and sanitize each part of the request
  for (const [target, schema] of Object.entries(schemas) as [
    ValidationTarget,
    ZodSchema,
  ][]) {
    if (!schema) continue;

    const data = request[target];

    // Sanitize input before validation
    const sanitizedData = sanitizeObject(data);

    try {
      validated[target] = schema.parse(sanitizedData);
    } catch (error) {
      if (error instanceof ZodError) {
        throw new ValidationError(error.issues);
      }
      throw error;
    }
  }

  return validated as T;
}

/**
 * Create a validation middleware for Fastify
 */
export function createValidationMiddleware(schemas: ValidationSchemas) {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    try {
      const validated = validateRequest(request, schemas);

      // Attach validated data to request
      (request as any).validated = validated;
    } catch (error) {
      if (error instanceof ValidationError) {
        return reply.status(400).send({
          error: 'Validation Error',
          message: error.message,
          details: error.issues.map(issue => ({
            field: issue.path.join('.'),
            message: issue.message,
            code: issue.code,
          })),
        });
      }
      throw error;
    }
  };
}

/**
 * Validation decorator for route handlers
 */
export function validate(schemas: ValidationSchemas) {
  return createValidationMiddleware(schemas);
}

/**
 * Common validation constraints
 */
export const ValidationConstraints = {
  // String constraints
  EMAIL_MAX_LENGTH: 255,
  PASSWORD_MIN_LENGTH: 8,
  PASSWORD_MAX_LENGTH: 128,
  NAME_MAX_LENGTH: 255,
  DESCRIPTION_MAX_LENGTH: 1000,
  TEXT_MAX_LENGTH: 10000,

  // Numeric constraints
  ID_MIN: 1,
  ID_MAX: Number.MAX_SAFE_INTEGER,
  PAGE_SIZE_MIN: 1,
  PAGE_SIZE_MAX: 100,
  PAGE_SIZE_DEFAULT: 20,

  // File constraints
  FILE_SIZE_MAX: 10 * 1024 * 1024, // 10MB

  // Rate limiting
  REQUEST_SIZE_MAX: 1024 * 1024, // 1MB
} as const;

/**
 * Common validation patterns
 */
export const ValidationPatterns = {
  EMAIL: /^[^\s@]+@[^\s@]+\.[^\s@]+$/,
  UUID: /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i,
  SLUG: /^[a-z0-9-]+$/,
  COLOR_HEX: /^#[0-9A-F]{6}$/i,
  PHONE: /^\+?[\d\s\-\(\)]{7,15}$/,
  PASSWORD: /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/, // At least one lowercase, uppercase, and digit
  SAFE_STRING: /^[a-zA-Z0-9\s\-_.,!?()]+$/, // Alphanumeric plus common punctuation
} as const;

/**
 * Request size validation middleware
 */
export function createRequestSizeMiddleware(
  maxSize: number = ValidationConstraints.REQUEST_SIZE_MAX
) {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    const contentLength = request.headers['content-length'];

    if (contentLength && parseInt(contentLength) > maxSize) {
      return reply.status(413).send({
        error: 'Request Too Large',
        message: `Request body size exceeds maximum allowed size of ${maxSize} bytes`,
        code: 'REQUEST_TOO_LARGE',
      });
    }
  };
}

/**
 * Content type validation middleware
 */
export function createContentTypeMiddleware(
  allowedTypes: string[] = ['application/json']
) {
  return async (request: FastifyRequest, reply: FastifyReply) => {
    if (request.method === 'GET' || request.method === 'DELETE') {
      return; // No body expected
    }

    const contentType = request.headers['content-type'];

    if (!contentType) {
      return reply.status(400).send({
        error: 'Missing Content-Type',
        message: 'Content-Type header is required',
        code: 'MISSING_CONTENT_TYPE',
      });
    }

    const baseType = contentType.split(';')[0].toLowerCase();

    if (!allowedTypes.includes(baseType)) {
      return reply.status(415).send({
        error: 'Unsupported Media Type',
        message: `Content-Type '${baseType}' is not supported. Allowed types: ${allowedTypes.join(', ')}`,
        code: 'UNSUPPORTED_MEDIA_TYPE',
      });
    }
  };
}

/**
 * Security headers validation middleware
 */
export function createSecurityHeadersMiddleware() {
  const suspiciousPatterns = [
    /<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/gi, // Script tags
    /javascript:/gi, // JavaScript protocol
    /on\w+\s*=/gi, // Event handlers
    /expression\s*\(/gi, // CSS expressions
    /vbscript:/gi, // VBScript protocol
  ];

  return async (request: FastifyRequest, reply: FastifyReply) => {
    // Check for suspicious content in headers
    for (const [key, value] of Object.entries(request.headers)) {
      if (typeof value === 'string') {
        for (const pattern of suspiciousPatterns) {
          if (pattern.test(value)) {
            return reply.status(400).send({
              error: 'Security Violation',
              message: `Suspicious content detected in header: ${key}`,
              code: 'SECURITY_VIOLATION',
            });
          }
        }
      }
    }
  };
}

/**
 * XSS protection for string inputs
 */
export function sanitizeXSS(input: string): string {
  return input
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#x27;')
    .replace(/\//g, '&#x2F;');
}

/**
 * SQL injection protection
 */
export function sanitizeSQL(input: string): string {
  // Remove or escape common SQL injection patterns
  return input
    .replace(/['";\\]/g, '') // Remove quotes and backslashes
    .replace(/--/g, '') // Remove SQL comments
    .replace(/\/\*.*?\*\//g, '') // Remove block comments
    .replace(
      /\b(union|select|insert|update|delete|drop|create|alter|exec|execute)\b/gi,
      ''
    ); // Remove SQL keywords
}

/**
 * Path traversal protection
 */
export function sanitizePath(input: string): string {
  return input
    .replace(/\.\./g, '') // Remove parent directory references
    .replace(/[<>:"|?*]/g, '') // Remove invalid path characters
    .replace(/\\/g, '/') // Normalize path separators
    .replace(/\/+/g, '/'); // Remove duplicate slashes
}

/**
 * Comprehensive input sanitization
 */
export function sanitizeInput(
  input: string,
  type: 'xss' | 'sql' | 'path' | 'all' = 'all'
): string {
  let sanitized = sanitizeString(input);

  if (type === 'xss' || type === 'all') {
    sanitized = sanitizeXSS(sanitized);
  }

  if (type === 'sql' || type === 'all') {
    sanitized = sanitizeSQL(sanitized);
  }

  if (type === 'path' || type === 'all') {
    sanitized = sanitizePath(sanitized);
  }

  return sanitized;
}

/**
 * Rate limiting key generation
 */
export function generateRateLimitKey(
  request: FastifyRequest,
  identifier?: string
): string {
  const ip = request.ip;
  const userAgent = request.headers['user-agent'] || 'unknown';
  const route = request.url;

  if (identifier) {
    return `rate_limit:${identifier}:${route}`;
  }

  // Use IP and user agent hash for anonymous requests
  const hash = Buffer.from(`${ip}:${userAgent}`).toString('base64');
  return `rate_limit:${hash}:${route}`;
}

/**
 * Input validation utilities
 */
export const ValidationUtils = {
  isValidEmail: (email: string) => ValidationPatterns.EMAIL.test(email),
  isValidUUID: (uuid: string) => ValidationPatterns.UUID.test(uuid),
  isValidSlug: (slug: string) => ValidationPatterns.SLUG.test(slug),
  isValidColor: (color: string) => ValidationPatterns.COLOR_HEX.test(color),
  isValidPhone: (phone: string) => ValidationPatterns.PHONE.test(phone),
  isStrongPassword: (password: string) => {
    return (
      password.length >= ValidationConstraints.PASSWORD_MIN_LENGTH &&
      password.length <= ValidationConstraints.PASSWORD_MAX_LENGTH &&
      ValidationPatterns.PASSWORD.test(password)
    );
  },
  isSafeString: (input: string) => ValidationPatterns.SAFE_STRING.test(input),
} as const;
