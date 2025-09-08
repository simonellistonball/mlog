import { z } from 'zod';
import {
  emailSchema,
  passwordSchema,
  nameSchema,
  deviceInfoSchema,
  phoneSchema,
} from './common';

/**
 * Authentication-related validation schemas
 */

// User registration
export const registerSchema = z.object({
  body: z
    .object({
      email: emailSchema,
      password: passwordSchema,
      confirmPassword: z.string(),
      firstName: nameSchema,
      lastName: nameSchema,
      phone: phoneSchema,
      agreeToTerms: z.boolean().refine(val => val === true, {
        message: 'You must agree to the terms and conditions',
      }),
      deviceInfo: deviceInfoSchema.optional(),
    })
    .refine(data => data.password === data.confirmPassword, {
      message: 'Passwords do not match',
      path: ['confirmPassword'],
    }),
});

// User login
export const loginSchema = z.object({
  body: z.object({
    email: emailSchema,
    password: z.string().min(1, 'Password is required'),
    rememberMe: z.boolean().default(false),
    deviceInfo: deviceInfoSchema.optional(),
  }),
});

// Email verification
export const verifyEmailSchema = z.object({
  body: z.object({
    token: z.string().min(1, 'Verification token is required'),
  }),
});

// Resend verification email
export const resendVerificationSchema = z.object({
  body: z.object({
    email: emailSchema,
  }),
});

// Forgot password
export const forgotPasswordSchema = z.object({
  body: z.object({
    email: emailSchema,
  }),
});

// Reset password
export const resetPasswordSchema = z.object({
  body: z
    .object({
      token: z.string().min(1, 'Reset token is required'),
      password: passwordSchema,
      confirmPassword: z.string(),
    })
    .refine(data => data.password === data.confirmPassword, {
      message: 'Passwords do not match',
      path: ['confirmPassword'],
    }),
});

// Change password (when logged in)
export const changePasswordSchema = z.object({
  body: z
    .object({
      currentPassword: z.string().min(1, 'Current password is required'),
      newPassword: passwordSchema,
      confirmPassword: z.string(),
    })
    .refine(data => data.newPassword === data.confirmPassword, {
      message: 'Passwords do not match',
      path: ['confirmPassword'],
    }),
});

// Refresh token
export const refreshTokenSchema = z.object({
  body: z.object({
    refreshToken: z.string().min(1, 'Refresh token is required'),
    deviceInfo: deviceInfoSchema.optional(),
  }),
});

// Logout
export const logoutSchema = z.object({
  body: z.object({
    refreshToken: z.string().optional(),
    allDevices: z.boolean().default(false),
  }),
});

// Update profile
export const updateProfileSchema = z.object({
  body: z
    .object({
      firstName: nameSchema.optional(),
      lastName: nameSchema.optional(),
      phone: phoneSchema,
      bio: z.string().max(500, 'Bio must not exceed 500 characters').optional(),
      avatar: z.string().url('Invalid avatar URL').optional(),
      timezone: z
        .string()
        .max(50, 'Timezone must not exceed 50 characters')
        .optional(),
      language: z
        .string()
        .length(2, 'Language must be a 2-character ISO code')
        .optional(),
      emailNotifications: z.boolean().optional(),
      pushNotifications: z.boolean().optional(),
    })
    .refine(data => Object.keys(data).length > 0, {
      message: 'At least one field must be provided for update',
    }),
});

// Delete account
export const deleteAccountSchema = z.object({
  body: z.object({
    password: z.string().min(1, 'Password is required to delete account'),
    confirmation: z.literal(
      'DELETE',
      'Type "DELETE" to confirm account deletion'
    ),
  }),
});

// Two-factor authentication setup
export const setupTwoFactorSchema = z.object({
  body: z.object({
    password: z.string().min(1, 'Password is required'),
  }),
});

// Two-factor authentication verification
export const verifyTwoFactorSchema = z.object({
  body: z.object({
    token: z
      .string()
      .length(6, 'Two-factor code must be 6 digits')
      .regex(/^\d{6}$/, 'Two-factor code must contain only digits'),
    backup: z.boolean().default(false),
  }),
});

// Disable two-factor authentication
export const disableTwoFactorSchema = z.object({
  body: z.object({
    password: z.string().min(1, 'Password is required'),
    token: z
      .string()
      .length(6, 'Two-factor code must be 6 digits')
      .regex(/^\d{6}$/, 'Two-factor code must contain only digits'),
  }),
});

// Generate backup codes
export const generateBackupCodesSchema = z.object({
  body: z.object({
    password: z.string().min(1, 'Password is required'),
  }),
});

// Social login (OAuth)
export const socialLoginSchema = z.object({
  body: z.object({
    provider: z.enum(['google', 'facebook', 'github', 'apple']),
    accessToken: z.string().min(1, 'Access token is required'),
    idToken: z.string().optional(),
    deviceInfo: deviceInfoSchema.optional(),
  }),
});

// Link social account
export const linkSocialAccountSchema = z.object({
  body: z.object({
    provider: z.enum(['google', 'facebook', 'github', 'apple']),
    accessToken: z.string().min(1, 'Access token is required'),
    idToken: z.string().optional(),
  }),
});

