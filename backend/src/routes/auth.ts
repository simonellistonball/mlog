import { FastifyPluginAsyncZod } from 'fastify-type-provider-zod';
import { userService } from '../services/user';
import { emailService } from '../services/email';
import { jwtService } from '../services/jwt';
import { passwordSecurity } from '../utils/password';
import { requireAuth } from '../middleware/auth';
import { deviceSessionService } from '../services/device-session';
import {
  rateLimitMiddlewares,
  resetRateLimitOnSuccess,
} from '../middleware/rate-limit';
import { rateLimitService, RATE_LIMIT_CONFIGS } from '../services/rate-limit';
import {
  registerBodySchema,
  loginBodySchema,
  verifyEmailBodySchema,
  resendVerificationBodySchema,
  forgotPasswordBodySchema,
  resetPasswordBodySchema,
  refreshTokenBodySchema,
  changePasswordBodySchema,
  updateProfileBodySchema,
  deleteAccountBodySchema,
  validatePasswordBodySchema,
  trustDeviceBodySchema,
  deviceParamsSchema,
  activityQuerySchema,
  rateLimitQuerySchema,
  authResponseSchema,
  loginResponseSchema,
  messageResponseSchema,
  registerResponseSchema,
  userResponseSchema,
  devicesResponseSchema,
  activityResponseSchema,
  rateLimitStatusResponseSchema,
  passwordValidationResponseSchema,
  refreshTokenResponseSchema,
  checkEmailBodySchema,
  checkEmailResponseSchema,
  userProfileResponseSchema,
  errorResponseSchema,
  sessionParamsSchema,
  sessionsResponseSchema,
  revokeAllSessionsResponseSchema,
  activityDetailedResponseSchema,
  rateLimitStatusDetailedResponseSchema,
} from '../schemas/auth-fastify';
import { FastifyReply, FastifyRequest } from 'fastify';

