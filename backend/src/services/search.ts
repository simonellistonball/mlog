import { Pool } from 'pg';
import { z } from 'zod';
import { DatabaseService, db as databaseService } from '../services/database';
import { entriesService, type Entry } from './entries';
import { metricsService, type Metric } from './metrics';

export interface SearchFilters {
  query?: string;
  metricIds?: string[];
  tags?: string[];
  dateFrom?: Date;
  dateTo?: Date;
  metricTypes?: string[];
  categories?: string[];
  valueRange?: {
    min?: number;
    max?: number;
  };
  confidence?: {
    min?: number;
    max?: number;
  };
  sources?: string[];
  hasLocation?: boolean;
  hasNotes?: boolean;
}

export interface SearchOptions {
  limit?: number;
  offset?: number;
  sortBy?: 'relevance' | 'timestamp' | 'createdAt';
  sortOrder?: 'asc' | 'desc';
  includeMetadata?: boolean;
  fuzzySearch?: boolean;
  highlightTerms?: boolean;
}

export interface SearchResult {
  entries: Entry[];
  metrics: Metric[];
  total: number;
  hasMore: boolean;
  searchTime: number;
  suggestions?: string[];
  facets?: {
    tags: Array<{ tag: string; count: number }>;
    metrics: Array<{ metricId: string; name: string; count: number }>;
    categories: Array<{ category: string; count: number }>;
    dateRanges: Array<{ range: string; count: number }>;
  };
}

export interface SavedSearch {
  id: string;
  userId: string;
  name: string;
  description?: string;
  filters: SearchFilters;
  options: SearchOptions;
  createdAt: Date;
  updatedAt: Date;
  lastUsed?: Date;
  useCount: number;
}

export class SearchService {
  private db: DatabaseService;

  constructor() {
    this.db = databaseService;
  }

