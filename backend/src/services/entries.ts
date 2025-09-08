import { z } from 'zod';
import { DatabaseService, db as databaseService } from '../services/database';
import { metricsService } from './metrics';
import { metricTypeValidationService } from './metric-types';
import {
  entryValueSchema,
  entryMetadataSchema,
  type EntryValue,
  type EntryMetadata,
} from '../schemas/entries';
import { $ZodCheckMaxLength } from 'zod/v4/core/checks.cjs';

export interface Entry {
  id: string;
  userId: string;
  metricId: string;
  value: EntryValue;
  timestamp: Date;
  metadata: EntryMetadata;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date;
}

export interface CreateEntryInput {
  metricId: string;
  value: EntryValue;
  timestamp?: Date;
  metadata?: EntryMetadata;
}

export interface UpdateEntryInput {
  value?: EntryValue;
  timestamp?: Date;
  metadata?: EntryMetadata;
}

export interface ListEntriesOptions {
  metricId?: string;
  metricIds?: string[];
  dateFrom?: Date;
  dateTo?: Date;
  tags?: string[];
  source?: 'manual' | 'import' | 'api' | 'automated';
  limit?: number;
  offset?: number;
  sortBy?: 'timestamp' | 'createdAt' | 'updatedAt' | 'value';
  sortOrder?: 'asc' | 'desc';
  includeMetadata?: boolean;
  minConfidence?: number;
}

export interface BulkCreateEntriesInput {
  entries: CreateEntryInput[];
  options?: {
    skipInvalid?: boolean;
    validateValues?: boolean;
    allowDuplicates?: boolean;
  };
}

export interface BulkUpdateEntriesInput {
  updates: Array<{ entryId: string } & UpdateEntryInput>;
  options?: {
    skipInvalid?: boolean;
    validateValues?: boolean;
  };
}

export interface EntryStats {
  count: number;
  sum?: number;
  avg?: number;
  min?: number;
  max?: number;
  median?: number;
  mode?: EntryValue;
  variance?: number;
  stdDev?: number;
}

export class EntriesService {
  private db: DatabaseService;

  constructor() {
    this.db = databaseService;
  }

  /**
   * Create a single entry
   */
  async createEntry(userId: string, input: CreateEntryInput): Promise<Entry> {
    // Validate input
    const validatedInput = this.validateCreateEntryInput(input);

    // Check metric ownership
    const metric = await metricsService.getMetric(
      userId,
      validatedInput.metricId
    );
    if (!metric) {
      throw new Error('Metric not found or access denied');
    }

    // Validate value against metric type
    const isValidValue = metricTypeValidationService.validateValue(
      metric.type,
      validatedInput.value,
      metric.config
    );

    if (!isValidValue.isValid) {
      throw new Error(
        `Invalid value for metric type ${metric.type}: ${isValidValue.errors}`
      );
    }

    // Check for duplicate entries if not allowed
    const timestamp = validatedInput.timestamp || new Date();
    const existingEntry = await this.findDuplicateEntry(
      userId,
      validatedInput.metricId,
      timestamp
    );

    if (existingEntry) {
      throw new Error('Duplicate entry found for this metric and timestamp');
    }

    // Create entry
    const query = `
      INSERT INTO entries (
        user_id, metric_id, value, timestamp, metadata, created_at, updated_at
      ) VALUES (
        $1, $2, $3, $4, $5, NOW(), NOW()
      ) RETURNING *
    `;

    const values = [
      userId,
      validatedInput.metricId,
      JSON.stringify(validatedInput.value),
      timestamp,
      JSON.stringify(validatedInput.metadata || {}),
    ];

    try {
      const result = await this.db.query(query, values);
      const entry = this.mapRowToEntry(result.rows[0]);

      // Update metric last_entry_at
      await this.updateMetricLastEntry(validatedInput.metricId, timestamp);

      return entry;
    } catch (error) {
      if (error instanceof Error && error.message.includes('duplicate key')) {
        throw new Error('Duplicate entry found for this metric and timestamp');
      }
      throw new Error(`Failed to create entry: ${error}`);
    }
  }

  /**
   * Update an entry
   */
  async updateEntry(
    userId: string,
    entryId: string,
    input: UpdateEntryInput
  ): Promise<Entry> {
    // Validate input
    const validatedInput = this.validateUpdateEntryInput(input);

    // Check entry ownership
    const existingEntry = await this.getEntry(userId, entryId);
    if (!existingEntry) {
      throw new Error('Entry not found or access denied');
    }

    // Get metric for validation
    const metric = await metricsService.getMetric(
      userId,
      existingEntry.metricId
    );
    if (!metric) {
      throw new Error('Associated metric not found');
    }

    // Validate value if provided
    if (validatedInput.value !== undefined) {
      const isValidValue = metricTypeValidationService.validateValue(
        metric.type,
        validatedInput.value,
        metric.config
      );

      if (!isValidValue.isValid) {
        throw new Error(
          `Invalid value for metric type ${metric.type}: ${isValidValue.errors}`
        );
      }
    }

    // Build update query
    const updateFields: string[] = [];
    const values: any[] = [];
    let paramCount = 1;

    if (validatedInput.value !== undefined) {
      updateFields.push(`value = $${paramCount++}`);
      values.push(JSON.stringify(validatedInput.value));
    }

    if (validatedInput.timestamp !== undefined) {
      updateFields.push(`timestamp = $${paramCount++}`);
      values.push(validatedInput.timestamp);
    }

    if (validatedInput.metadata !== undefined) {
      updateFields.push(`metadata = $${paramCount++}`);
      values.push(JSON.stringify(validatedInput.metadata));
    }

    updateFields.push(`updated_at = NOW()`);

    const query = `
      UPDATE entries 
      SET ${updateFields.join(', ')}
      WHERE id = $${paramCount++} AND user_id = $${paramCount++} AND deleted_at IS NULL
      RETURNING *
    `;

    values.push(entryId, userId);

    try {
      const result = await this.db.query(query, values);

      if (result.rows.length === 0) {
        throw new Error('Entry not found or access denied');
      }

      return this.mapRowToEntry(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to update entry: ${error}`);
    }
  }

  /**
   * Get a single entry
   */
  async getEntry(userId: string, entryId: string): Promise<Entry | null> {
    const query = `
      SELECT * FROM entries 
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
    `;

    try {
      const result = await this.db.query(query, [entryId, userId]);

      if (result.rows.length === 0) {
        return null;
      }

      return this.mapRowToEntry(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to get entry: ${error}`);
    }
  }

