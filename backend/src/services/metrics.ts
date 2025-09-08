import { z } from 'zod';
import { db as databaseService } from './database';
import {
  metricTypeValidationService,
  numberMetricConfigSchema,
  scaleMetricConfigSchema,
  booleanMetricConfigSchema,
  textMetricConfigSchema,
  durationMetricConfigSchema,
  choiceMetricConfigSchema,
  metricConfigSchemas,
} from './metric-types';

// Metric types enum
export const METRIC_TYPES = [
  'NUMBER',
  'SCALE',
  'BOOLEAN',
  'TEXT',
  'DURATION',
  'CHOICE',
] as const;
export type MetricType = (typeof METRIC_TYPES)[number];

// Infer TypeScript types from Zod schemas
export type NumberMetricConfig = z.input<typeof numberMetricConfigSchema>;
export type ScaleMetricConfig = z.input<typeof scaleMetricConfigSchema>;
export type BooleanMetricConfig = z.input<typeof booleanMetricConfigSchema>;
export type TextMetricConfig = z.input<typeof textMetricConfigSchema>;
export type DurationMetricConfig = z.input<typeof durationMetricConfigSchema>;
export type ChoiceMetricConfig = z.input<typeof choiceMetricConfigSchema>;

// Union type for all metric configs
export type MetricConfig =
  | NumberMetricConfig
  | ScaleMetricConfig
  | BooleanMetricConfig
  | TextMetricConfig
  | DurationMetricConfig
  | ChoiceMetricConfig;

// Type mapping for metric types to their configs
export interface MetricTypeConfigMap {
  NUMBER: NumberMetricConfig;
  SCALE: ScaleMetricConfig;
  BOOLEAN: BooleanMetricConfig;
  TEXT: TextMetricConfig;
  DURATION: DurationMetricConfig;
  CHOICE: ChoiceMetricConfig;
}

// Base metric interface
interface BaseMetric {
  id: string;
  userId: string;
  name: string;
  isTemplate: boolean;
  isActive: boolean;
  category?: string;
  icon?: string;
  color: string;
  sortOrder: number;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date;
}

// Generic metric interface with type parameter
export interface Metric<T extends MetricType = MetricType> extends BaseMetric {
  type: T;
  config: MetricTypeConfigMap[T];
}

// Union type for all metrics (for when type is unknown)
export type AnyMetric = Metric<MetricType>;

// Base input interfaces
interface BaseCreateMetricInput {
  name: string;
  category?: string;
  icon?: string;
  color?: string;
  isTemplate?: boolean;
  sortOrder?: number;
}

interface BaseUpdateMetricInput {
  name?: string;
  category?: string;
  icon?: string;
  color?: string;
  isActive?: boolean;
  isTemplate?: boolean;
  sortOrder?: number;
}

// Generic create input with proper type/config relationship
export interface CreateMetricInput<T extends MetricType = MetricType>
  extends BaseCreateMetricInput {
  type: T;
  config?: MetricTypeConfigMap[T];
}

// Generic update input
export interface UpdateMetricInput<T extends MetricType = MetricType>
  extends BaseUpdateMetricInput {
  type?: T;
  config?: MetricTypeConfigMap[T];
}

// Union types for when the exact type is unknown
export type AnyCreateMetricInput = CreateMetricInput<MetricType>;
export type AnyUpdateMetricInput = UpdateMetricInput<MetricType>;

// Generic input types for route handlers (backward compatibility)
export type CreateMetricInputGeneric = AnyCreateMetricInput;
export type UpdateMetricInputGeneric = AnyUpdateMetricInput;

// Type-safe helper functions
export function createTypedMetric<T extends MetricType>(
  type: T,
  input: Omit<CreateMetricInput<T>, 'type'>
): CreateMetricInput<T> {
  return { ...input, type };
}

// Type guards for runtime type checking
export function isMetricOfType<T extends MetricType>(
  metric: AnyMetric,
  type: T
): metric is Metric<T> {
  return metric.type === type;
}

export interface MetricListOptions {
  includeInactive?: boolean;
  includeTemplates?: boolean;
  category?: string;
  type?: MetricType;
  limit?: number;
  offset?: number;
  sortBy?: 'name' | 'created_at' | 'sort_order';
  sortOrder?: 'asc' | 'desc';
}

