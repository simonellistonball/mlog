import Redis, { RedisOptions } from 'ioredis';
import { config } from '../config';

let redis: Redis | null = null;

export interface RedisService {
  get(key: string): Promise<string | null>;
  set(key: string, value: string, ttlSeconds?: number): Promise<void>;
  del(key: string): Promise<number>;
  exists(key: string): Promise<boolean>;
  expire(key: string, ttlSeconds: number): Promise<boolean>;
  incr(key: string): Promise<number>;
  decr(key: string): Promise<number>;
  hget(key: string, field: string): Promise<string | null>;
  hset(key: string, field: string, value: string): Promise<number>;
  hdel(key: string, field: string): Promise<number>;
  hgetall(key: string): Promise<Record<string, string>>;
  sadd(key: string, ...members: string[]): Promise<number>;
  srem(key: string, ...members: string[]): Promise<number>;
  smembers(key: string): Promise<string[]>;
  lpush(key: string, ...values: string[]): Promise<number>;
  rpush(key: string, ...values: string[]): Promise<number>;
  healthCheck(): Promise<boolean>;
  close(): Promise<void>;
  getClient(): Redis;
}

export function createRedisService(): RedisService {
  if (!redis) {
    // Create Redis client with URL or default connection
    redis = new Redis(config.REDIS_URL, {
      connectTimeout: 5000,
      lazyConnect: true,
      maxRetriesPerRequest: 3,
    });

    // Event handlers
    redis.on('connect', () => {
      console.info('Redis client connected');
    });

    redis.on('ready', () => {
      console.info('Redis client ready');
    });

    redis.on('error', (err: Error) => {
      console.error('Redis client error:', err);
    });

    redis.on('close', () => {
      if (process.env.NODE_ENV !== 'test') {
        console.info('Redis client connection closed');
      }
    });

    redis.on('reconnecting', (time: number) => {
      if (process.env.NODE_ENV !== 'test') {
        console.info(`Redis client reconnecting in ${time}ms`);
      }
    });

    redis.on('end', () => {
      if (process.env.NODE_ENV !== 'test') {
        console.info('Redis client connection ended');
      }
    });
  }

  return {
    async get(key: string): Promise<string | null> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.get(key);
    },

    async set(key: string, value: string, ttlSeconds?: number): Promise<void> {
      if (!redis) throw new Error('Redis client not initialized');

      if (ttlSeconds) {
        await redis.setex(key, ttlSeconds, value);
      } else {
        await redis.set(key, value);
      }
    },

    async del(key: string): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.del(key);
    },

    async exists(key: string): Promise<boolean> {
      if (!redis) throw new Error('Redis client not initialized');
      const result = await redis.exists(key);
      return result === 1;
    },

    async expire(key: string, ttlSeconds: number): Promise<boolean> {
      if (!redis) throw new Error('Redis client not initialized');
      const result = await redis.expire(key, ttlSeconds);
      return result === 1;
    },

    async incr(key: string): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.incr(key);
    },

    async decr(key: string): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.decr(key);
    },

    async hget(key: string, field: string): Promise<string | null> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.hget(key, field);
    },

    async hset(key: string, field: string, value: string): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.hset(key, field, value);
    },

    async hdel(key: string, field: string): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.hdel(key, field);
    },

    async hgetall(key: string): Promise<Record<string, string>> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.hgetall(key);
    },

    async sadd(key: string, ...members: string[]): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.sadd(key, ...members);
    },

    async srem(key: string, ...members: string[]): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.srem(key, ...members);
    },

    async smembers(key: string): Promise<string[]> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.smembers(key);
    },

    lpush(key: string, ...values: string[]): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.lpush(key, ...values);
    },

    rpush(key: string, ...values: string[]): Promise<number> {
      if (!redis) throw new Error('Redis client not initialized');
      return redis.rpush(key, ...values);
    },

    async healthCheck(): Promise<boolean> {
      try {
        if (!redis) return false;
        await redis.ping();
        return true;
      } catch (error) {
        console.error('Redis health check failed:', error);
        return false;
      }
    },

    async close(): Promise<void> {
      if (redis) {
        await redis.quit();
        redis = null;
        if (process.env.NODE_ENV !== 'test') {
          console.info('Redis client closed');
        }
      }
    },

    getClient(): Redis {
      if (!redis) throw new Error('Redis client not initialized');
      return redis;
    },
  };
}

// Global Redis instance
export const redisService = createRedisService();
