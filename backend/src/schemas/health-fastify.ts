import { z } from 'zod';

// Health check response schema
export const healthResponseSchema = z.object({
  status: z.string(),
  timestamp: z.date(),
  uptime: z.number(),
  checks: z.object({
    server: z.string(),
    database: z.string(),
    redis: z.string(),
  }),
});

// Ready check response schema
export const readyResponseSchema = z.object({
  status: z.string(),
  checks: z.object({
    server: z.string(),
    database: z.string(),
    redis: z.string(),
  }),
});

// Live check response schema
export const liveResponseSchema = z.object({
  status: z.string(),
  timestamp: z.date(),
});

// Detailed health response schema
export const detailedHealthResponseSchema = z.object({
  status: z.string(),
  timestamp: z.date(),
  version: z.string(),
  environment: z.string(),
  uptime: z.number(),
  memory: z.object({
    rss: z.number(),
    heapTotal: z.number(),
    heapUsed: z.number(),
    external: z.number(),
    unit: z.string(),
  }),
  cpu: z.object({
    user: z.number(),
    system: z.number(),
    unit: z.string(),
  }),
});