// Unlink social account
export const unlinkSocialAccountSchema = z.object({
  params: z.object({
    provider: z.enum(['google', 'facebook', 'github', 'apple']),
  }),
  body: z.object({
    password: z.string().min(1, 'Password is required to unlink account'),
  }),
});

// Device management
export const getDevicesSchema = z.object({
  query: z.object({
    includeInactive: z.boolean().default(false),
    limit: z.coerce.number().int().min(1).max(50).default(20),
    offset: z.coerce.number().int().min(0).default(0),
  }),
});

export const revokeDeviceSchema = z.object({
  params: z.object({
    deviceId: z.string().min(1, 'Device ID is required'),
  }),
});

// Account security
export const getSecurityLogSchema = z.object({
  query: z.object({
    limit: z.coerce.number().int().min(1).max(100).default(50),
    offset: z.coerce.number().int().min(0).default(0),
    type: z
      .enum([
        'login',
        'logout',
        'password_change',
        'email_change',
        'profile_update',
        'device_added',
        'device_removed',
      ])
      .optional(),
    from: z.date().optional(),
    to: z.date().optional(),
  }),
});

// API key management
export const createApiKeySchema = z.object({
  body: z.object({
    name: z
      .string()
      .min(1, 'API key name is required')
      .max(100, 'Name must not exceed 100 characters'),
    description: z
      .string()
      .max(500, 'Description must not exceed 500 characters')
      .optional(),
    scopes: z
      .array(z.enum(['read', 'write', 'admin']))
      .min(1, 'At least one scope is required'),
    expiresAt: z.date().optional(),
  }),
});

export const updateApiKeySchema = z.object({
  params: z.object({
    keyId: z.string().min(1, 'API key ID is required'),
  }),
  body: z
    .object({
      name: z
        .string()
        .min(1, 'API key name is required')
        .max(100, 'Name must not exceed 100 characters')
        .optional(),
      description: z
        .string()
        .max(500, 'Description must not exceed 500 characters')
        .optional(),
      scopes: z
        .array(z.enum(['read', 'write', 'admin']))
        .min(1, 'At least one scope is required')
        .optional(),
      isActive: z.boolean().optional(),
    })
    .refine(data => Object.keys(data).length > 0, {
      message: 'At least one field must be provided for update',
    }),
});

export const revokeApiKeySchema = z.object({
  params: z.object({
    keyId: z.string().min(1, 'API key ID is required'),
  }),
});

// Session management
export const getSessionsSchema = z.object({
  query: z.object({
    includeExpired: z.boolean().default(false),
    limit: z.coerce.number().int().min(1).max(50).default(20),
    offset: z.coerce.number().int().min(0).default(0),
  }),
});

export const revokeSessionSchema = z.object({
  params: z.object({
    sessionId: z.string().min(1, 'Session ID is required'),
  }),
});

export const revokeAllSessionsSchema = z.object({
  body: z.object({
    password: z.string().min(1, 'Password is required'),
    excludeCurrent: z.boolean().default(true),
  }),
});

// Export types for TypeScript
export type RegisterInput = z.infer<typeof registerSchema>['body'];
export type LoginInput = z.infer<typeof loginSchema>['body'];
export type VerifyEmailInput = z.infer<typeof verifyEmailSchema>['body'];
export type ResendVerificationInput = z.infer<
  typeof resendVerificationSchema
>['body'];
export type ForgotPasswordInput = z.infer<typeof forgotPasswordSchema>['body'];
export type ResetPasswordInput = z.infer<typeof resetPasswordSchema>['body'];
export type ChangePasswordInput = z.infer<typeof changePasswordSchema>['body'];
export type RefreshTokenInput = z.infer<typeof refreshTokenSchema>['body'];
export type LogoutInput = z.infer<typeof logoutSchema>['body'];
export type UpdateProfileInput = z.infer<typeof updateProfileSchema>['body'];
export type DeleteAccountInput = z.infer<typeof deleteAccountSchema>['body'];
export type SetupTwoFactorInput = z.infer<typeof setupTwoFactorSchema>['body'];
export type VerifyTwoFactorInput = z.infer<
  typeof verifyTwoFactorSchema
>['body'];
export type DisableTwoFactorInput = z.infer<
  typeof disableTwoFactorSchema
>['body'];
export type GenerateBackupCodesInput = z.infer<
  typeof generateBackupCodesSchema
>['body'];
export type SocialLoginInput = z.infer<typeof socialLoginSchema>['body'];
export type LinkSocialAccountInput = z.infer<
  typeof linkSocialAccountSchema
>['body'];
export type UnlinkSocialAccountInput = z.infer<
  typeof unlinkSocialAccountSchema
>['body'];
export type CreateApiKeyInput = z.infer<typeof createApiKeySchema>['body'];
export type UpdateApiKeyInput = z.infer<typeof updateApiKeySchema>['body'];
export type RevokeAllSessionsInput = z.infer<
  typeof revokeAllSessionsSchema
>['body'];