  /**
   * Perform a comprehensive search across entries and metrics
   */
  async search(
    userId: string,
    filters: SearchFilters = {},
    options: SearchOptions = {}
  ): Promise<SearchResult> {
    const startTime = Date.now();
    const {
      limit = 50,
      offset = 0,
      sortBy = 'relevance',
      sortOrder = 'desc',
      includeMetadata = false,
      fuzzySearch = false,
      highlightTerms = false,
    } = options;

    // Build the search query
    const conditions: string[] = ['e.user_id = $1', 'e.deleted_at IS NULL'];
    const params: any[] = [userId];
    let paramCount = 2;

    // Text search with full-text search capabilities
    if (filters.query) {
      if (fuzzySearch) {
        // Use PostgreSQL trigram similarity for fuzzy search
        conditions.push(`(
          SIMILARITY(e.value::text, $${paramCount++}) > 0.1 OR
          SIMILARITY(e.metadata->>'notes', $${paramCount++}) > 0.1 OR
          SIMILARITY(array_to_string(ARRAY(SELECT jsonb_array_elements_text(e.metadata->'tags')), ' '), $${paramCount++}) > 0.1 OR
          e.value::text % $${paramCount++} OR
          e.metadata->>'notes' % $${paramCount++}
        )`);
        params.push(
          filters.query,
          filters.query,
          filters.query,
          filters.query,
          filters.query
        );
      } else {
        // Use full-text search with ranking
        const tsQuery = this.buildTsQuery(filters.query);
        conditions.push(`(
          to_tsvector('english', COALESCE(e.value::text, '')) @@ to_tsquery('english', $${paramCount++}) OR
          to_tsvector('english', COALESCE(e.metadata->>'notes', '')) @@ to_tsquery('english', $${paramCount++}) OR
          to_tsvector('english', array_to_string(ARRAY(SELECT jsonb_array_elements_text(e.metadata->'tags')), ' ')) @@ to_tsquery('english', $${paramCount++})
        )`);
        params.push(tsQuery, tsQuery, tsQuery);
      }
    }

    // Metric filters
    if (filters.metricIds && filters.metricIds.length > 0) {
      conditions.push(`e.metric_id = ANY($${paramCount++})`);
      params.push(filters.metricIds);
    }

    // Date range filters
    if (filters.dateFrom) {
      conditions.push(`e.timestamp >= $${paramCount++}`);
      params.push(filters.dateFrom);
    }

    if (filters.dateTo) {
      conditions.push(`e.timestamp <= $${paramCount++}`);
      params.push(filters.dateTo);
    }

    // Tag filters
    if (filters.tags && filters.tags.length > 0) {
      conditions.push(`e.metadata->'tags' ?| $${paramCount++}`);
      params.push(filters.tags);
    }

    // Metric type filters (requires join with metrics table)
    if (filters.metricTypes && filters.metricTypes.length > 0) {
      conditions.push(`m.type = ANY($${paramCount++})`);
      params.push(filters.metricTypes);
    }

    // Category filters
    if (filters.categories && filters.categories.length > 0) {
      conditions.push(`m.category = ANY($${paramCount++})`);
      params.push(filters.categories);
    }

    // Value range filters (for numeric values)
    if (filters.valueRange) {
      if (filters.valueRange.min !== undefined) {
        conditions.push(`(e.value::text)::numeric >= $${paramCount++}`);
        params.push(filters.valueRange.min);
      }
      if (filters.valueRange.max !== undefined) {
        conditions.push(`(e.value::text)::numeric <= $${paramCount++}`);
        params.push(filters.valueRange.max);
      }
    }

    // Confidence filters
    if (filters.confidence) {
      if (filters.confidence.min !== undefined) {
        conditions.push(
          `(e.metadata->>'confidence')::float >= $${paramCount++}`
        );
        params.push(filters.confidence.min);
      }
      if (filters.confidence.max !== undefined) {
        conditions.push(
          `(e.metadata->>'confidence')::float <= $${paramCount++}`
        );
        params.push(filters.confidence.max);
      }
    }

    // Source filters
    if (filters.sources && filters.sources.length > 0) {
      conditions.push(`e.metadata->>'source' = ANY($${paramCount++})`);
      params.push(filters.sources);
    }

    // Location filter
    if (filters.hasLocation !== undefined) {
      if (filters.hasLocation) {
        conditions.push(`e.metadata->'location' IS NOT NULL`);
      } else {
        conditions.push(`e.metadata->'location' IS NULL`);
      }
    }

    // Notes filter
    if (filters.hasNotes !== undefined) {
      if (filters.hasNotes) {
        conditions.push(
          `e.metadata->>'notes' IS NOT NULL AND e.metadata->>'notes' != ''`
        );
      } else {
        conditions.push(
          `(e.metadata->>'notes' IS NULL OR e.metadata->>'notes' = '')`
        );
      }
    }

    // Build ORDER BY clause
    let orderBy = 'e.timestamp DESC';
    if (sortBy === 'relevance' && filters.query) {
      if (fuzzySearch) {
        orderBy = `(
          GREATEST(
            SIMILARITY(e.value::text, $2),
            SIMILARITY(e.metadata->>'notes', $3),
            SIMILARITY(array_to_string(ARRAY(SELECT jsonb_array_elements_text(e.metadata->'tags')), ' '), $4)
          )
        ) DESC, e.timestamp DESC`;
      } else {
        orderBy = `(
          ts_rank(to_tsvector('english', COALESCE(e.value::text, '')), to_tsquery('english', $2)) +
          ts_rank(to_tsvector('english', COALESCE(e.metadata->>'notes', '')), to_tsquery('english', $3)) +
          ts_rank(to_tsvector('english', array_to_string(ARRAY(SELECT jsonb_array_elements_text(e.metadata->'tags')), ' ')), to_tsquery('english', $4))
        ) DESC, e.timestamp DESC`;
      }
    } else if (sortBy === 'createdAt') {
      orderBy = `e.created_at ${sortOrder.toUpperCase()}`;
    } else if (sortBy === 'timestamp') {
      orderBy = `e.timestamp ${sortOrder.toUpperCase()}`;
    }

    // Count query
    const countQuery = `
      SELECT COUNT(*) as total
      FROM entries e
      LEFT JOIN metrics m ON e.metric_id = m.id
      WHERE ${conditions.join(' AND ')}
    `;

    // Main search query
    const selectFields = includeMetadata
      ? 'e.*, m.name as metric_name, m.type as metric_type, m.category as metric_category'
      : 'e.id, e.user_id, e.metric_id, e.value, e.timestamp, e.created_at, e.updated_at, m.name as metric_name, m.type as metric_type';

    const searchQuery = `
      SELECT ${selectFields}
      FROM entries e
      LEFT JOIN metrics m ON e.metric_id = m.id
      WHERE ${conditions.join(' AND ')}
      ORDER BY ${orderBy}
      LIMIT $${paramCount++} OFFSET $${paramCount++}
    `;

    params.push(limit, offset);

    try {
      // Execute search
      const [countResult, searchResult] = await Promise.all([
        this.db.query(countQuery, params.slice(0, -2)),
        this.db.query(searchQuery, params),
      ]);

      const total = parseInt(countResult.rows[0].total);
      const entries = searchResult.rows.map(row =>
        this.mapSearchRowToEntry(row, includeMetadata)
      );
      const hasMore = offset + limit < total;

      // Get unique metrics from results
      const metricMap = new Map<string, Metric>();
      searchResult.rows.forEach(row => {
        if (!metricMap.has(row.metric_id)) {
          metricMap.set(row.metric_id, {
            id: row.metric_id,
            name: row.metric_name,
            type: row.metric_type,
            category: row.metric_category,
          } as Metric);
        }
      });

      const metrics = Array.from(metricMap.values());

      // Get search facets if no specific filters applied
      const facets = await this.getSearchFacets(
        userId,
        filters,
        conditions.slice(0, -2),
        params.slice(0, -4)
      );

      // Generate search suggestions
      const suggestions = filters.query
        ? await this.getSearchSuggestions(userId, filters.query)
        : undefined;

      const searchTime = Date.now() - startTime;

      return {
        entries,
        metrics,
        total,
        hasMore,
        searchTime,
        suggestions,
        facets,
      };
    } catch (error) {
      throw new Error(`Search failed: ${error}`);
    }
  }