export const authRoutes: FastifyPluginAsyncZod = async server => {
  // User registration
  server.post(
    '/register',
    {
      preHandler: [rateLimitMiddlewares.register],
      schema: {
        tags: ['auth'],
        summary: 'Register a new user account',
        body: registerBodySchema,
        response: {
          201: registerResponseSchema,
          400: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      try {
        // Input is already validated by Zod
        const body = request.body;

        // Create user (this will automatically send verification email)
        const user = await userService.createUser({
          email: body.email,
          password: body.password,
          timezone: body.timezone,
        });

        return reply.status(201).send({
          message:
            'User registered successfully. Please check your email for verification.',
          user: {
            id: user.id,
            email: user.email,
            emailVerified: user.email_verified,
            subscriptionTier: user.subscription_tier,
            timezone: user.timezone,
            createdAt: user.created_at,
          },
        });
      } catch (error) {
        request.log.error('Registration error:', error);

        if (
          error instanceof Error &&
          error.message.includes('already exists')
        ) {
          return reply.status(400).send({
            error: 'Email Already Exists',
            message: 'An account with this email address already exists.',
          });
        }

        if (
          error instanceof Error &&
          error.message.includes('Password requirements not met')
        ) {
          return reply.status(400).send({
            error: 'Validation Error',
            message: error.message,
          });
        }

        throw error;
      }
    }
  );

  // Email verification
  server.post(
    '/verify-email',
    {
      schema: {
        tags: ['auth'],
        summary: 'Verify email address with token',
        body: verifyEmailBodySchema,
        response: {
          200: messageResponseSchema,
          400: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      // Verify token
      const userId = await userService.verifyToken(
        body.token,
        'email_verification'
      );
      if (!userId) {
        return reply.status(400).send({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      }

      // Mark email as verified
      await userService.verifyEmail(userId);

      return reply.send({
        message: 'Email verified successfully.',
      });
    }
  );

  // Resend verification email
  server.post(
    '/resend-verification',
    {
      preHandler: rateLimitMiddlewares.emailVerification,
      schema: {
        tags: ['auth'],
        summary: 'Resend email verification',
        body: resendVerificationBodySchema,
        response: {
          200: messageResponseSchema,
          400: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      // Find user
      const user = await userService.findUserByEmail(body.email);
      if (!user) {
        // Don't reveal if email exists or not
        return reply.send({
          message:
            'If an account with that email exists, a verification email has been sent.',
        });
      }

      if (user.email_verified) {
        return reply.status(400).send({
          error: 'Already Verified',
          message: 'Email address is already verified.',
        });
      }

      // Generate new verification token
      const verificationToken = userService.generateVerificationToken();
      await userService.storeVerificationToken(user.id, verificationToken);

      // Send verification email
      await emailService.sendEmailVerification(
        user.email,
        verificationToken.token
      );

      return reply.send({
        message:
          'If an account with that email exists, a verification email has been sent.',
      });
    }
  );

  // Check email availability
  server.post(
    '/check-email',
    {
      schema: {
        tags: ['auth'],
        summary: 'Check if email is available for registration',
        body: checkEmailBodySchema,
        response: {
          200: checkEmailResponseSchema,
          400: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { email } = request.body;

      // Check if user exists
      const existingUser = await userService.findUserByEmail(email);

      return reply.send({
        available: !existingUser,
      });
    }
  );

  // User login
  server.post(
    '/login',
    {
      preHandler: rateLimitMiddlewares.login,
      schema: {
        tags: ['auth'],
        summary: 'Login user with email and password',
        body: loginBodySchema,
        response: {
          200: loginResponseSchema,
          400: errorResponseSchema,
          401: errorResponseSchema,
          429: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      // Verify user credentials
      const user = await userService.verifyPassword(body.email, body.password);
      if (!user) {
        return reply.status(401).send({
          error: 'Invalid Credentials',
          message: 'Invalid email or password.',
        });
      }

      // Extract device information
      const deviceInfo = deviceSessionService.extractDeviceInfo(
        request,
        body.deviceId
      );

      // Generate token pair with device session
      const tokens = await jwtService.generateTokenPair(
        {
          userId: user.id,
          email: user.email,
          subscriptionTier: user.subscription_tier,
          deviceId: deviceInfo.deviceId,
        },
        deviceInfo
      );

      // Update last login
      await userService.updateLastLogin(user.id);

      // Reset rate limits on successful login
      await resetRateLimitOnSuccess(request);

      return reply.send({
        message: 'Login successful',
        user: {
          id: user.id,
          email: user.email,
          emailVerified: user.email_verified,
          subscriptionTier: user.subscription_tier,
          timezone: user.timezone,
        },
        tokens: {
          accessToken: tokens.accessToken,
          refreshToken: tokens.refreshToken,
          expiresIn: tokens.expiresIn,
        },
      });
    }
  );

  // Refresh token
  server.post(
    '/refresh',
    {
      schema: {
        tags: ['auth'],
        summary: 'Refresh access token using refresh token',
        body: refreshTokenBodySchema,
        response: {
          200: refreshTokenResponseSchema,
          401: errorResponseSchema,
          400: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      const newTokens = await jwtService.refreshAccessToken(body.refreshToken);
      if (!newTokens) {
        return reply.status(401).send({
          error: 'Invalid Refresh Token',
          message: 'Refresh token is invalid or has expired.',
        });
      }

      return reply.send({
        accessToken: newTokens.accessToken,
        refreshToken: newTokens.refreshToken,
        expiresIn: newTokens.expiresIn,
      });
    }
  );

  // Logout
  server.post(
    '/logout',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Logout user and invalidate tokens',
        security: [{ bearerAuth: [] }],
        response: {
          200: messageResponseSchema,
          500: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      // Blacklist the current token
      await jwtService.blacklistToken(request.user!.tokenId);

      return reply.send({
        message: 'Logout successful',
      });
    }
  );

  // Get current user profile
  server.get(
    '/me',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Get current user profile',
        security: [{ bearerAuth: [] }],
        response: {
          200: userProfileResponseSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const user = await userService.findUserById(request.user!.id);
      if (!user) {
        return reply.status(404).send({
          error: 'User Not Found',
          message: 'User account not found',
        });
      }

      return reply.send({
        user: {
          id: user.id,
          email: user.email,
          emailVerified: user.email_verified,
          subscriptionTier: user.subscription_tier,
          timezone: user.timezone,
          preferences: user.preferences,
          createdAt: new Date(user.created_at),
          lastLoginAt: user.last_login_at
            ? new Date(user.last_login_at)
            : undefined,
          loginCount: user.login_count,
        },
      });
    }
  );

  // Forgot password
  server.post(
    '/forgot-password',
    {
      preHandler: rateLimitMiddlewares.passwordReset,
      schema: {
        tags: ['auth'],
        summary: 'Request password reset token',
        body: forgotPasswordBodySchema,
        response: {
          200: messageResponseSchema,
          429: errorResponseSchema,
          400: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      // Find user
      const user = await userService.findUserByEmail(body.email);

      // Always return success message to prevent email enumeration
      const successMessage =
        'If an account with that email exists, a password reset link has been sent.';

      if (!user) {
        return reply.send({ message: successMessage });
      }

      // Generate reset token
      const resetToken =
        userService.generateVerificationToken('password_reset');
      await userService.storeVerificationToken(user.id, resetToken);

      // Send reset email
      const emailSent = await emailService.sendPasswordReset(
        user.email,
        resetToken.token
      );

      if (!emailSent) {
        request.log.warn(
          `Failed to send password reset email to ${user.email}`
        );
      }

      return reply.send({ message: successMessage });
    }
  );

  // Reset password
  server.post(
    '/reset-password',
    {
      schema: {
        tags: ['auth'],
        summary: 'Reset password using token',
        body: resetPasswordBodySchema,
        response: {
          200: messageResponseSchema,
          400: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      // Verify reset token
      const userId = await userService.verifyToken(
        body.token,
        'password_reset'
      );
      if (!userId) {
        return reply.status(400).send({
          error: 'Invalid Token',
          message: 'Invalid or expired reset token.',
        });
      }

      // Get user to validate password against email
      const user = await userService.findUserById(userId);
      if (!user) {
        return reply.status(400).send({
          error: 'User Not Found',
          message: 'User account not found.',
        });
      }

      // Validate password strength
      const passwordValidation = passwordSecurity.validatePasswordStrength(
        body.password,
        { email: user.email }
      );
      if (!passwordValidation.isValid) {
        return reply.status(400).send({
          error: 'Weak Password',
          message: `Password requirements not met: ${passwordValidation.feedback.join(', ')}`,
        });
      }

      // Update password
      await userService.updatePassword(userId, body.password);

      // Invalidate all tokens for this user (force re-login)
      await jwtService.revokeAllUserTokens(userId);

      // Delete the reset token to prevent reuse
      await userService.deleteVerificationToken(body.token);

      return reply.send({
        message:
          'Password reset successful. Please log in with your new password.',
      });
    }
  );

  // Password strength validation
  server.post(
    '/validate-password',
    {
      schema: {
        tags: ['auth'],
        summary: 'Validate password strength',
        body: validatePasswordBodySchema,
        response: {
          200: passwordValidationResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      const strengthResult = passwordSecurity.validatePasswordStrength(
        body.password,
        body.email ? { email: body.email } : undefined
      );

      const crackTime = passwordSecurity.estimateCrackTime(body.password);

      return reply.send({
        ...strengthResult,
        crackTime,
      });
    }
  );

  // Get user's active sessions
  server.get(
    '/sessions',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Get user active device sessions',
        security: [{ bearerAuth: [] }],
        response: {
          200: sessionsResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const sessions = await deviceSessionService.getUserSessions(
        request.user!.id
      );

      // Mark current session
      const sessionsWithCurrent = sessions.map(session => ({
        id: session.id,
        deviceId: session.deviceId,
        deviceName: session.deviceName ?? '',
        deviceType: session.deviceType,
        ipAddress: session.ipAddress,
        userAgent: session.userAgent,
        isTrusted: session.isTrusted,
        isCurrentSession: session.tokenId === request.user?.tokenId,
        createdAt: session.createdAt,
        lastAccessedAt: session.lastAccessedAt,
        expiresAt: session.expiresAt,
      }));

      return reply.send({ sessions: sessionsWithCurrent });
    }
  );

  // Revoke a specific session
  server.delete(
    '/sessions/:sessionId',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Revoke a specific device session',
        security: [{ bearerAuth: [] }],
        params: sessionParamsSchema,
        response: {
          200: messageResponseSchema,
          404: errorResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const { sessionId } = request.params as { sessionId: string };
      const revoked = await deviceSessionService.revokeSession(
        sessionId,
        request.user!.id
      );

      if (!revoked) {
        return reply.status(404).send({
          error: 'Session Not Found',
          message: 'Session not found or already revoked.',
        });
      }

      return reply.send({
        message: 'Session revoked successfully.',
      });
    }
  );

  // Revoke all sessions except current
  server.post(
    '/sessions/revoke-all',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Revoke all device sessions except current',
        security: [{ bearerAuth: [] }],
        response: {
          200: revokeAllSessionsResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const revokedCount = await deviceSessionService.revokeAllUserSessions(
        request.user!.id,
        request.user!.tokenId // Exclude current session
      );

      return reply.send({
        message: `${revokedCount} sessions revoked successfully.`,
        revokedCount,
      });
    }
  );

  // Mark device as trusted
  server.post(
    '/sessions/trust-device',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Mark current device as trusted',
        security: [{ bearerAuth: [] }],
        body: trustDeviceBodySchema,
        response: {
          200: messageResponseSchema,
          401: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const body = request.body;

      await deviceSessionService.markDeviceAsTrusted(
        request.user!.id,
        body.deviceId
      );

      return reply.send({
        message: 'Device marked as trusted.',
      });
    }
  );

  // Get session activity log
  server.get(
    '/sessions/activity',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth'],
        summary: 'Get session activity log',
        security: [{ bearerAuth: [] }],
        querystring: activityQuerySchema,
        response: {
          200: activityDetailedResponseSchema,
          401: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const query = request.query;

      const activities = await deviceSessionService.getSessionActivities(
        request.user!.id,
        query.limit,
        query.offset
      );

      const formattedActivities = activities.map(activity => ({
        id: activity.id,
        activityType: activity.activityType,
        endpoint: activity.endpoint,
        ipAddress: activity.ipAddress,
        userAgent: activity.userAgent,
        details: activity.details,
        success: activity.success,
        errorMessage: activity.errorMessage,
        createdAt: activity.createdAt,
      }));

      return reply.send({ activities: formattedActivities });
    }
  );

  // Rate limit status (admin/debug endpoint)
  server.get(
    '/rate-limit/status',
    {
      preHandler: requireAuth(),
      schema: {
        tags: ['auth', 'admin'],
        summary: 'Get rate limit status for current user/IP',
        security: [{ bearerAuth: [] }],
        querystring: rateLimitQuerySchema,
        response: {
          200: rateLimitStatusDetailedResponseSchema,
          401: errorResponseSchema,
          500: errorResponseSchema,
        },
      },
    },
    async (request, reply) => {
      const query = request.query as {
        action?: 'LOGIN' | 'REGISTER' | 'PASSWORD_RESET' | 'EMAIL_VERIFICATION';
      };
      // Default action to LOGIN if not provided
      if (!query.action) query.action = 'LOGIN';

      const identifiers = rateLimitService.extractIdentifiers(request);

      // Get IP-based rate limit status
      const ipStatus = await rateLimitService.getStatus(
        identifiers.ip,
        query.action
      );

      // Get user-based rate limit status if applicable
      let userStatus;
      if (identifiers.user) {
        const userAction =
          query.action === 'LOGIN' ? 'LOGIN_USER' : query.action;
        if (userAction in RATE_LIMIT_CONFIGS) {
          userStatus = await rateLimitService.getStatus(
            identifiers.user,
            userAction as keyof typeof RATE_LIMIT_CONFIGS
          );
        }
      }

      return reply.send({
        status: {
          ip: ipStatus,
          user: userStatus,
          identifiers: {
            ip: identifiers.ip,
            user: identifiers.user,
            fingerprint: identifiers.fingerprint,
          },
        },
      });
    }
  );
};
