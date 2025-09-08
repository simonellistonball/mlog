import { z } from 'zod';
import { ValidationConstraints, ValidationPatterns } from '../lib/validation';

/**
 * Common validation schemas used across the application
 */

// Basic types
export const uuidSchema = z
  .string()
  .regex(ValidationPatterns.UUID, 'Invalid UUID format');
export const emailSchema = z
  .email({ pattern: z.regexes.unicodeEmail })
  .max(ValidationConstraints.EMAIL_MAX_LENGTH);
export const passwordSchema = z
  .string()
  .min(
    ValidationConstraints.PASSWORD_MIN_LENGTH,
    `Password must be at least ${ValidationConstraints.PASSWORD_MIN_LENGTH} characters`
  )
  .max(
    ValidationConstraints.PASSWORD_MAX_LENGTH,
    `Password must not exceed ${ValidationConstraints.PASSWORD_MAX_LENGTH} characters`
  )
  .regex(
    ValidationPatterns.PASSWORD,
    'Password must contain at least one lowercase letter, one uppercase letter, and one digit'
  );

export const nameSchema = z
  .string()
  .min(1, 'Name is required')
  .max(
    ValidationConstraints.NAME_MAX_LENGTH,
    `Name must not exceed ${ValidationConstraints.NAME_MAX_LENGTH} characters`
  )
  .trim();

export const descriptionSchema = z
  .string()
  .max(
    ValidationConstraints.DESCRIPTION_MAX_LENGTH,
    `Description must not exceed ${ValidationConstraints.DESCRIPTION_MAX_LENGTH} characters`
  )
  .trim()
  .optional();

export const textSchema = z
  .string()
  .max(
    ValidationConstraints.TEXT_MAX_LENGTH,
    `Text must not exceed ${ValidationConstraints.TEXT_MAX_LENGTH} characters`
  )
  .trim();

export const slugSchema = z
  .string()
  .regex(
    ValidationPatterns.SLUG,
    'Slug must contain only lowercase letters, numbers, and hyphens'
  )
  .min(1, 'Slug is required')
  .max(100, 'Slug must not exceed 100 characters');

export const colorSchema = z
  .string()
  .regex(
    ValidationPatterns.COLOR_HEX,
    'Color must be a valid hex color (e.g., #FF5733)'
  );

export const phoneSchema = z
  .string()
  .regex(ValidationPatterns.PHONE, 'Invalid phone number format')
  .optional();

// Numeric schemas
export const idSchema = z
  .number()
  .int('ID must be an integer')
  .min(
    ValidationConstraints.ID_MIN,
    `ID must be at least ${ValidationConstraints.ID_MIN}`
  )
  .max(
    ValidationConstraints.ID_MAX,
    `ID must not exceed ${ValidationConstraints.ID_MAX}`
  );

export const positiveIntSchema = z
  .number()
  .int('Must be an integer')
  .min(1, 'Must be a positive integer');

export const nonNegativeIntSchema = z
  .number()
  .int('Must be an integer')
  .min(0, 'Must be non-negative');

export const percentageSchema = z
  .number()
  .min(0, 'Percentage must be between 0 and 100')
  .max(100, 'Percentage must be between 0 and 100');

// Date/time schemas
export const dateStringSchema = z
  .string()
  .datetime(
    'Invalid date format. Use ISO 8601 format (YYYY-MM-DDTHH:mm:ss.sssZ)'
  );

export const timestampSchema = z
  .number()
  .int('Timestamp must be an integer')
  .min(0, 'Timestamp must be non-negative');

// Pagination schemas
export const paginationQuerySchema = z.object({
  page: z.coerce
    .number()
    .int('Page must be an integer')
    .min(1, 'Page must be at least 1')
    .default(1),
  limit: z.coerce
    .number()
    .int('Limit must be an integer')
    .min(
      ValidationConstraints.PAGE_SIZE_MIN,
      `Limit must be at least ${ValidationConstraints.PAGE_SIZE_MIN}`
    )
    .max(
      ValidationConstraints.PAGE_SIZE_MAX,
      `Limit must not exceed ${ValidationConstraints.PAGE_SIZE_MAX}`
    )
    .default(ValidationConstraints.PAGE_SIZE_DEFAULT),
  offset: z.coerce
    .number()
    .int('Offset must be an integer')
    .min(0, 'Offset must be non-negative')
    .optional(),
});