  /**
   * Get search facets for filtering
   */
  private async getSearchFacets(
    userId: string,
    filters: SearchFilters,
    baseConditions: string[],
    baseParams: any[]
  ): Promise<SearchResult['facets']> {
    try {
      const facetQueries = [
        // Tags facet
        `
          SELECT tag, COUNT(*) as count
          FROM (
            SELECT jsonb_array_elements_text(e.metadata->'tags') as tag
            FROM entries e
            LEFT JOIN metrics m ON e.metric_id = m.id
            WHERE ${baseConditions.join(' AND ')}
              AND e.metadata->'tags' IS NOT NULL
          ) tags
          GROUP BY tag
          ORDER BY count DESC
          LIMIT 20
        `,
        // Metrics facet
        `
          SELECT e.metric_id, m.name, COUNT(*) as count
          FROM entries e
          LEFT JOIN metrics m ON e.metric_id = m.id
          WHERE ${baseConditions.join(' AND ')}
          GROUP BY e.metric_id, m.name
          ORDER BY count DESC
          LIMIT 20
        `,
        // Categories facet
        `
          SELECT m.category, COUNT(*) as count
          FROM entries e
          LEFT JOIN metrics m ON e.metric_id = m.id
          WHERE ${baseConditions.join(' AND ')}
            AND m.category IS NOT NULL
          GROUP BY m.category
          ORDER BY count DESC
        `,
      ];

      const [tagsResult, metricsResult, categoriesResult] = await Promise.all(
        facetQueries.map(query => this.db.query(query, baseParams))
      );

      return {
        tags: tagsResult.rows.map(row => ({
          tag: row.tag,
          count: parseInt(row.count),
        })),
        metrics: metricsResult.rows.map(row => ({
          metricId: row.metric_id,
          name: row.name,
          count: parseInt(row.count),
        })),
        categories: categoriesResult.rows.map(row => ({
          category: row.category,
          count: parseInt(row.count),
        })),
        dateRanges: [], // Could implement date range facets
      };
    } catch (error) {
      console.warn('Failed to get search facets:', error);
      return { tags: [], metrics: [], categories: [], dateRanges: [] };
    }
  }