  /**
   * Delete an entry (soft delete)
   */
  async deleteEntry(userId: string, entryId: string): Promise<boolean> {
    const query = `
      UPDATE entries 
      SET deleted_at = NOW(), updated_at = NOW()
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
    `;

    try {
      const result = await this.db.query(query, [entryId, userId]);
      return (result.rowCount ?? 0) > 0;
    } catch (error) {
      throw new Error(`Failed to delete entry: ${error}`);
    }
  }

  /**
   * List entries with filtering and pagination
   */
  async listEntries(
    userId: string,
    options: ListEntriesOptions = {}
  ): Promise<{
    entries: Entry[];
    total: number;
    hasMore: boolean;
  }> {
    const {
      metricId,
      metricIds,
      dateFrom,
      dateTo,
      tags,
      source,
      limit = 50,
      offset = 0,
      sortBy = 'timestamp',
      sortOrder = 'desc',
      includeMetadata = false,
      minConfidence,
    } = options;

    // Build WHERE conditions
    const conditions: string[] = ['e.user_id = $1', 'e.deleted_at IS NULL'];
    const params: any[] = [userId];
    let paramCount = 2;

    if (metricId) {
      conditions.push(`e.metric_id = $${paramCount++}`);
      params.push(metricId);
    }

    if (metricIds && metricIds.length > 0) {
      conditions.push(`e.metric_id = ANY($${paramCount++})`);
      params.push(metricIds);
    }

    if (dateFrom) {
      conditions.push(`e.timestamp >= $${paramCount++}`);
      params.push(dateFrom);
    }

    if (dateTo) {
      conditions.push(`e.timestamp <= $${paramCount++}`);
      params.push(dateTo);
    }

    if (tags && tags.length > 0) {
      conditions.push(`e.metadata->>'tags' ?| $${paramCount++}`);
      params.push(tags);
    }

    if (source) {
      conditions.push(`e.metadata->>'source' = $${paramCount++}`);
      params.push(source);
    }

    if (minConfidence !== undefined) {
      conditions.push(`(e.metadata->>'confidence')::float >= $${paramCount++}`);
      params.push(minConfidence);
    }

    // Build ORDER BY
    const validSortFields = {
      timestamp: 'e.timestamp',
      createdAt: 'e.created_at',
      updatedAt: 'e.updated_at',
      value: 'e.value',
    };

    const orderBy = validSortFields[sortBy] || validSortFields.timestamp;
    const order = sortOrder === 'asc' ? 'ASC' : 'DESC';

    // Count query
    const countQuery = `
      SELECT COUNT(*) as total
      FROM entries e
      WHERE ${conditions.join(' AND ')}
    `;

    // Data query
    const selectFields = includeMetadata
      ? 'e.*'
      : 'e.id, e.user_id, e.metric_id, e.value, e.timestamp, e.created_at, e.updated_at, e.deleted_at';

    const dataQuery = `
      SELECT ${selectFields}
      FROM entries e
      WHERE ${conditions.join(' AND ')}
      ORDER BY ${orderBy} ${order}
      LIMIT $${paramCount++} OFFSET $${paramCount++}
    `;

    params.push(limit, offset);

    try {
      // Execute both queries
      const [countResult, dataResult] = await Promise.all([
        this.db.query(countQuery, params.slice(0, -2)), // Remove LIMIT and OFFSET
        this.db.query(dataQuery, params),
      ]);

      const total = parseInt(countResult.rows[0].total);
      const entries = dataResult.rows.map(row =>
        this.mapRowToEntry(row, includeMetadata)
      );
      const hasMore = offset + limit < total;

      return { entries, total, hasMore };
    } catch (error) {
      throw new Error(`Failed to list entries: ${error}`);
    }
  }