export const sortOrderSchema = z.enum(['asc', 'desc']).default('asc');

// Search schemas
export const searchQuerySchema = z.object({
  q: z
    .string()
    .min(1, 'Search query cannot be empty')
    .max(200, 'Search query must not exceed 200 characters')
    .trim()
    .optional(),
  ...paginationQuerySchema.shape,
});

// File upload schemas
export const fileTypeSchema = z.enum([
  'image/jpeg',
  'image/png',
  'image/gif',
  'image/webp',
  'application/pdf',
]);

export const fileSizeSchema = z
  .number()
  .max(
    ValidationConstraints.FILE_SIZE_MAX,
    `File size must not exceed ${ValidationConstraints.FILE_SIZE_MAX / (1024 * 1024)}MB`
  );

// API response schemas
export const successResponseSchema = z.object({
  success: z.literal(true),
  data: z.any(),
  message: z.string().optional(),
});

export const errorResponseSchema = z.object({
  success: z.literal(false),
  error: z.string(),
  message: z.string(),
  code: z.string().optional(),
  details: z
    .array(
      z.object({
        field: z.string(),
        message: z.string(),
        code: z.string(),
      })
    )
    .optional(),
});

export const paginatedResponseSchema = z.object({
  success: z.literal(true),
  data: z.array(z.any()),
  pagination: z.object({
    page: z.number(),
    limit: z.number(),
    total: z.number(),
    totalPages: z.number(),
    hasNext: z.boolean(),
    hasPrev: z.boolean(),
  }),
});

// URL and path schemas
export const urlSchema = z.string().url('Invalid URL format');
export const pathSchema = z
  .string()
  .min(1, 'Path cannot be empty')
  .refine(
    path => !path.includes('..'),
    'Path cannot contain parent directory references'
  );

// Array schemas
export const stringArraySchema = z.array(z.string().trim().min(1)).default([]);
export const numberArraySchema = z.array(z.number()).default([]);

// Object ID schemas (for different entities)
export const userIdSchema = uuidSchema;
export const metricIdSchema = uuidSchema;
export const entryIdSchema = uuidSchema;
export const sessionIdSchema = uuidSchema;
export const deviceIdSchema = z.string().min(1).max(255);

// Enum schemas
export const statusSchema = z.enum([
  'active',
  'inactive',
  'pending',
  'archived',
]);
export const prioritySchema = z.enum(['low', 'medium', 'high', 'critical']);
export const visibilitySchema = z.enum(['public', 'private', 'shared']);

// Request headers schema
export const authHeaderSchema = z.object({
  authorization: z
    .string()
    .regex(
      /^Bearer .+$/,
      'Authorization header must be in format: Bearer <token>'
    )
    .optional(),
});

export const userAgentSchema = z.object({
  'user-agent': z.string().max(500, 'User agent string too long').optional(),
});

export const contentTypeSchema = z.object({
  'content-type': z
    .enum([
      'application/json',
      'multipart/form-data',
      'application/x-www-form-urlencoded',
    ])
    .optional(),
});

// Device and session schemas
export const deviceInfoSchema = z.object({
  userAgent: z.string().max(500).optional(),
  platform: z.string().max(50).optional(),
  browser: z.string().max(50).optional(),
  version: z.string().max(20).optional(),
  mobile: z.boolean().default(false),
  fingerprint: z.string().max(255).optional(),
});

