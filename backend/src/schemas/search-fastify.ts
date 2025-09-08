import { z } from 'zod';
import {
  uuidSchema,
  nameSchema,
  descriptionSchema,
  paginationQuerySchema,
  dateStringSchema,
} from './common';

// =================== Request Schemas ===================

// Basic search query parameters schema
export const basicSearchQuerySchema = z.object({
  q: z.string().min(1).max(500).optional(),
  metricIds: z.array(z.uuid()).optional(),
  tags: z.array(z.string()).optional(),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  metricTypes: z.string().optional(),
  categories: z.string().optional(),
  minValue: z.coerce.number().optional(),
  maxValue: z.coerce.number().optional(),
  minConfidence: z.coerce.number().min(0).max(1).optional(),
  maxConfidence: z.coerce.number().min(0).max(1).optional(),
  sources: z.string().optional(),
  hasLocation: z.coerce.boolean().optional(),
  hasNotes: z.coerce.boolean().optional(),
  sortBy: z.enum(['relevance', 'timestamp', 'createdAt']).default('relevance'),
  sortOrder: z.enum(['asc', 'desc']).default('desc'),
  includeMetadata: z.coerce.boolean().default(false),
  fuzzySearch: z.coerce.boolean().default(false),
  highlightTerms: z.coerce.boolean().default(false),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

// Advanced search filters schema
export const searchFiltersSchema = z.object({
  query: z.string().max(500).optional(),
  metricIds: z.array(z.uuid()).optional(),
  tags: z.array(z.string()).optional(),
  dateFrom: z.date().optional(),
  dateTo: z.date().optional(),
  metricTypes: z.array(z.string()).optional(),
  categories: z.array(z.string()).optional(),
  valueRange: z
    .object({
      min: z.number().optional(),
      max: z.number().optional(),
    })
    .optional(),
  confidence: z
    .object({
      min: z.number().min(0).max(1).optional(),
      max: z.number().min(0).max(1).optional(),
    })
    .optional(),
  sources: z.array(z.string()).optional(),
  hasLocation: z.boolean().optional(),
  hasNotes: z.boolean().optional(),
});

// Advanced search options schema
export const searchOptionsSchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(50),
  offset: z.coerce.number().int().min(0).default(0),
  sortBy: z.enum(['relevance', 'timestamp', 'createdAt']).default('relevance'),
  sortOrder: z.enum(['asc', 'desc']).default('desc'),
  includeMetadata: z.boolean().default(false),
  fuzzySearch: z.boolean().default(false),
  highlightTerms: z.boolean().default(false),
});

// Advanced search body schema
export const advancedSearchBodySchema = z.object({
  filters: searchFiltersSchema,
  options: searchOptionsSchema,
});

// Save search body schema
export const saveSearchBodySchema = z.object({
  name: z.string().min(1).max(255),
  description: z.string().max(1000).optional(),
  filters: searchFiltersSchema,
  options: searchOptionsSchema,
  isPublic: z.boolean().default(false),
});

// Execute saved search params schema
export const executeSavedSearchParamsSchema = z.object({
  searchId: z.uuid(),
});

// Execute saved search query schema
export const executeSavedSearchQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).optional(),
  offset: z.coerce.number().int().min(0).optional(),
  overrideFilters: z.string().optional(),
});

// Search by date range query schema
export const searchByDateRangeQuerySchema = z.object({
  dateFrom: z.date(),
  dateTo: z.date(),
  metricIds: z.array(z.uuid()).optional(),
  includeMetadata: z.coerce.boolean().default(false),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

// Search by tags query schema
export const searchByTagsQuerySchema = z.object({
  tags: z.array(z.string()),
  matchAll: z.coerce.boolean().default(false),
  includeMetadata: z.coerce.boolean().default(false),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

// Tag suggestions query schema
export const tagSuggestionsQuerySchema = z.object({
  partial: z.string().min(1).max(50),
  limit: z.coerce.number().int().min(1).max(20).default(10),
});

// =================== Response Schemas ===================

// Search entry response schema
export const searchEntrySchema = z.object({
  id: z.uuid(),
  userId: z.uuid(),
  metricId: z.uuid(),
  value: z.any(),
  timestamp: z.date(),
  metadata: z.record(z.string(), z.any()).optional(),
  createdAt: z.date(),
  updatedAt: z.date(),
});

// Metric info response schema
export const metricInfoSchema = z.object({
  id: z.uuid(),
  name: z.string(),
  type: z.string(),
  category: z.string().optional(),
});

// Tag facet response schema
export const tagFacetSchema = z.object({
  tag: z.string(),
  count: z.number(),
});

// Metric facet response schema
export const metricFacetSchema = z.object({
  metricId: z.uuid(),
  name: z.string(),
  count: z.number(),
});

// Category facet response schema
export const categoryFacetSchema = z.object({
  category: z.string(),
  count: z.number(),
});

// Search facets response schema
export const searchFacetsSchema = z.object({
  tags: z.array(tagFacetSchema).optional(),
  metrics: z.array(metricFacetSchema).optional(),
  categories: z.array(categoryFacetSchema).optional(),
});

// Basic search result response schema
export const basicSearchResultSchema = z.object({
  entries: z.array(searchEntrySchema),
  metrics: z.array(metricInfoSchema),
  total: z.number(),
  hasMore: z.boolean(),
  searchTime: z.number(),
  suggestions: z.array(z.string()).optional(),
  facets: searchFacetsSchema.optional(),
});

// Advanced search result response schema (same as basic)
export const advancedSearchResultSchema = basicSearchResultSchema;

// Saved search response schema
export const savedSearchSchema = z.object({
  id: z.uuid(),
  name: z.string(),
  description: z.string().optional(),
  filters: z.record(z.string(), z.any()),
  options: z.record(z.string(), z.any()),
  createdAt: z.date(),
});

// Saved search list item schema
export const savedSearchListItemSchema = z.object({
  id: z.uuid(),
  name: z.string(),
  description: z.string().optional(),
  useCount: z.number(),
  lastUsed: z.date().nullable(),
  createdAt: z.date(),
});

// Saved searches list response schema
export const savedSearchesListSchema = z.object({
  savedSearches: z.array(savedSearchListItemSchema),
});

// Tag suggestion item schema
export const tagSuggestionSchema = z.object({
  tag: z.string(),
  count: z.number(),
});

// Tag suggestions response schema
export const tagSuggestionsResponseSchema = z.object({
  suggestions: z.array(tagSuggestionSchema),
});

// Error response schema
export const errorResponseSchema = z.object({
  error: z.string(),
  message: z.string(),
});