  /**
   * Bulk create entries with transaction support
   */
  async bulkCreateEntries(
    userId: string,
    input: BulkCreateEntriesInput
  ): Promise<{
    created: Entry[];
    failed: Array<{ index: number; error: string }>;
  }> {
    const { entries, options = {} } = input;
    const {
      skipInvalid = true,
      validateValues = true,
      allowDuplicates = false,
    } = options;

    const created: Entry[] = [];
    const failed: Array<{ index: number; error: string }> = [];

    // Pre-validate all entries if requested
    if (validateValues) {
      const metricsCache = new Map<string, any>();

      for (let i = 0; i < entries.length; i++) {
        const entry = entries[i];

        try {
          // Validate input format
          this.validateCreateEntryInput(entry);

          // Check metric ownership and cache result
          let metric = metricsCache.get(entry.metricId);
          if (!metric) {
            metric = await metricsService.getMetric(userId, entry.metricId);
            if (!metric) {
              throw new Error('Metric not found or access denied');
            }
            metricsCache.set(entry.metricId, metric);
          }

          // Validate value against metric type
          const isValidValue = metricTypeValidationService.validateValue(
            metric.type,
            entry.value,
            metric.config
          );

          if (!isValidValue.isValid) {
            throw new Error(
              `Invalid value for metric type ${metric.type}: ${isValidValue.errors}`
            );
          }
        } catch (error) {
          if (skipInvalid) {
            failed.push({
              index: i,
              error: error instanceof Error ? error.message : 'Unknown error',
            });
          } else {
            throw error;
          }
        }
      }
    }

    // Process entries in batches with transactions
    const batchSize = 100;

    try {
      for (let i = 0; i < entries.length; i += batchSize) {
        const batch = entries.slice(i, i + batchSize);

        // Skip entries that already failed validation
        const validBatch = batch.filter(
          (_, idx) => !failed.some(f => f.index === i + idx)
        );

        if (validBatch.length === 0) continue;

        // Start transaction for this batch
        await this.db.query('BEGIN');

        try {
          // Prepare bulk insert values
          const insertValues: any[] = [];
          const placeholders: string[] = [];
          let paramCount = 1;

          for (let j = 0; j < validBatch.length; j++) {
            const entry = validBatch[j];
            const timestamp = entry.timestamp || new Date();

            // Check for duplicates if not allowed
            if (!allowDuplicates) {
              const duplicate = await this.findDuplicateEntryInTransaction(
                this.db,
                userId,
                entry.metricId,
                timestamp
              );

              if (duplicate) {
                failed.push({
                  index: i + j,
                  error: 'Duplicate entry found for this metric and timestamp',
                });
                continue;
              }
            }

            insertValues.push(
              userId,
              entry.metricId,
              JSON.stringify(entry.value),
              timestamp,
              JSON.stringify(entry.metadata || {})
            );

            placeholders.push(
              `($${paramCount++}, $${paramCount++}, $${paramCount++}, $${paramCount++}, $${paramCount++}, NOW(), NOW())`
            );
          }

          if (placeholders.length > 0) {
            // Perform bulk insert
            const query = `
              INSERT INTO entries (
                user_id, metric_id, value, timestamp, metadata, created_at, updated_at
              ) VALUES ${placeholders.join(', ')}
              RETURNING *
            `;

            const result = await this.db.query(query, insertValues);

            // Map results
            result.rows.forEach(row => {
              created.push(this.mapRowToEntry(row));
            });

            // Update metric last_entry_at in bulk
            const metricIds = [...new Set(validBatch.map(e => e.metricId))];
            for (const metricId of metricIds) {
              const maxTimestamp = validBatch
                .filter(e => e.metricId === metricId)
                .reduce((max, e) => {
                  const t = e.timestamp || new Date();
                  return t > max ? t : max;
                }, new Date(0));

              await this.updateMetricLastEntryInTransaction(
                this.db,
                metricId,
                maxTimestamp
              );
            }
          }

          await this.db.query('COMMIT');
        } catch (error) {
          await this.db.query('ROLLBACK');

          // Mark all entries in this batch as failed
          for (let j = 0; j < batch.length; j++) {
            failed.push({
              index: i + j,
              error:
                error instanceof Error ? error.message : 'Batch insert failed',
            });
          }
        }
      }
    } catch (error) {
      throw new Error(`Failed to bulk create entries: ${error}`);
    }
    return { created, failed };
  }

