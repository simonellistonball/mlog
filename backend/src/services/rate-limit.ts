import { FastifyRequest } from 'fastify';
import { Cache } from '../utils/cache';
import { config } from '../config';
import { redisService } from './redis';

export interface RateLimitConfig {
  windowMs: number; // Time window in milliseconds
  maxAttempts: number; // Maximum attempts in window
  progressiveDelay?: boolean; // Enable progressive delays
  blockDuration?: number; // Block duration in seconds after exceeding limit
  skipOnSuccess?: boolean; // Reset counter on successful attempt
}

export interface RateLimitResult {
  allowed: boolean;
  count: number;
  remaining: number;
  resetTime: number;
  retryAfter?: number; // Seconds to wait before retrying
  isBlocked: boolean;
  blockExpiresAt?: number;
}

// Default rate limit configurations
export const RATE_LIMIT_CONFIGS = {
  // Authentication endpoints
  LOGIN: {
    windowMs: 15 * 60 * 1000, // 15 minutes
    maxAttempts: 5,
    progressiveDelay: true,
    blockDuration: 30 * 60, // 30 minutes block after 5 failed attempts
    skipOnSuccess: true,
  },
  LOGIN_USER: {
    windowMs: 15 * 60 * 1000, // 15 minutes
    maxAttempts: 3, // Per user (more restrictive than IP)
    progressiveDelay: true,
    blockDuration: 60 * 60, // 1 hour block for user-specific
    skipOnSuccess: true,
  },
  REGISTER: {
    windowMs: 60 * 60 * 1000, // 1 hour
    maxAttempts: 3,
    progressiveDelay: false,
    blockDuration: 60 * 60, // 1 hour block
  },
  PASSWORD_RESET: {
    windowMs: 60 * 60 * 1000, // 1 hour
    maxAttempts: 3,
    progressiveDelay: false,
    blockDuration: 2 * 60 * 60, // 2 hour block
  },
  EMAIL_VERIFICATION: {
    windowMs: 60 * 60 * 1000, // 1 hour
    maxAttempts: 5,
    progressiveDelay: false,
    blockDuration: 30 * 60, // 30 minutes block
  },
  // API endpoints
  API_CALL: {
    windowMs: 60 * 1000, // 1 minute
    maxAttempts: 100,
    progressiveDelay: false,
  },
  API_CALL_USER: {
    windowMs: 60 * 1000, // 1 minute
    maxAttempts: 60, // Per authenticated user
    progressiveDelay: false,
  },
  BULK_OPERATION: {
    windowMs: 5 * 60 * 1000, // 5 minutes
    maxAttempts: 10, // Bulk operations are resource intensive
    progressiveDelay: true,
    blockDuration: 10 * 60, // 10 minute block
  },
} as const;