// Validation schemas with proper config validation
export const createMetricSchema = z
  .object({
    name: z
      .string()
      .min(1, 'Name is required')
      .max(255, 'Name must be less than 255 characters')
      .trim(),
    type: z.enum(METRIC_TYPES),
    config: z.any().optional(),
    category: z.string().max(100).optional(),
    icon: z.string().max(100).optional(),
    color: z
      .string()
      .regex(/^#[0-9A-Fa-f]{6}$/, 'Color must be a valid hex color')
      .optional()
      .default('#3B82F6'),
    isTemplate: z.boolean().optional().default(false),
    sortOrder: z.number().int().min(0).optional().default(0),
  })
  .superRefine((data, ctx) => {
    // Validate config based on type
    if (data.type && metricConfigSchemas[data.type]) {
      try {
        const configSchema = metricConfigSchemas[data.type];
        const parsedConfig = configSchema.parse(data.config || {});
        // Transform the data to have the parsed config
        (data as any).config = parsedConfig;
      } catch (error) {
        if (error instanceof z.ZodError) {
          error.issues.forEach(issue => {
            ctx.addIssue({
              code: z.ZodIssueCode.custom,
              message: issue.message,
              path: ['config', ...issue.path],
            });
          });
        } else {
          ctx.addIssue({
            code: z.ZodIssueCode.custom,
            message: 'Invalid configuration for the specified metric type',
            path: ['config'],
          });
        }
      }
    }
  });

export const updateMetricSchema = z.object({
  name: z
    .string()
    .min(1, 'Name is required')
    .max(255, 'Name must be less than 255 characters')
    .trim()
    .optional(),
  type: z.enum(METRIC_TYPES).optional(),
  config: z.any().optional(),
  category: z.string().max(100).optional(),
  icon: z.string().max(100).optional(),
  color: z
    .string()
    .regex(/^#[0-9A-Fa-f]{6}$/, 'Color must be a valid hex color')
    .optional(),
  isActive: z.boolean().optional(),
  isTemplate: z.boolean().optional(),
  sortOrder: z.number().int().min(0).optional(),
});

export const metricListSchema = z.object({
  includeInactive: z.boolean().optional().default(false),
  includeTemplates: z.boolean().optional().default(false),
  category: z.string().optional(),
  type: z.enum(METRIC_TYPES).optional(),
  limit: z.number().int().min(1).max(100).optional().default(50),
  offset: z.number().int().min(0).optional().default(0),
  sortBy: z
    .enum(['name', 'created_at', 'sort_order'])
    .optional()
    .default('sort_order'),
  sortOrder: z.enum(['asc', 'desc']).optional().default('asc'),
});

export class MetricsService {
  /**
   * Create a new metric for a user
   */
  async createMetric<T extends MetricType = MetricType>(
    userId: string,
    input: CreateMetricInput<T>
  ): Promise<Metric<T>> {
    // Validate input
    const validatedInput = createMetricSchema.parse(input);

    // Validate type-specific configuration
    const configValidation = metricTypeValidationService.validateConfig(
      validatedInput.type,
      validatedInput.config
    );

    if (!configValidation.isValid) {
      throw new Error(
        `Invalid configuration: ${configValidation.errors?.join(', ')}`
      );
    }

    // Use validated configuration
    validatedInput.config = configValidation.validatedConfig;

    // Check for duplicate metric name for this user
    const existingMetric = await this.findByNameAndUser(
      validatedInput.name,
      userId
    );
    if (existingMetric) {
      throw new Error('A metric with this name already exists');
    }

    const query = `
      INSERT INTO metrics (
        user_id, name, type, config, category, icon, color, 
        is_template, sort_order
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
      RETURNING *
    `;

    const result = await databaseService.query(query, [
      userId,
      validatedInput.name,
      validatedInput.type,
      JSON.stringify(validatedInput.config),
      validatedInput.category,
      validatedInput.icon,
      validatedInput.color,
      validatedInput.isTemplate,
      validatedInput.sortOrder,
    ]);

    return this.mapDatabaseRowToMetric(result.rows[0]) as Metric<T>;
  }

  /**
   * Get metrics for a user with filtering and pagination
   */
  async getMetrics(
    userId: string,
    options: MetricListOptions = {}
  ): Promise<{
    metrics: AnyMetric[];
    total: number;
    hasMore: boolean;
  }> {
    const validatedOptions = metricListSchema.parse(options);

    // Build WHERE conditions
    const conditions = ['user_id = $1'];
    const params: any[] = [userId];
    let paramIndex = 2;

    if (!validatedOptions.includeInactive) {
      conditions.push('is_active = true');
    }

    if (!validatedOptions.includeTemplates) {
      conditions.push('is_template = false');
    }

    if (validatedOptions.category) {
      conditions.push(`category = $${paramIndex}`);
      params.push(validatedOptions.category);
      paramIndex++;
    }

    if (validatedOptions.type) {
      conditions.push(`type = $${paramIndex}`);
      params.push(validatedOptions.type);
      paramIndex++;
    }

    // Always exclude soft-deleted metrics
    conditions.push('deleted_at IS NULL');

    const whereClause = conditions.join(' AND ');

    // Build ORDER BY clause
    const orderBy = `ORDER BY ${validatedOptions.sortBy} ${validatedOptions.sortOrder}`;

    // Get total count
    const countQuery = `
      SELECT COUNT(*) as total
      FROM metrics 
      WHERE ${whereClause}
    `;
    const countResult = await databaseService.query(countQuery, params);
    const total = parseInt(countResult.rows[0].total, 10);

    // Get paginated results
    const dataQuery = `
      SELECT * FROM metrics 
      WHERE ${whereClause}
      ${orderBy}
      LIMIT $${paramIndex} OFFSET $${paramIndex + 1}
    `;

    params.push(validatedOptions.limit, validatedOptions.offset);

    const dataResult = await databaseService.query(dataQuery, params);

    const metrics = dataResult.rows.map(row =>
      this.mapDatabaseRowToMetric(row)
    );
    const hasMore = validatedOptions.offset + validatedOptions.limit < total;

    return { metrics, total, hasMore };
  }

  /**
   * Get a single metric by ID for a user
   */
  async getMetric<T extends MetricType = MetricType>(
    userId: string,
    metricId: string,
    expectedType?: T
  ): Promise<Metric<T> | null> {
    const query = `
      SELECT * FROM metrics 
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
    `;

    const result = await databaseService.query(query, [metricId, userId]);
    if (result.rows.length === 0) return null;

    const metric = this.mapDatabaseRowToMetric(result.rows[0]);

    if (expectedType && !isMetricOfType(metric, expectedType)) {
      throw new Error(
        `Expected metric of type ${expectedType}, got ${metric.type}`
      );
    }

    return metric as Metric<T>;
  }

  /**
   * Update a metric
   */
  async updateMetric<T extends MetricType = MetricType>(
    userId: string,
    metricId: string,
    input: UpdateMetricInput<T>
  ): Promise<Metric<T> | null> {
    // Validate input
    const validatedInput = updateMetricSchema.parse(input);

    // Check if metric exists and belongs to user
    const existingMetric = await this.getMetric(userId, metricId);
    if (!existingMetric) {
      return null;
    }

    // If config is being updated, validate it
    if (validatedInput.config !== undefined) {
      const metricType = validatedInput.type || existingMetric.type;
      const configValidation = metricTypeValidationService.validateConfig(
        metricType,
        validatedInput.config
      );

      if (!configValidation.isValid) {
        throw new Error(
          `Invalid configuration: ${configValidation.errors?.join(', ')}`
        );
      }

      // Use validated configuration
      validatedInput.config = configValidation.validatedConfig;
    }

    // Check for duplicate name if name is being updated
    if (validatedInput.name && validatedInput.name !== existingMetric.name) {
      const duplicateMetric = await this.findByNameAndUser(
        validatedInput.name,
        userId
      );
      if (duplicateMetric && duplicateMetric.id !== metricId) {
        throw new Error('A metric with this name already exists');
      }
    }

    // Build update query dynamically
    const updateFields: string[] = [];
    const params: any[] = [metricId, userId];
    let paramIndex = 3;

    Object.entries(validatedInput).forEach(([key, value]) => {
      if (value !== undefined) {
        const dbField = this.camelToSnakeCase(key);
        updateFields.push(`${dbField} = $${paramIndex}`);

        if (key === 'config') {
          params.push(JSON.stringify(value));
        } else {
          params.push(value);
        }
        paramIndex++;
      }
    });

    if (updateFields.length === 0) {
      return existingMetric as Metric<T>; // No changes
    }

    // Add updated_at timestamp
    updateFields.push('updated_at = NOW()');

    const query = `
      UPDATE metrics 
      SET ${updateFields.join(', ')}
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
      RETURNING *
    `;

    const result = await databaseService.query(query, params);
    return result.rows.length > 0
      ? (this.mapDatabaseRowToMetric(result.rows[0]) as Metric<T>)
      : null;
  }

  /**
   * Soft delete a metric
   */
  async deleteMetric(userId: string, metricId: string): Promise<boolean> {
    // Check if metric exists and belongs to user
    const existingMetric = await this.getMetric(userId, metricId);
    if (!existingMetric) {
      return false;
    }

    // Check if metric has entries (optional: could prevent deletion)
    const entryCountQuery = `
      SELECT COUNT(*) as count 
      FROM entries 
      WHERE metric_id = $1 AND deleted_at IS NULL
    `;
    const entryCountResult = await databaseService.query(entryCountQuery, [
      metricId,
    ]);
    const entryCount = parseInt(entryCountResult.rows[0].count, 10);

    // Soft delete the metric
    const query = `
      UPDATE metrics 
      SET deleted_at = NOW(), updated_at = NOW()
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
      RETURNING id
    `;

    const result = await databaseService.query(query, [metricId, userId]);

    // Note: We don't delete entries to preserve historical data
    // They will be hidden in queries due to the metric being deleted

    return result.rows.length > 0;
  }

  /**
   * Permanently delete a metric and all its entries
   */
  async permanentlyDeleteMetric(
    userId: string,
    metricId: string
  ): Promise<boolean> {
    return databaseService.transaction(async client => {
      // Check ownership
      const metricQuery = `
        SELECT id FROM metrics 
        WHERE id = $1 AND user_id = $2
      `;
      const metricResult = await client.query(metricQuery, [metricId, userId]);

      if (metricResult.rows.length === 0) {
        throw new Error('Metric not found or does not belong to user');
      }

      // Delete all entries for this metric
      await client.query('DELETE FROM entries WHERE metric_id = $1', [
        metricId,
      ]);

      // Delete the metric
      await client.query('DELETE FROM metrics WHERE id = $1', [metricId]);

      return true;
    });
  }

  /**
   * Reorder metrics for a user
   */
  async reorderMetrics(
    userId: string,
    metricOrders: { id: string; sortOrder: number }[]
  ): Promise<void> {
    await databaseService.transaction(async client => {
      for (const { id, sortOrder } of metricOrders) {
        await client.query(
          'UPDATE metrics SET sort_order = $1, updated_at = NOW() WHERE id = $2 AND user_id = $3',
          [sortOrder, id, userId]
        );
      }
    });
  }

  /**
   * Get metrics by category
   */
  async getMetricsByCategory(
    userId: string
  ): Promise<Record<string, AnyMetric[]>> {
    const { metrics } = await this.getMetrics(userId, {
      includeInactive: false,
      limit: 1000, // Get all metrics
      sortBy: 'sort_order',
    });

    const categorized: Record<string, AnyMetric[]> = {};

    metrics.forEach(metric => {
      const category = metric.category || 'Uncategorized';
      if (!categorized[category]) {
        categorized[category] = [];
      }
      categorized[category].push(metric);
    });

    return categorized;
  }

  /**
   * Find metric by name and user (for duplicate checking)
   */
  private async findByNameAndUser(
    name: string,
    userId: string
  ): Promise<AnyMetric | null> {
    const query = `
      SELECT * FROM metrics 
      WHERE LOWER(name) = LOWER($1) AND user_id = $2 AND deleted_at IS NULL
    `;

    const result = await databaseService.query(query, [name, userId]);
    return result.rows.length > 0
      ? this.mapDatabaseRowToMetric(result.rows[0])
      : null;
  }

  /**
   * Convert camelCase to snake_case
   */
  private camelToSnakeCase(str: string): string {
    return str.replace(/[A-Z]/g, letter => `_${letter.toLowerCase()}`);
  }

  /**
   * Map database row to Metric object
   */
  private mapDatabaseRowToMetric(row: any): AnyMetric {
    const baseMetric = {
      id: row.id,
      userId: row.user_id,
      name: row.name,
      isTemplate: row.is_template,
      isActive: row.is_active,
      category: row.category,
      icon: row.icon,
      color: row.color,
      sortOrder: row.sort_order,
      createdAt: new Date(row.created_at),
      updatedAt: new Date(row.updated_at),
      deletedAt: row.deleted_at ? new Date(row.deleted_at) : undefined,
    };

    const type = row.type as MetricType;
    const config = row.config || {};

    // Validate and parse config based on type
    const configSchema = metricConfigSchemas[type];
    const parsedConfig = configSchema ? configSchema.parse(config) : config;

    // Return properly typed metric
    return {
      ...baseMetric,
      type,
      config: parsedConfig,
    } as AnyMetric;
  }
}

// Global metrics service instance
export const metricsService = new MetricsService();