  /**
   * Bulk update entries
   */
  async bulkUpdateEntries(
    userId: string,
    input: BulkUpdateEntriesInput
  ): Promise<{
    updated: Entry[];
    failed: Array<{ index: number; error: string }>;
  }> {
    const { updates, options = {} } = input;
    const { skipInvalid = true, validateValues = true } = options;

    const updated: Entry[] = [];
    const failed: Array<{ index: number; error: string }> = [];

    // Process updates in transaction batches
    const batchSize = 50;

    try {
      for (let i = 0; i < updates.length; i += batchSize) {
        const batch = updates.slice(i, i + batchSize);

        await this.db.query('BEGIN');

        try {
          for (let j = 0; j < batch.length; j++) {
            const update = batch[j];
            const updateIndex = i + j;

            try {
              // Validate update input
              const validatedInput = this.validateUpdateEntryInput(update);

              // Check entry ownership
              const existingEntry = await this.getEntryInTransaction(
                this.db,
                userId,
                update.entryId
              );

              if (!existingEntry) {
                throw new Error('Entry not found or access denied');
              }

              // Validate new value if provided
              if (validatedInput.value !== undefined && validateValues) {
                const metric = await metricsService.getMetric(
                  userId,
                  existingEntry.metricId
                );
                if (!metric) {
                  throw new Error('Associated metric not found');
                }

                const isValidValue = metricTypeValidationService.validateValue(
                  metric.type,
                  validatedInput.value,
                  metric.config
                );

                if (!isValidValue.isValid) {
                  throw new Error(
                    `Invalid value for metric type ${metric.type}: ${isValidValue.errors}`
                  );
                }
              }

              // Build update query
              const updateFields: string[] = [];
              const values: any[] = [];
              let paramCount = 1;

              if (validatedInput.value !== undefined) {
                updateFields.push(`value = $${paramCount++}`);
                values.push(JSON.stringify(validatedInput.value));
              }

              if (validatedInput.timestamp !== undefined) {
                updateFields.push(`timestamp = $${paramCount++}`);
                values.push(validatedInput.timestamp);
              }

              if (validatedInput.metadata !== undefined) {
                updateFields.push(`metadata = $${paramCount++}`);
                values.push(JSON.stringify(validatedInput.metadata));
              }

              updateFields.push(`updated_at = NOW()`);

              const query = `
                UPDATE entries 
                SET ${updateFields.join(', ')}
                WHERE id = $${paramCount++} AND user_id = $${paramCount++} AND deleted_at IS NULL
                RETURNING *
              `;

              values.push(update.entryId, userId);

              const result = await this.db.query(query, values);

              if (result.rows.length > 0) {
                updated.push(this.mapRowToEntry(result.rows[0]));
              } else {
                throw new Error('Entry not found or access denied');
              }
            } catch (error) {
              if (skipInvalid) {
                failed.push({
                  index: updateIndex,
                  error:
                    error instanceof Error ? error.message : 'Unknown error',
                });
              } else {
                throw error;
              }
            }
          }

          await this.db.query('COMMIT');
        } catch (error) {
          await this.db.query('ROLLBACK');

          if (!skipInvalid) {
            throw error;
          }
        }
      }
    } catch (error) {
      throw new Error(`Failed to bulk update entries: ${error}`);
    }

    return { updated, failed };
  }

  /**
   * Bulk delete entries
   */
  async bulkDeleteEntries(
    userId: string,
    entryIds: string[],
    hard: boolean = false
  ): Promise<{
    deleted: number;
    failed: Array<{ entryId: string; error: string }>;
  }> {
    const failed: Array<{ entryId: string; error: string }> = [];
    let deleted = 0;

    try {
      await this.db.query('BEGIN');

      const query = hard
        ? `DELETE FROM entries WHERE id = ANY($1) AND user_id = $2`
        : `UPDATE entries SET deleted_at = NOW(), updated_at = NOW() 
           WHERE id = ANY($1) AND user_id = $2 AND deleted_at IS NULL`;

      const result = await this.db.query(query, [entryIds, userId]);
      deleted = result.rowCount ?? 0;

      // Identify failed deletions
      if (deleted < entryIds.length) {
        const successfulIds = hard
          ? [] // Can't easily determine which were deleted
          : (
              await this.db.query(
                'SELECT id FROM entries WHERE id = ANY($1) AND user_id = $2 AND deleted_at IS NOT NULL',
                [entryIds, userId]
              )
            ).rows.map(r => r.id);

        entryIds.forEach(id => {
          if (!successfulIds.includes(id)) {
            failed.push({
              entryId: id,
              error: 'Entry not found or already deleted',
            });
          }
        });
      }

      await this.db.query('COMMIT');
    } catch (error) {
      await this.db.query('ROLLBACK');
      throw new Error(`Failed to delete entries: ${error}`);
    }
    return { deleted, failed };
  }

  /**
   * Get entry statistics for a metric
   */
  async getEntryStats(
    userId: string,
    metricId: string,
    dateFrom?: Date,
    dateTo?: Date
  ): Promise<EntryStats> {
    const conditions = ['user_id = $1', 'metric_id = $2', 'deleted_at IS NULL'];
    const params: any[] = [userId, metricId];
    let paramCount = 3;

    if (dateFrom) {
      conditions.push(`timestamp >= $${paramCount++}`);
      params.push(dateFrom);
    }

    if (dateTo) {
      conditions.push(`timestamp <= $${paramCount++}`);
      params.push(dateTo);
    }

    const query = `
      SELECT 
        COUNT(*) as count,
        AVG((value::text)::numeric) as avg,
        MIN((value::text)::numeric) as min,
        MAX((value::text)::numeric) as max,
        SUM((value::text)::numeric) as sum,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY (value::text)::numeric) as median,
        VAR_POP((value::text)::numeric) as variance,
        STDDEV_POP((value::text)::numeric) as std_dev
      FROM entries
      WHERE ${conditions.join(' AND ')}
        AND value::text ~ '^[0-9]+\.?[0-9]*$'
    `;

    try {
      const result = await this.db.query(query, params);
      const row = result.rows[0];

      return {
        count: parseInt(row.count) || 0,
        sum: row.sum ? parseFloat(row.sum) : undefined,
        avg: row.avg ? parseFloat(row.avg) : undefined,
        min: row.min ? parseFloat(row.min) : undefined,
        max: row.max ? parseFloat(row.max) : undefined,
        median: row.median ? parseFloat(row.median) : undefined,
        variance: row.variance ? parseFloat(row.variance) : undefined,
        stdDev: row.std_dev ? parseFloat(row.std_dev) : undefined,
      };
    } catch (error) {
      throw new Error(`Failed to get entry stats: ${error}`);
    }
  }

