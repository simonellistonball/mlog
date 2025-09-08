import { FastifyRequest, FastifyReply } from 'fastify';
import { jwtService } from '../services/jwt';
import { userService } from '../services/user';

declare module 'fastify' {
  interface FastifyRequest {
    user?: {
      id: string;
      email: string;
      subscriptionTier: string;
      deviceId?: string;
      tokenId: string;
    };
  }
}

export interface AuthMiddlewareOptions {
  required?: boolean; // If false, continues even if no token (for optional auth)
  allowedRoles?: string[]; // Future feature for role-based access
}

/**
 * JWT Authentication middleware
 */
export async function authMiddleware(
  request: FastifyRequest,
  reply: FastifyReply,
  options: AuthMiddlewareOptions = { required: true }
): Promise<void> {
  // Extract token from Authorization header
  const authHeader = request.headers.authorization;

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    if (options.required) {
      return reply.status(401).send({
        error: 'Unauthorized',
        message: 'Access token is required',
      });
    }
    return; // Continue without user context
  }

  const token = authHeader.substring(7); // Remove 'Bearer ' prefix

  // Verify access token
  const tokenResult = await jwtService.verifyAccessToken(token);

  if (!tokenResult.isValid) {
    if (tokenResult.isExpired) {
      return reply.status(401).send({
        error: 'Token Expired',
        message: 'Access token has expired. Please refresh your token.',
        code: 'TOKEN_EXPIRED',
      });
    }

    return reply.status(401).send({
      error: 'Unauthorized',
      message: 'Invalid access token',
    });
  }

  // Verify user still exists and is active
  const user = await userService.findUserById(tokenResult.payload.userId);
  if (!user) {
    return reply.status(404).send({
      error: 'User Not Found',
      message: 'User account not found',
    });
  }

  // Attach user information to request
  request.user = {
    id: user.id,
    email: user.email,
    subscriptionTier: user.subscription_tier,
    deviceId: tokenResult.payload.deviceId,
    tokenId: tokenResult.payload.tokenId,
  };

  // Update last login if it's been a while
  const lastLogin = user.last_login_at;
  const now = new Date();
  if (
    !lastLogin ||
    now.getTime() - new Date(lastLogin).getTime() > 60 * 60 * 1000
  ) {
    // 1 hour
    // Don't await this to avoid slowing down the request
    userService.updateLastLogin(user.id).catch(error => {
      request.log.warn('Failed to update last login:', error);
    });
  }
}

/**
 * Create authentication hook for Fastify routes
 */
export function requireAuth(options?: AuthMiddlewareOptions) {
  return async function (request: FastifyRequest, reply: FastifyReply) {
    return authMiddleware(request, reply, options);
  };
}

/**
 * Optional authentication middleware (continues even without token)
 */
export async function optionalAuthMiddleware(
  request: FastifyRequest,
  reply: FastifyReply
): Promise<void> {
  return authMiddleware(request, reply, { required: false });
}

/**
 * Admin-only authentication middleware
 */
export async function adminAuthMiddleware(
  request: FastifyRequest,
  reply: FastifyReply
): Promise<void> {
  await authMiddleware(request, reply, { required: true });

  // Check if user has admin privileges
  if (request.user?.subscriptionTier !== 'ADMIN') {
    return reply.status(403).send({
      error: 'Forbidden',
      message: 'Admin access required',
    });
  }
}

/**
 * Type guard to check if request has authenticated user
 */
export function isAuthenticatedRequest(
  request: FastifyRequest
): request is FastifyRequest & { user: NonNullable<FastifyRequest['user']> } {
  return request.user !== undefined;
}

/**
 * Subscription tier check middleware
 */
export function requireSubscription(requiredTier: 'FREE' | 'PRO' | 'TEAM') {
  const tierHierarchy = { FREE: 0, PRO: 1, TEAM: 2 };

  return async function (request: FastifyRequest, reply: FastifyReply) {
    await authMiddleware(request, reply, { required: true });

    if (!request.user) {
      return; // Auth middleware should have handled this
    }

    const userTierLevel =
      tierHierarchy[
        request.user.subscriptionTier as keyof typeof tierHierarchy
      ] ?? 0;
    const requiredTierLevel = tierHierarchy[requiredTier];

    if (userTierLevel < requiredTierLevel) {
      return reply.status(403).send({
        error: 'Subscription Required',
        message: `This feature requires a ${requiredTier} subscription or higher`,
        currentTier: request.user.subscriptionTier,
        requiredTier,
      });
    }
  };
}