export class RateLimitService {
  /**
   * Check rate limit for a given identifier and action
   */
  async checkLimit(
    identifier: string,
    action: keyof typeof RATE_LIMIT_CONFIGS,
    config?: Partial<RateLimitConfig>
  ): Promise<RateLimitResult> {
    const limitConfig = { ...RATE_LIMIT_CONFIGS[action], ...config };
    const windowKey = this.getWindowKey(identifier, action);
    const blockKey = this.getBlockKey(identifier, action);

    // Check if currently blocked
    const blockExpiry = await Cache.get<number>(blockKey);
    if (blockExpiry && blockExpiry > Date.now()) {
      return {
        allowed: false,
        count: limitConfig.maxAttempts,
        remaining: 0,
        resetTime: blockExpiry,
        retryAfter: Math.ceil((blockExpiry - Date.now()) / 1000),
        isBlocked: true,
        blockExpiresAt: blockExpiry,
      };
    }

    // Use atomic increment operation to avoid race conditions
    const currentCount = await redisService.incr(windowKey);

    // Set expiration on first increment
    if (currentCount === 1) {
      const windowTtl = Math.ceil(limitConfig.windowMs / 1000);
      await redisService.expire(windowKey, windowTtl);
    }

    // Calculate window expiry
    const windowExpiry = Date.now() + limitConfig.windowMs;

    const remaining = Math.max(0, limitConfig.maxAttempts - currentCount);
    const allowed = currentCount <= limitConfig.maxAttempts;

    // If limit exceeded, apply progressive delay or block
    if (!allowed) {
      if (limitConfig.blockDuration) {
        const blockExpiry = Date.now() + limitConfig.blockDuration * 1000;
        await Cache.set(blockKey, blockExpiry, limitConfig.blockDuration);

        return {
          allowed: false,
          count: currentCount,
          remaining: 0,
          resetTime: blockExpiry,
          retryAfter: limitConfig.blockDuration,
          isBlocked: true,
          blockExpiresAt: blockExpiry,
        };
      }

      // Calculate progressive delay
      let retryAfter = 0;
      if (limitConfig.progressiveDelay) {
        const excessAttempts = currentCount - limitConfig.maxAttempts;
        retryAfter = Math.min(300, Math.pow(2, excessAttempts) * 5); // Max 5 minutes
      }

      return {
        allowed: false,
        count: currentCount,
        remaining: 0,
        resetTime: windowExpiry,
        retryAfter,
        isBlocked: false,
      };
    }

    return {
      allowed: true,
      count: currentCount,
      remaining,
      resetTime: windowExpiry,
      isBlocked: false,
    };
  }

  /**
   * Reset rate limit counter (e.g., on successful authentication)
   */
  async resetLimit(
    identifier: string,
    action: keyof typeof RATE_LIMIT_CONFIGS
  ): Promise<void> {
    const limitConfig = RATE_LIMIT_CONFIGS[action];
    if (!('skipOnSuccess' in limitConfig) || !limitConfig.skipOnSuccess) return;

    const windowKey = this.getWindowKey(identifier, action);
    const blockKey = this.getBlockKey(identifier, action);

    await Cache.delete(windowKey);
    await Cache.delete(blockKey);
  }

  /**
   * Get rate limit status without incrementing
   */
  async getStatus(
    identifier: string,
    action: keyof typeof RATE_LIMIT_CONFIGS
  ): Promise<Omit<RateLimitResult, 'allowed'>> {
    const limitConfig = RATE_LIMIT_CONFIGS[action];
    const windowKey = this.getWindowKey(identifier, action);
    const blockKey = this.getBlockKey(identifier, action);

    // Check if currently blocked
    const blockExpiry = await Cache.get<number>(blockKey);
    if (blockExpiry && blockExpiry > Date.now()) {
      return {
        count: limitConfig.maxAttempts,
        remaining: 0,
        resetTime: blockExpiry,
        retryAfter: Math.ceil((blockExpiry - Date.now()) / 1000),
        isBlocked: true,
        blockExpiresAt: blockExpiry,
      };
    }

    const currentCount = (await Cache.get<number>(windowKey)) || 0;
    const remaining = Math.max(0, limitConfig.maxAttempts - currentCount);
    const windowExpiry = Date.now() + limitConfig.windowMs;

    return {
      count: currentCount,
      remaining,
      resetTime: windowExpiry,
      isBlocked: false,
    };
  }

  /**
   * Extract identifiers from request
   */
  extractIdentifiers(request: FastifyRequest): {
    ip: string;
    user?: string;
    fingerprint: string;
  } {
    const ip = request.ip;
    const user = request.user!.id;

    // Create a simple fingerprint from user agent and IP
    const userAgent = request.headers['user-agent'] || '';
    const fingerprint = this.createFingerprint(ip, userAgent);

    return { ip, user, fingerprint };
  }