  /**
   * Get search suggestions based on query
   */
  private async getSearchSuggestions(
    userId: string,
    query: string
  ): Promise<string[]> {
    try {
      // Get common tags and terms
      const suggestionQuery = `
        SELECT DISTINCT tag
        FROM (
          SELECT jsonb_array_elements_text(metadata->'tags') as tag
          FROM entries
          WHERE user_id = $1 AND deleted_at IS NULL
            AND jsonb_array_elements_text(metadata->'tags') ILIKE $2
        ) tags
        ORDER BY tag
        LIMIT 10
      `;

      const result = await this.db.query(suggestionQuery, [
        userId,
        `%${query}%`,
      ]);
      return result.rows.map(row => row.tag);
    } catch (error) {
      console.warn('Failed to get search suggestions:', error);
      return [];
    }
  }

  /**
   * Save a search for later use
   */
  async saveSearch(
    userId: string,
    name: string,
    description: string | undefined,
    filters: SearchFilters,
    options: SearchOptions
  ): Promise<SavedSearch> {
    const query = `
      INSERT INTO saved_searches (
        user_id, name, description, filters, options, created_at, updated_at, use_count
      ) VALUES (
        $1, $2, $3, $4, $5, NOW(), NOW(), 0
      ) RETURNING *
    `;

    const values = [
      userId,
      name,
      description,
      JSON.stringify(filters),
      JSON.stringify(options),
    ];

    try {
      const result = await this.db.query(query, values);
      return this.mapRowToSavedSearch(result.rows[0]);
    } catch (error) {
      throw new Error(`Failed to save search: ${error}`);
    }
  }

  /**
   * Get saved searches for a user
   */
  async getSavedSearches(userId: string): Promise<SavedSearch[]> {
    const query = `
      SELECT * FROM saved_searches
      WHERE user_id = $1 AND deleted_at IS NULL
      ORDER BY last_used DESC NULLS LAST, use_count DESC, created_at DESC
    `;

    try {
      const result = await this.db.query(query, [userId]);
      return result.rows.map(row => this.mapRowToSavedSearch(row));
    } catch (error) {
      throw new Error(`Failed to get saved searches: ${error}`);
    }
  }

  /**
   * Execute a saved search
   */
  async executeSavedSearch(
    userId: string,
    savedSearchId: string,
    overrideOptions?: Partial<SearchOptions>
  ): Promise<SearchResult> {
    // Get the saved search
    const getQuery = `
      SELECT * FROM saved_searches
      WHERE id = $1 AND user_id = $2 AND deleted_at IS NULL
    `;

    try {
      const result = await this.db.query(getQuery, [savedSearchId, userId]);

      if (result.rows.length === 0) {
        throw new Error('Saved search not found');
      }

      const savedSearch = this.mapRowToSavedSearch(result.rows[0]);

      // Update usage statistics
      await this.db.query(
        'UPDATE saved_searches SET use_count = use_count + 1, last_used = NOW() WHERE id = $1',
        [savedSearchId]
      );

      // Execute the search with optional overrides
      const options = { ...savedSearch.options, ...overrideOptions };
      return await this.search(userId, savedSearch.filters, options);
    } catch (error) {
      throw new Error(`Failed to execute saved search: ${error}`);
    }
  }

  /**
   * Build PostgreSQL tsquery from search string
   */
  private buildTsQuery(query: string): string {
    // Clean and prepare the query for full-text search
    return query
      .trim()
      .split(/\s+/)
      .filter(term => term.length > 0)
      .map(term => {
        // Remove special characters and add prefix matching
        const cleanTerm = term.replace(/[^a-zA-Z0-9]/g, '');
        return cleanTerm.length > 0 ? `${cleanTerm}:*` : '';
      })
      .filter(term => term.length > 0)
      .join(' & ');
  }

  /**
   * Map search result row to Entry
   */
  private mapSearchRowToEntry(row: any, includeMetadata: boolean): Entry {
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

  /**
   * Map row to SavedSearch object
   */
  private mapRowToSavedSearch(row: any): SavedSearch {
    return {
      id: row.id,
      userId: row.user_id,
      name: row.name,
      description: row.description,
      filters: JSON.parse(row.filters),
      options: JSON.parse(row.options),
      createdAt: new Date(row.created_at),
      updatedAt: new Date(row.updated_at),
      lastUsed: row.last_used ? new Date(row.last_used) : undefined,
      useCount: row.use_count,
    };
  }
}

// Global service instance
export const searchService = new SearchService();