  /**
   * Get aggregated entries by time period
   */
  async getAggregatedEntries(
    userId: string,
    metricId: string,
    aggregation: 'count' | 'sum' | 'avg' | 'min' | 'max' | 'median',
    period: 'hour' | 'day' | 'week' | 'month' | 'quarter' | 'year',
    dateFrom?: Date,
    dateTo?: Date,
    timezone: string = 'UTC',
    fillGaps: boolean = false
  ): Promise<Array<{ period: string; value: number; count: number }>> {
    const conditions = ['user_id = $1', 'metric_id = $2', 'deleted_at IS NULL'];
    const params: any[] = [userId, metricId];
    let paramCount = 3;

    if (dateFrom) {
      conditions.push(`timestamp >= $${paramCount++}`);
      params.push(dateFrom);
    }

    if (dateTo) {
      conditions.push(`timestamp <= $${paramCount++}`);
      params.push(dateTo);
    }

    // Define time grouping based on period
    const timeGroups = {
      hour: `DATE_TRUNC('hour', timestamp AT TIME ZONE $${paramCount++})`,
      day: `DATE_TRUNC('day', timestamp AT TIME ZONE $${paramCount++})`,
      week: `DATE_TRUNC('week', timestamp AT TIME ZONE $${paramCount++})`,
      month: `DATE_TRUNC('month', timestamp AT TIME ZONE $${paramCount++})`,
      quarter: `DATE_TRUNC('quarter', timestamp AT TIME ZONE $${paramCount++})`,
      year: `DATE_TRUNC('year', timestamp AT TIME ZONE $${paramCount++})`,
    };

    params.push(timezone);

    const timeGroup = timeGroups[period];

    // Define aggregation function
    const aggregationFunctions = {
      count: 'COUNT(*)',
      sum: 'SUM((value::text)::numeric)',
      avg: 'AVG((value::text)::numeric)',
      min: 'MIN((value::text)::numeric)',
      max: 'MAX((value::text)::numeric)',
      median:
        'PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY (value::text)::numeric)',
    };

    const aggFunc = aggregationFunctions[aggregation];
    const valueFilter =
      aggregation !== 'count' ? "AND value::text ~ '^[0-9]+\\.?[0-9]*$'" : '';

    const query = `
      SELECT 
        ${timeGroup} as period,
        ${aggFunc} as value,
        COUNT(*) as count
      FROM entries
      WHERE ${conditions.join(' AND ')} ${valueFilter}
      GROUP BY ${timeGroup}
      ORDER BY period
    `;

    try {
      const result = await this.db.query(query, params);

      const data = result.rows.map(row => ({
        period: row.period,
        value: parseFloat(row.value) || 0,
        count: parseInt(row.count) || 0,
      }));

      // Fill gaps if requested
      if (fillGaps && dateFrom && dateTo && data.length > 0) {
        return this.fillTimeGaps(data, period, dateFrom, dateTo, timezone);
      }

      return data;
    } catch (error) {
      throw new Error(`Failed to get aggregated entries: ${error}`);
    }
  }

  /**
   * Get entry timeline across multiple metrics
   */
  async getEntryTimeline(
    userId: string,
    metricIds: string[],
    dateFrom?: Date,
    dateTo?: Date,
    resolution: 'hour' | 'day' | 'week' | 'month' = 'day',
    timezone: string = 'UTC',
    limit: number = 1000,
    offset: number = 0
  ): Promise<{
    timeline: Array<{
      timestamp: Date;
      entries: Array<{
        metricId: string;
        value: EntryValue;
        metadata?: EntryMetadata;
      }>;
    }>;
    total: number;
    hasMore: boolean;
  }> {
    const conditions = ['e.user_id = $1', 'e.deleted_at IS NULL'];
    const params: any[] = [userId];
    let paramCount = 2;

    if (metricIds.length > 0) {
      conditions.push(`e.metric_id = ANY($${paramCount++})`);
      params.push(metricIds);
    }

    if (dateFrom) {
      conditions.push(`e.timestamp >= $${paramCount++}`);
      params.push(dateFrom);
    }

    if (dateTo) {
      conditions.push(`e.timestamp <= $${paramCount++}`);
      params.push(dateTo);
    }

    // Group by resolution
    const timeGroups = {
      hour: `DATE_TRUNC('hour', e.timestamp AT TIME ZONE $${paramCount++})`,
      day: `DATE_TRUNC('day', e.timestamp AT TIME ZONE $${paramCount++})`,
      week: `DATE_TRUNC('week', e.timestamp AT TIME ZONE $${paramCount++})`,
      month: `DATE_TRUNC('month', e.timestamp AT TIME ZONE $${paramCount++})`,
    };

    params.push(timezone);
    const timeGroup = timeGroups[resolution];

    // Count query
    const countQuery = `
      SELECT COUNT(DISTINCT ${timeGroup}) as total
      FROM entries e
      WHERE ${conditions.join(' AND ')}
    `;

    // Data query
    const dataQuery = `
      SELECT 
        ${timeGroup} as time_period,
        JSON_AGG(
          JSON_BUILD_OBJECT(
            'metricId', e.metric_id,
            'value', e.value::jsonb,
            'metadata', e.metadata::jsonb
          )
          ORDER BY e.timestamp
        ) as entries
      FROM entries e
      WHERE ${conditions.join(' AND ')}
      GROUP BY ${timeGroup}
      ORDER BY time_period DESC
      LIMIT $${paramCount++} OFFSET $${paramCount++}
    `;

    params.push(limit, offset);

    try {
      const [countResult, dataResult] = await Promise.all([
        this.db.query(countQuery, params.slice(0, -2)),
        this.db.query(dataQuery, params),
      ]);

      const total = parseInt(countResult.rows[0]?.total || 0);
      const timeline = dataResult.rows.map(row => ({
        timestamp: new Date(row.time_period),
        entries: row.entries.map((entry: any) => ({
          metricId: entry.metricId,
          value: entry.value,
          metadata: entry.metadata,
        })),
      }));

      const hasMore = offset + limit < total;

      return { timeline, total, hasMore };
    } catch (error) {
      throw new Error(`Failed to get entry timeline: ${error}`);
    }
  }