  /**
   * Check multiple rate limits (IP and user-based)
   */
  async checkMultipleRateLimits(
    request: FastifyRequest,
    action: keyof typeof RATE_LIMIT_CONFIGS
  ): Promise<{
    allowed: boolean;
    reason?: string;
    headers: Record<string, string>;
    ipLimit: RateLimitResult;
    userLimit?: RateLimitResult;
  }> {
    const identifiers = this.extractIdentifiers(request);

    // Check IP-based rate limit
    const ipLimit = await this.checkLimit(identifiers.ip, action);

    // Check user-based rate limit if user is authenticated
    let userLimit: RateLimitResult | undefined;
    if (identifiers.user) {
      const userAction = this.getUserSpecificAction(action);
      if (userAction) {
        userLimit = await this.checkLimit(identifiers.user, userAction);
      }
    }

    // Determine overall result
    const allowed = ipLimit.allowed && (!userLimit || userLimit.allowed);
    let reason: string | undefined;
    let limitResult = ipLimit;

    if (!ipLimit.allowed) {
      reason = 'IP rate limit exceeded';
      limitResult = ipLimit;
    } else if (userLimit && !userLimit.allowed) {
      reason = 'User rate limit exceeded';
      limitResult = userLimit;
    }

    // Generate headers
    const headers = this.generateHeaders(limitResult);

    return {
      allowed,
      reason,
      headers,
      ipLimit,
      userLimit,
    };
  }

  /**
   * Reset rate limits on successful action
   */
  async resetMultipleRateLimits(
    request: FastifyRequest,
    action: keyof typeof RATE_LIMIT_CONFIGS
  ): Promise<void> {
    const identifiers = this.extractIdentifiers(request);

    // Reset IP-based rate limit
    await this.resetLimit(identifiers.ip, action);

    // Reset user-based rate limit if user is authenticated
    if (identifiers.user) {
      const userAction = this.getUserSpecificAction(action);
      if (userAction) {
        await this.resetLimit(identifiers.user, userAction);
      }
    }
  }

  /**
   * Generate rate limit headers
   */
  private generateHeaders(result: RateLimitResult): Record<string, string> {
    const headers: Record<string, string> = {
      'X-RateLimit-Limit': String(result.count + result.remaining),
      'X-RateLimit-Remaining': String(result.remaining),
      'X-RateLimit-Reset': String(Math.ceil(result.resetTime / 1000)),
    };

    if (result.retryAfter) {
      headers['Retry-After'] = String(result.retryAfter);
    }

    if (result.isBlocked && result.blockExpiresAt) {
      headers['X-RateLimit-Blocked-Until'] = String(
        Math.ceil(result.blockExpiresAt / 1000)
      );
    }

    return headers;
  }

  /**
   * Get user-specific action name
   */
  private getUserSpecificAction(
    action: keyof typeof RATE_LIMIT_CONFIGS
  ): keyof typeof RATE_LIMIT_CONFIGS | null {
    const userActionMap: Record<string, keyof typeof RATE_LIMIT_CONFIGS> = {
      LOGIN: 'LOGIN_USER',
      API_CALL: 'API_CALL_USER',
    };

    return userActionMap[action] || null;
  }

  /**
   * Create fingerprint from IP and user agent
   */
  private createFingerprint(ip: string, userAgent: string): string {
    const crypto = require('crypto');
    return crypto
      .createHash('sha256')
      .update(`${ip}:${userAgent}`)
      .digest('hex')
      .substring(0, 16);
  }

  /**
   * Get cache key for rate limit window
   */
  private getWindowKey(identifier: string, action: string): string {
    const windowStart = Math.floor(
      Date.now() /
        RATE_LIMIT_CONFIGS[action as keyof typeof RATE_LIMIT_CONFIGS].windowMs
    );
    return `rate_limit:${action}:${identifier}:${windowStart}`;
  }

  /**
   * Get cache key for block status
   */
  private getBlockKey(identifier: string, action: string): string {
    return `rate_limit_block:${action}:${identifier}`;
  }
}

// Global rate limit service instance
export const rateLimitService = new RateLimitService();
