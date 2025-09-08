import { z } from 'zod';

/**
 * Database schema validation utilities
 */

// User validation schemas
export const userCreateSchema = z.object({
  email: z.string().email().max(255),
  password: z.string().min(8).max(100),
  timezone: z.string().optional().default('UTC'),
  subscriptionTier: z.enum(['FREE', 'PRO', 'TEAM']).optional().default('FREE'),
  preferences: z
    .record(z.string(), z.unknown())
    .optional()
    .default(() => ({})),
});

export const userUpdateSchema = z.object({
  email: z.string().email().max(255).optional(),
  timezone: z.string().optional(),
  preferences: z.record(z.string(), z.unknown()).optional(),
  emailVerified: z.boolean().optional(),
});

// Metric validation schemas
export const metricCreateSchema = z.object({
  name: z.string().min(1).max(255),
  type: z.enum(['NUMBER', 'SCALE', 'BOOLEAN', 'TEXT', 'DURATION', 'CHOICE']),
  category: z.string().max(100).optional(),
  icon: z.string().max(100).optional(),
  color: z
    .string()
    .regex(/^#[0-9A-Fa-f]{6}$/)
    .optional()
    .default('#3B82F6'),
  config: z
    .record(z.string(), z.unknown())
    .optional()
    .default(() => ({})),
  isTemplate: z.boolean().optional().default(false),
  isActive: z.boolean().optional().default(true),
  sortOrder: z.number().int().optional().default(0),
});

export const metricUpdateSchema = z.object({
  name: z.string().min(1).max(255).optional(),
  category: z.string().max(100).optional(),
  icon: z.string().max(100).optional(),
  color: z
    .string()
    .regex(/^#[0-9A-Fa-f]{6}$/)
    .optional(),
  config: z.record(z.string(), z.unknown()).optional(),
  isActive: z.boolean().optional(),
  sortOrder: z.number().int().optional(),
});

// Entry validation schemas based on metric type
export const numberValueSchema = z.number();
export const scaleValueSchema = z.number().int();
export const booleanValueSchema = z.boolean();
export const textValueSchema = z.string().max(5000);
export const durationValueSchema = z.number().positive();
export const choiceValueSchema = z.string().max(255);

export function getValueSchemaForMetricType(metricType: string) {
  switch (metricType) {
    case 'NUMBER':
      return numberValueSchema;
    case 'SCALE':
      return scaleValueSchema;
    case 'BOOLEAN':
      return booleanValueSchema;
    case 'TEXT':
      return textValueSchema;
    case 'DURATION':
      return durationValueSchema;
    case 'CHOICE':
      return choiceValueSchema;
    default:
      throw new Error(`Unknown metric type: ${metricType}`);
  }
}

export const entryCreateSchema = z.object({
  metricId: z.uuid(),
  value: z.unknown(), // Will be validated based on metric type
  loggedAt: z
    .date()
    .optional()
    .default(() => new Date()),
  deviceId: z.string().max(255).optional(),
  tags: z.array(z.string().max(100)).max(50).optional().default([]),
  location: z
    .object({
      latitude: z.number().min(-90).max(90),
      longitude: z.number().min(-180).max(180),
    })
    .optional(),
  notes: z.string().max(1000).optional(),
  attachments: z.array(z.string().max(500)).max(10).optional().default([]),
});

export const entryUpdateSchema = z.object({
  value: z.unknown().optional(), // Will be validated based on metric type
  loggedAt: z.date().optional(),
  tags: z.array(z.string().max(100)).max(50).optional(),
  location: z
    .object({
      latitude: z.number().min(-90).max(90),
      longitude: z.number().min(-180).max(180),
    })
    .optional(),
  notes: z.string().max(1000).optional(),
  attachments: z.array(z.string().max(500)).max(10).optional(),
});

// Sync state validation
export const syncStateSchema = z.object({
  deviceId: z.string().min(1).max(255),
  lastSyncVersion: z.number().int().min(0).optional().default(0),
  deviceName: z.string().max(255).optional(),
  deviceType: z.string().max(50).optional(),
  appVersion: z.string().max(50).optional(),
});

// Query parameter schemas
export const paginationSchema = z.object({
  page: z.coerce.number().int().min(1).optional().default(1),
  limit: z.coerce.number().int().min(1).max(100).optional().default(20),
});

export const dateRangeSchema = z.object({
  startDate: z.date().optional(),
  endDate: z.date().optional(),
  timezone: z.string().optional(),
});

export const entryFiltersSchema = z
  .object({
    metricIds: z.array(z.uuid()).optional(),
    tags: z.array(z.string()).optional(),
    startDate: z.date().optional(),
    endDate: z.date().optional(),
    deviceId: z.string().optional(),
  })
  .merge(paginationSchema);

// Type inference
export type UserCreateInput = z.infer<typeof userCreateSchema>;
export type UserUpdateInput = z.infer<typeof userUpdateSchema>;
export type MetricCreateInput = z.infer<typeof metricCreateSchema>;
export type MetricUpdateInput = z.infer<typeof metricUpdateSchema>;
export type EntryCreateInput = z.infer<typeof entryCreateSchema>;
export type EntryUpdateInput = z.infer<typeof entryUpdateSchema>;
export type SyncStateInput = z.infer<typeof syncStateSchema>;
export type PaginationInput = z.infer<typeof paginationSchema>;
export type DateRangeInput = z.infer<typeof dateRangeSchema>;
export type EntryFiltersInput = z.infer<typeof entryFiltersSchema>;