  /**
   * Search entries by text content
   */
  async searchEntries(
    userId: string,
    query: string,
    metricIds?: string[],
    dateFrom?: Date,
    dateTo?: Date,
    limit: number = 50,
    offset: number = 0
  ): Promise<{
    entries: Entry[];
    total: number;
    hasMore: boolean;
  }> {
    const conditions = ['e.user_id = $1', 'e.deleted_at IS NULL'];
    const params: any[] = [userId];
    let paramCount = 2;

    // Add text search condition
    conditions.push(`(
      e.value::text ILIKE $${paramCount++} OR
      e.metadata->>'notes' ILIKE $${paramCount++} OR
      e.metadata->>'tags' ILIKE $${paramCount++}
    )`);
    const searchPattern = `%${query}%`;
    params.push(searchPattern, searchPattern, searchPattern);

    if (metricIds && metricIds.length > 0) {
      conditions.push(`e.metric_id = ANY($${paramCount++})`);
      params.push(metricIds);
    }

    if (dateFrom) {
      conditions.push(`e.timestamp >= $${paramCount++}`);
      params.push(dateFrom);
    }

    if (dateTo) {
      conditions.push(`e.timestamp <= $${paramCount++}`);
      params.push(dateTo);
    }

    // Count query
    const countQuery = `
      SELECT COUNT(*) as total
      FROM entries e
      WHERE ${conditions.join(' AND ')}
    `;

    // Data query with relevance scoring
    const dataQuery = `
      SELECT e.*,
        CASE 
          WHEN e.value::text ILIKE $2 THEN 3
          WHEN e.metadata->>'notes' ILIKE $3 THEN 2
          WHEN e.metadata->>'tags' ILIKE $4 THEN 1
          ELSE 0
        END as relevance_score
      FROM entries e
      WHERE ${conditions.join(' AND ')}
      ORDER BY relevance_score DESC, e.timestamp DESC
      LIMIT $${paramCount++} OFFSET $${paramCount++}
    `;

    params.push(limit, offset);

    try {
      const [countResult, dataResult] = await Promise.all([
        this.db.query(countQuery, params.slice(0, -2)),
        this.db.query(dataQuery, params),
      ]);

      const total = parseInt(countResult.rows[0].total);
      const entries = dataResult.rows.map(row => this.mapRowToEntry(row));
      const hasMore = offset + limit < total;

      return { entries, total, hasMore };
    } catch (error) {
      throw new Error(`Failed to search entries: ${error}`);
    }
  }

  /**
   * Get entry correlation between two metrics
   */
  async getEntryCorrelation(
    userId: string,
    metric1Id: string,
    metric2Id: string,
    dateFrom?: Date,
    dateTo?: Date,
    method: 'pearson' | 'spearman' | 'kendall' = 'pearson'
  ): Promise<{
    correlation: number;
    pValue: number;
    sampleSize: number;
    method: string;
  }> {
    const conditions = [
      'e1.user_id = $1',
      'e1.deleted_at IS NULL',
      'e2.deleted_at IS NULL',
    ];
    const params: any[] = [userId];
    let paramCount = 2;

    if (dateFrom) {
      conditions.push(
        `e1.timestamp >= $${paramCount++} AND e2.timestamp >= $${paramCount - 1}`
      );
      params.push(dateFrom);
    }

    if (dateTo) {
      conditions.push(
        `e1.timestamp <= $${paramCount++} AND e2.timestamp <= $${paramCount - 1}`
      );
      params.push(dateTo);
    }

    // Join entries by timestamp windows (within 1 hour of each other)
    const query = `
      SELECT 
        (e1.value::text)::numeric as value1,
        (e2.value::text)::numeric as value2
      FROM entries e1
      JOIN entries e2 ON 
        e1.user_id = e2.user_id AND
        ABS(EXTRACT(EPOCH FROM (e1.timestamp - e2.timestamp))) <= 3600
      WHERE ${conditions.join(' AND ')}
        AND e1.metric_id = $${paramCount++}
        AND e2.metric_id = $${paramCount++}
        AND e1.value::text ~ '^[0-9]+\\.?[0-9]*$'
        AND e2.value::text ~ '^[0-9]+\\.?[0-9]*$'
      ORDER BY e1.timestamp
    `;

    params.push(metric1Id, metric2Id);

    try {
      const result = await this.db.query(query, params);

      if (result.rows.length < 3) {
        return {
          correlation: 0,
          pValue: 1,
          sampleSize: result.rows.length,
          method,
        };
      }

      // Calculate correlation based on method
      const values1 = result.rows.map(row => row.value1);
      const values2 = result.rows.map(row => row.value2);

      const correlation = this.calculateCorrelation(values1, values2, method);
      const pValue = this.calculatePValue(correlation, result.rows.length);

      return {
        correlation,
        pValue,
        sampleSize: result.rows.length,
        method,
      };
    } catch (error) {
      throw new Error(`Failed to calculate correlation: ${error}`);
    }
  }

