import { redisService } from '../services/redis';

/**
 * Cache utility functions with standardized key naming and TTL management
 */

// Cache key prefixes for different data types
export const CACHE_PREFIXES = {
  USER: 'user',
  SESSION: 'session',
  METRIC: 'metric',
  ENTRY: 'entry',
  AUTH: 'auth',
  RATE_LIMIT: 'rate_limit',
  TEMP: 'temp',
} as const;

// Default TTL values (in seconds)
export const DEFAULT_TTL = {
  USER: 3600, // 1 hour
  SESSION: 604800, // 7 days
  METRIC: 1800, // 30 minutes
  ENTRY: 300, // 5 minutes
  AUTH: 900, // 15 minutes
  RATE_LIMIT: 60, // 1 minute
  TEMP: 300, // 5 minutes
} as const;

/**
 * Generate a standardized cache key
 */
export function generateCacheKey(prefix: string, ...parts: (string | number)[]): string {
  const cleanParts = parts.map(part => String(part).replace(/[^a-zA-Z0-9-_]/g, '_'));
  return `mlog:${prefix}:${cleanParts.join(':')}`;
}

/**
 * Cache decorator for functions
 */
export function cached<T>(
  keyGenerator: (...args: any[]) => string,
  ttlSeconds?: number
) {
  return function (
    target: any,
    propertyName: string,
    descriptor: PropertyDescriptor
  ) {
    const method = descriptor.value;

    descriptor.value = async function (...args: any[]): Promise<T> {
      const cacheKey = keyGenerator(...args);
      
      try {
        // Try to get from cache first
        const cached = await redisService.get(cacheKey);
        if (cached) {
          return JSON.parse(cached);
        }
      } catch (error) {
        console.warn('Cache read failed:', error);
      }

      // Execute original method
      const result = await method.apply(this, args);

      // Cache the result
      try {
        await redisService.set(
          cacheKey,
          JSON.stringify(result),
          ttlSeconds
        );
      } catch (error) {
        console.warn('Cache write failed:', error);
      }

      return result;
    };
  };
}

/**
 * Session management utilities
 */
export class SessionCache {
  static generateKey(sessionId: string): string {
    return generateCacheKey(CACHE_PREFIXES.SESSION, sessionId);
  }

  static async set(sessionId: string, data: Record<string, any>): Promise<void> {
    const key = this.generateKey(sessionId);
    await redisService.set(key, JSON.stringify(data), DEFAULT_TTL.SESSION);
  }

  static async get(sessionId: string): Promise<Record<string, any> | null> {
    const key = this.generateKey(sessionId);
    const data = await redisService.get(key);
    return data ? JSON.parse(data) : null;
  }

  static async update(sessionId: string, data: Partial<Record<string, any>>): Promise<void> {
    const existing = await this.get(sessionId);
    if (existing) {
      await this.set(sessionId, { ...existing, ...data });
    }
  }

  static async delete(sessionId: string): Promise<void> {
    const key = this.generateKey(sessionId);
    await redisService.del(key);
  }

  static async extend(sessionId: string): Promise<void> {
    const key = this.generateKey(sessionId);
    await redisService.expire(key, DEFAULT_TTL.SESSION);
  }
}

/**
 * Rate limiting utilities
 */
export class RateLimitCache {
  static generateKey(identifier: string, window: string): string {
    return generateCacheKey(CACHE_PREFIXES.RATE_LIMIT, identifier, window);
  }

  static async increment(
    identifier: string,
    window: string,
    limit: number,
    windowSeconds: number
  ): Promise<{ count: number; allowed: boolean; resetTime: number }> {
    const key = this.generateKey(identifier, window);
    
    const count = await redisService.incr(key);
    
    if (count === 1) {
      // First request in this window, set expiration
      await redisService.expire(key, windowSeconds);
    }

    const resetTime = Date.now() + (windowSeconds * 1000);
    
    return {
      count,
      allowed: count <= limit,
      resetTime,
    };
  }

  static async getCurrentCount(identifier: string, window: string): Promise<number> {
    const key = this.generateKey(identifier, window);
    const value = await redisService.get(key);
    return value ? parseInt(value, 10) : 0;
  }
}

/**
 * User data caching
 */
export class UserCache {
  static generateKey(userId: string): string {
    return generateCacheKey(CACHE_PREFIXES.USER, userId);
  }

  static generateEmailKey(email: string): string {
    return generateCacheKey(CACHE_PREFIXES.USER, 'email', email);
  }

  static async set(userId: string, userData: Record<string, any>): Promise<void> {
    const key = this.generateKey(userId);
    await redisService.set(key, JSON.stringify(userData), DEFAULT_TTL.USER);
  }

  static async get(userId: string): Promise<Record<string, any> | null> {
    const key = this.generateKey(userId);
    const data = await redisService.get(key);
    return data ? JSON.parse(data) : null;
  }

  static async delete(userId: string): Promise<void> {
    const key = this.generateKey(userId);
    await redisService.del(key);
  }

  static async setByEmail(email: string, userId: string): Promise<void> {
    const key = this.generateEmailKey(email);
    await redisService.set(key, userId, DEFAULT_TTL.USER);
  }

  static async getByEmail(email: string): Promise<string | null> {
    const key = this.generateEmailKey(email);
    return redisService.get(key);
  }
}

/**
 * General purpose cache utilities
 */
export class Cache {
  static async get<T>(key: string): Promise<T | null> {
    const data = await redisService.get(key);
    return data ? JSON.parse(data) : null;
  }

  static async set<T>(key: string, value: T, ttlSeconds?: number): Promise<void> {
    await redisService.set(key, JSON.stringify(value), ttlSeconds);
  }

  static async delete(key: string): Promise<void> {
    await redisService.del(key);
  }

  static async exists(key: string): Promise<boolean> {
    return redisService.exists(key);
  }

  static generateKey(prefix: string, ...parts: (string | number)[]): string {
    return generateCacheKey(prefix, ...parts);
  }
}