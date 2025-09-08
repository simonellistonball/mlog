import { email, z } from 'zod';
import { emailSchema, passwordSchema } from './common';
import is from 'zod/v4/locales/is.cjs';

// Request schemas
export const registerBodySchema = z.object({
  email: emailSchema,
  password: passwordSchema,
  timezone: z.string().default('UTC'),
});

export const loginBodySchema = z.object({
  email: emailSchema,
  password: passwordSchema,
  deviceId: z.string().optional(),
});

export const verifyEmailBodySchema = z.object({
  token: z.string().min(1),
});

export const resendVerificationBodySchema = z.object({
  email: emailSchema,
});

export const forgotPasswordBodySchema = z.object({
  email: emailSchema,
});

export const resetPasswordBodySchema = z.object({
  token: z.string().min(1),
  password: z.string().min(8).max(100),
});

export const refreshTokenBodySchema = z.object({
  refreshToken: z.string().min(1),
});

export const changePasswordBodySchema = z.object({
  currentPassword: passwordSchema,
  newPassword: passwordSchema,
});

export const updateProfileBodySchema = z.object({
  timezone: z.string().optional(),
  fullName: z.string().max(255).optional(),
});

export const deleteAccountBodySchema = z.object({
  password: passwordSchema,
  confirmation: z.literal('DELETE'),
});

export const validatePasswordBodySchema = z.object({
  password: passwordSchema,
  email: emailSchema.optional(),
});

export const trustDeviceBodySchema = z.object({
  deviceId: z.string().min(1),
});

export const deviceParamsSchema = z.object({
  deviceId: z.string(),
});

export const activityQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(50),
  offset: z.coerce.number().int().min(0).default(0),
});

export const rateLimitQuerySchema = z.object({
  action: z
    .enum(['LOGIN', 'REGISTER', 'PASSWORD_RESET', 'EMAIL_VERIFICATION'])
    .optional(),
});

// Response schemas
export const authResponseSchema = z.object({
  user: z.object({
    id: z.uuid(),
    email: emailSchema,
    isVerified: z.boolean(),
    timezone: z.string(),
    fullName: z.string().nullable(),
    createdAt: z.date(),
    updatedAt: z.date(),
  }),
  accessToken: z.string(),
  refreshToken: z.string(),
  expiresIn: z.number(),
});

export const loginResponseSchema = z.object({
  message: z.string(),
  user: z.object({
    id: z.uuid(),
    email: emailSchema,
    emailVerified: z.boolean(),
    subscriptionTier: z.string(),
    timezone: z.string(),
  }),
  tokens: z.object({
    accessToken: z.string(),
    refreshToken: z.string(),
    expiresIn: z.number(),
  }),
});

export const messageResponseSchema = z.object({
  message: z.string(),
});

export const registerResponseSchema = z.object({
  message: z.string(),
  user: z.object({
    id: z.uuid(),
    email: emailSchema,
    emailVerified: z.boolean(),
    subscriptionTier: z.string(),
    timezone: z.string(),
    createdAt: z.date(),
  }),
});

export const userResponseSchema = z.object({
  id: z.uuid(),
  email: emailSchema,
  isVerified: z.boolean(),
  timezone: z.string(),
  fullName: z.string().nullable(),
  createdAt: z.date(),
  updatedAt: z.date(),
});

export const devicesResponseSchema = z.object({
  devices: z.array(
    z.object({
      id: z.uuid(),
      deviceId: z.string(),
      deviceName: z.string(),
      lastActivityAt: z.date(),
      isTrusted: z.boolean(),
      isCurrentDevice: z.boolean(),
    })
  ),
});

export const activityResponseSchema = z.object({
  activities: z.array(
    z.object({
      id: z.uuid(),
      action: z.string(),
      ipAddress: z.string(),
      userAgent: z.string().nullable(),
      success: z.boolean(),
      createdAt: z.date(),
    })
  ),
  pagination: z.object({
    total: z.number(),
    limit: z.number(),
    offset: z.number(),
    hasMore: z.boolean(),
  }),
});

export const rateLimitStatusResponseSchema = z.object({
  limits: z.array(
    z.object({
      action: z.string(),
      limit: z.number(),
      remaining: z.number(),
      resetAt: z.string().nullable(),
    })
  ),
});

export const passwordValidationResponseSchema = z.object({
  isValid: z.boolean(),
  score: z.number(),
  feedback: z.array(z.string()),
  crackTime: z.object({ score: z.number(), description: z.string() }),
});

export const refreshTokenResponseSchema = z.object({
  accessToken: z.string(),
  refreshToken: z.string(),
  expiresIn: z.number(),
});

export const checkEmailBodySchema = z.object({
  email: emailSchema,
});

export const checkEmailResponseSchema = z.object({
  available: z.boolean(),
});

export const userProfileResponseSchema = z.object({
  user: z.object({
    id: z.uuid(),
    email: emailSchema,
    emailVerified: z.boolean(),
    subscriptionTier: z.string(),
    timezone: z.string(),
    preferences: z.record(z.string(), z.any()),
    createdAt: z.date(),
    lastLoginAt: z.date().optional(),
    loginCount: z.number(),
  }),
});

export const sessionsResponseSchema = z.object({
  sessions: z.array(
    z.object({
      id: z.uuid(),
      deviceId: z.string(),
      deviceName: z.string().optional(),
      deviceType: z.string().optional(),
      ipAddress: z.string().optional(),
      userAgent: z.string().optional(),
      isTrusted: z.boolean(),
      isCurrentSession: z.boolean(),
      createdAt: z.date(),
      lastAccessedAt: z.date(),
      expiresAt: z.date(),
    })
  ),
});

export const errorResponseSchema = z.object({
  error: z.string(),
  message: z.string(),
});

// Additional schemas for remaining routes
export const sessionParamsSchema = z.object({
  sessionId: z.string(),
});

export const revokeAllSessionsResponseSchema = z.object({
  message: z.string(),
  revokedCount: z.number(),
});

export const activityDetailedResponseSchema = z.object({
  activities: z.array(
    z.object({
      id: z.string(),
      activityType: z.string(),
      endpoint: z.string(),
      ipAddress: z.string(),
      userAgent: z.string(),
      details: z.record(z.string(), z.any()),
      success: z.boolean(),
      errorMessage: z.string().optional(),
      createdAt: z.date(),
    })
  ),
});

export const rateLimitStatusDetailedResponseSchema = z
  .object({
    status: z.object({
      ip: z.record(z.string(), z.any()).optional(),
      user: z.record(z.string(), z.any()).optional(),
      identifiers: z.object({
        ip: z.string(),
        user: z.string().optional(),
        fingerprint: z.string().optional(),
      }),
    }),
  })
  .refine(schema => {
    // Ensure at least one of ip or user is present
    return schema.status.ip || schema.status.user;
  });