  /**
   * Validate create entry input
   */
  private validateCreateEntryInput(input: CreateEntryInput): CreateEntryInput {
    const schema = z.object({
      metricId: z.string().uuid('Invalid metric ID'),
      value: entryValueSchema,
      timestamp: z.date().optional(),
      metadata: entryMetadataSchema.optional(),
    });

    return schema.parse(input);
  }

  /**
   * Validate update entry input
   */
  private validateUpdateEntryInput(input: UpdateEntryInput): UpdateEntryInput {
    const schema = z
      .object({
        value: entryValueSchema.optional(),
        timestamp: z.date().optional(),
        metadata: entryMetadataSchema.optional(),
      })
      .refine(data => Object.keys(data).length > 0, {
        message: 'At least one field must be provided for update',
      });

    return schema.parse(input);
  }

  /**
   * Find duplicate entry
   */
  private async findDuplicateEntry(
    userId: string,
    metricId: string,
    timestamp: Date
  ): Promise<Entry | null> {
    // Check for entries within a 1-minute window to handle minor timestamp differences
    const startTime = new Date(timestamp.getTime() - 30000); // 30 seconds before
    const endTime = new Date(timestamp.getTime() + 30000); // 30 seconds after

    const query = `
      SELECT * FROM entries 
      WHERE user_id = $1 AND metric_id = $2 
        AND timestamp BETWEEN $3 AND $4 
        AND deleted_at IS NULL
      LIMIT 1
    `;

    try {
      const result = await this.db.query(query, [
        userId,
        metricId,
        startTime,
        endTime,
      ]);

      if (result.rows.length === 0) {
        return null;
      }

      return this.mapRowToEntry(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to check for duplicate entry: ${error}`);
    }
  }

  /**
   * Create entry without full validation (for bulk imports)
   */
  private async createEntryWithoutValidation(
    userId: string,
    input: CreateEntryInput
  ): Promise<Entry> {
    const timestamp = input.timestamp || new Date();

    const query = `
      INSERT INTO entries (
        user_id, metric_id, value, timestamp, metadata, created_at, updated_at
      ) VALUES (
        $1, $2, $3, $4, $5, NOW(), NOW()
      ) RETURNING *
    `;

    const values = [
      userId,
      input.metricId,
      JSON.stringify(input.value),
      timestamp,
      JSON.stringify(input.metadata || {}),
    ];

    try {
      const result = await this.db.query(query, values);
      return this.mapRowToEntry(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to create entry: ${error}`);
    }
  }

  /**
   * Update metric last entry timestamp
   */
  private async updateMetricLastEntry(
    metricId: string,
    timestamp: Date
  ): Promise<void> {
    const query = `
      UPDATE metrics 
      SET last_entry_at = GREATEST(last_entry_at, $1), updated_at = NOW()
      WHERE id = $2
    `;

    try {
      await this.db.query(query, [timestamp, metricId]);
    } catch (error) {
      // Don't fail entry creation if we can't update the metric
      console.warn(`Failed to update metric last_entry_at: ${error}`);
    }
  }

  /**
   * Find duplicate entry within a transaction
   */
  private async findDuplicateEntryInTransaction(
    client: any,
    userId: string,
    metricId: string,
    timestamp: Date
  ): Promise<Entry | null> {
    const startTime = new Date(timestamp.getTime() - 30000); // 30 seconds before
    const endTime = new Date(timestamp.getTime() + 30000); // 30 seconds after

    const query = `
      SELECT * FROM entries 
      WHERE user_id = $1 AND metric_id = $2 
        AND timestamp BETWEEN $3 AND $4 
        AND deleted_at IS NULL
      LIMIT 1
    `;

    try {
      const result = await this.db.query(query, [
        userId,
        metricId,
        startTime,
        endTime,
      ]);

      if (result.rows.length === 0) {
        return null;
      }

      return this.mapRowToEntry(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to check for duplicate entry: ${error}`);
    }
  }

  /**
   * Get entry within a transaction
   */
  private async getEntryInTransaction(
    client: any,
    userId: string,
    entryId: string
  ): Promise<Entry | null> {
    const query = `
      SELECT * FROM entries 
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
    `;

    try {
      const result = await this.db.query(query, [entryId, userId]);

      if (result.rows.length === 0) {
        return null;
      }

      return this.mapRowToEntry(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to get entry: ${error}`);
    }
  }

  /**
   * Update metric last entry timestamp within a transaction
   */
  private async updateMetricLastEntryInTransaction(
    client: any,
    metricId: string,
    timestamp: Date
  ): Promise<void> {
    const query = `
      UPDATE metrics 
      SET last_entry_at = GREATEST(COALESCE(last_entry_at, $1), $1), updated_at = NOW()
      WHERE id = $2
    `;

    try {
      await this.db.query(query, [timestamp, metricId]);
    } catch (error) {
      // Don't fail the transaction if we can't update the metric
      console.warn(`Failed to update metric last_entry_at: ${error}`);
    }
  }