// IP and network schemas
export const ipAddressSchema = z.string().refine(ip => {
  // Basic IPv4/IPv6 validation
  const ipv4Regex = /^(\d{1,3}\.){3}\d{1,3}$/;
  const ipv6Regex = /^([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}$/;
  return ipv4Regex.test(ip) || ipv6Regex.test(ip);
}, 'Invalid IP address format');

// Rate limiting schemas
export const rateLimitSchema = z.object({
  windowMs: z
    .number()
    .int()
    .min(1000)
    .max(24 * 60 * 60 * 1000), // 1 second to 24 hours
  maxAttempts: z.number().int().min(1).max(1000),
  blockDuration: z
    .number()
    .int()
    .min(0)
    .max(24 * 60 * 60), // 0 to 24 hours in seconds
});

// Environment validation
export const envSchema = z.object({
  NODE_ENV: z
    .enum(['development', 'production', 'test'])
    .default('development'),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  HOST: z.string().default('localhost'),
  DATABASE_URL: z.string().url('Invalid database URL'),
  REDIS_URL: z.string().url('Invalid Redis URL'),
  JWT_SECRET: z.string().min(32, 'JWT secret must be at least 32 characters'),
  JWT_REFRESH_SECRET: z
    .string()
    .min(32, 'JWT refresh secret must be at least 32 characters'),
});

/**
 * Transform schemas for data processing
 */
export const transformSchemas = {
  // Convert string to number
  stringToNumber: z.string().transform(val => {
    const num = parseFloat(val);
    if (isNaN(num)) throw new Error('Invalid number');
    return num;
  }),

  // Convert string to boolean
  stringToBoolean: z.string().transform(val => {
    const lower = val.toLowerCase();
    if (lower === 'true' || lower === '1' || lower === 'yes') return true;
    if (lower === 'false' || lower === '0' || lower === 'no') return false;
    throw new Error('Invalid boolean value');
  }),

  // Convert comma-separated string to array
  csvToArray: z.string().transform(val =>
    val
      .split(',')
      .map(item => item.trim())
      .filter(item => item.length > 0)
  ),

  // Normalize whitespace in strings
  normalizeString: z.string().transform(val => val.trim().replace(/\s+/g, ' ')),

  // Convert to lowercase
  toLowerCase: z.string().transform(val => val.toLowerCase()),

  // Convert to slug format
  toSlug: z.string().transform(val =>
    val
      .toLowerCase()
      .replace(/[^a-z0-9\s-]/g, '')
      .replace(/\s+/g, '-')
      .replace(/-+/g, '-')
      .replace(/^-|-$/g, '')
  ),
};

/**
 * Conditional schemas based on other fields
 */
export const conditionalSchemas = {
  // Required if another field has a specific value
  requiredIf: <T>(condition: boolean, schema: z.ZodType<T>) =>
    condition ? schema : schema.optional(),

  // Different schema based on type field
  discriminatedUnion: z.discriminatedUnion,

  // At least one field must be present
  atLeastOne: <T extends Record<string, any>>(obj: z.ZodRawShape) =>
    z
      .object(obj)
      .refine(
        data =>
          Object.values(data).some(
            value => value !== undefined && value !== null && value !== ''
          ),
        { message: 'At least one field must be provided' }
      ),
};

/**
 * Custom validation functions
 */
export const customValidations = {
  // Check if date is in the future
  futureDate: (date: Date) => date.getTime() > Date.now(),

  // Check if date is in the past
  pastDate: (date: Date) => date.getTime() < Date.now(),

  // Check if string contains only safe characters
  safeString: (str: string) => ValidationPatterns.SAFE_STRING.test(str),

  // Check if password is strong enough
  strongPassword: (password: string) => {
    const hasLower = /[a-z]/.test(password);
    const hasUpper = /[A-Z]/.test(password);
    const hasDigit = /\d/.test(password);
    const hasSpecial = /[!@#$%^&*(),.?":{}|<>]/.test(password);
    const isLongEnough =
      password.length >= ValidationConstraints.PASSWORD_MIN_LENGTH;

    return hasLower && hasUpper && hasDigit && hasSpecial && isLongEnough;
  },

  // Check if two fields match
  fieldsMatch: <T>(field1: T, field2: T) => field1 === field2,
};