  /**
   * Fill gaps in time series data
   */
  private fillTimeGaps(
    data: Array<{ period: string; value: number; count: number }>,
    period: 'hour' | 'day' | 'week' | 'month' | 'quarter' | 'year',
    dateFrom: Date,
    dateTo: Date,
    timezone: string
  ): Array<{ period: string; value: number; count: number }> {
    const result = [...data];
    const dataMap = new Map(data.map(d => [d.period, d]));

    // Calculate period increment
    const increments = {
      hour: 60 * 60 * 1000,
      day: 24 * 60 * 60 * 1000,
      week: 7 * 24 * 60 * 60 * 1000,
      month: 30 * 24 * 60 * 60 * 1000, // Approximate
      quarter: 90 * 24 * 60 * 60 * 1000, // Approximate
      year: 365 * 24 * 60 * 60 * 1000, // Approximate
    };

    const increment = increments[period];
    let current = new Date(dateFrom);

    while (current <= dateTo) {
      const periodKey = current.toISOString();

      if (!dataMap.has(periodKey)) {
        result.push({
          period: periodKey,
          value: 0,
          count: 0,
        });
      }

      current = new Date(current.getTime() + increment);
    }

    // Sort by period
    return result.sort((a, b) => a.period.localeCompare(b.period));
  }

  /**
   * Calculate correlation coefficient
   */
  private calculateCorrelation(
    values1: number[],
    values2: number[],
    method: 'pearson' | 'spearman' | 'kendall'
  ): number {
    if (values1.length !== values2.length || values1.length < 2) {
      return 0;
    }

    switch (method) {
      case 'pearson':
        return this.pearsonCorrelation(values1, values2);
      case 'spearman':
        return this.spearmanCorrelation(values1, values2);
      case 'kendall':
        return this.kendallCorrelation(values1, values2);
      default:
        return 0;
    }
  }

  /**
   * Calculate Pearson correlation coefficient
   */
  private pearsonCorrelation(x: number[], y: number[]): number {
    const n = x.length;
    const sumX = x.reduce((a, b) => a + b, 0);
    const sumY = y.reduce((a, b) => a + b, 0);
    const sumXY = x.reduce((sum, xi, i) => sum + xi * y[i], 0);
    const sumX2 = x.reduce((sum, xi) => sum + xi * xi, 0);
    const sumY2 = y.reduce((sum, yi) => sum + yi * yi, 0);

    const numerator = n * sumXY - sumX * sumY;
    const denominator = Math.sqrt(
      (n * sumX2 - sumX * sumX) * (n * sumY2 - sumY * sumY)
    );

    return denominator === 0 ? 0 : numerator / denominator;
  }

  /**
   * Calculate Spearman rank correlation coefficient
   */
  private spearmanCorrelation(x: number[], y: number[]): number {
    const rankX = this.getRanks(x);
    const rankY = this.getRanks(y);
    return this.pearsonCorrelation(rankX, rankY);
  }

  /**
   * Calculate Kendall's tau correlation coefficient
   */
  private kendallCorrelation(x: number[], y: number[]): number {
    const n = x.length;
    let concordant = 0;
    let discordant = 0;

    for (let i = 0; i < n - 1; i++) {
      for (let j = i + 1; j < n; j++) {
        const signX = Math.sign(x[j] - x[i]);
        const signY = Math.sign(y[j] - y[i]);

        if (signX * signY > 0) {
          concordant++;
        } else if (signX * signY < 0) {
          discordant++;
        }
      }
    }

    return (concordant - discordant) / ((n * (n - 1)) / 2);
  }

  /**
   * Get ranks for Spearman correlation
   */
  private getRanks(values: number[]): number[] {
    const sorted = values
      .map((value, index) => ({ value, index }))
      .sort((a, b) => a.value - b.value);

    const ranks = new Array(values.length);

    for (let i = 0; i < sorted.length; i++) {
      ranks[sorted[i].index] = i + 1;
    }

    return ranks;
  }

  /**
   * Calculate p-value for correlation (simplified)
   */
  private calculatePValue(correlation: number, sampleSize: number): number {
    if (sampleSize < 3) return 1;

    // Simplified t-test for correlation significance
    const t =
      correlation *
      Math.sqrt((sampleSize - 2) / (1 - correlation * correlation));
    const df = sampleSize - 2;

    // Approximate p-value calculation (simplified)
    const absT = Math.abs(t);
    if (absT > 2.576) return 0.01; // 99% confidence
    if (absT > 1.96) return 0.05; // 95% confidence
    if (absT > 1.645) return 0.1; // 90% confidence
    return 0.5; // Not significant
  }

  /**
   * Map database row to Entry object
   */
  private mapRowToEntry(row: any, includeMetadata: boolean = true): Entry {
    return {
      id: row.id,
      userId: row.user_id,
      metricId: row.metric_id,
      value: JSON.parse(row.value),
      timestamp: new Date(row.timestamp),
      metadata: includeMetadata ? JSON.parse(row.metadata || '{}') : {},
      createdAt: new Date(row.created_at),
      updatedAt: new Date(row.updated_at),
      deletedAt: row.deleted_at ? new Date(row.deleted_at) : undefined,
    };
  }
}

// Global service instance
export const entriesService = new EntriesService();
