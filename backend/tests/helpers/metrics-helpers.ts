import { makeRequest } from './test-server';
import { TestUser } from './auth-helpers';
import { CreateMetricInput, UpdateMetricInput, MetricType, METRIC_TYPES } from '../../src/services/metrics';

export interface TestMetric {
  id: string;
  userId: string;
  name: string;
  type: MetricType;
  config: any;
  isTemplate: boolean;
  category?: string;
  icon?: string;
  color: string;
  sortOrder: number;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
  deletedAt?: string;
}

export interface MetricsListResponse {
  metrics: TestMetric[];
  total: number;
}

/**
 * Metrics helper functions for tests
 */
export class MetricsTestHelper {
  /**
   * Create a new metric
   */
  static async createMetric(
    user: TestUser,
    metricData: CreateMetricInput
  ) {
    return makeRequest('POST', '/api/v1/metrics', {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${user.accessToken}`,
      },
      body: metricData,
    });
  }

  /**
   * Get all metrics for a user
   */
  static async getMetrics(
    user: TestUser,
    params: {
      includeInactive?: boolean;
      category?: string;
      type?: MetricType;
      limit?: number;
      offset?: number;
    } = {}
  ) {
    const queryParams = new URLSearchParams();
    Object.entries(params).forEach(([key, value]) => {
      if (value !== undefined) {
        queryParams.append(key, String(value));
      }
    });

    const queryString = queryParams.toString();
    const url = `/api/v1/metrics${queryString ? `?${queryString}` : ''}`;

    return makeRequest('GET', url, {
      headers: {
        Authorization: `Bearer ${user.accessToken}`,
      },
    });
  }

  /**
   * Get a specific metric by ID
   */
  static async getMetric(user: TestUser, metricId: string) {
    return makeRequest('GET', `/api/v1/metrics/${metricId}`, {
      headers: {
        Authorization: `Bearer ${user.accessToken}`,
      },
    });
  }

  /**
   * Update a metric
   */
  static async updateMetric(
    user: TestUser,
    metricId: string,
    updates: UpdateMetricInput
  ) {
    return makeRequest('PUT', `/api/v1/metrics/${metricId}`, {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${user.accessToken}`,
      },
      body: updates,
    });
  }

  /**
   * Delete a metric
   */
  static async deleteMetric(user: TestUser, metricId: string) {
    return makeRequest('DELETE', `/api/v1/metrics/${metricId}`, {
      headers: {
        Authorization: `Bearer ${user.accessToken}`,
      },
    });
  }

  /**
   * Create multiple metrics in bulk
   */
  static async bulkCreateMetrics(
    user: TestUser,
    metricsData: CreateMetricInput[]
  ) {
    const results = [];
    for (const metricData of metricsData) {
      const response = await this.createMetric(user, metricData);
      results.push(response);
    }
    return results;
  }

  /**
   * Get metric templates
   */
  static async getMetricTemplates(
    user: TestUser,
    params: { category?: string; featured?: boolean } = {}
  ) {
    const queryParams = new URLSearchParams();
    Object.entries(params).forEach(([key, value]) => {
      if (value !== undefined) {
        queryParams.append(key, String(value));
      }
    });

    const queryString = queryParams.toString();
    const url = `/api/v1/metrics/templates${queryString ? `?${queryString}` : ''}`;

    return makeRequest('GET', url, {
      headers: {
        Authorization: `Bearer ${user.accessToken}`,
      },
    });
  }

  /**
   * Create metric from template
   */
  static async createFromTemplate(
    user: TestUser,
    templateId: string,
    overrides: Partial<CreateMetricInput> = {}
  ) {
    return makeRequest('POST', '/api/v1/metrics/from-template', {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${user.accessToken}`,
      },
      body: { templateId, ...overrides },
    });
  }

  /**
   * Reorder metrics
   */
  static async reorderMetrics(
    user: TestUser,
    metricIds: string[]
  ) {
    return makeRequest('PUT', '/api/v1/metrics/reorder', {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${user.accessToken}`,
      },
      body: { metricIds },
    });
  }

  /**
   * Validate metric response structure
   */
  static validateMetricResponse(metric: any): asserts metric is TestMetric {
    const requiredFields = [
      'id',
      'userId',
      'name',
      'type',
      'config',
      'isTemplate',
      'color',
      'sortOrder',
      'isActive',
      'createdAt',
      'updatedAt',
    ];

    for (const field of requiredFields) {
      if (!(field in metric)) {
        throw new Error(`Missing required field: ${field}`);
      }
    }

    // Validate types
    if (typeof metric.id !== 'string') {
      throw new Error('Metric ID must be a string');
    }
    if (typeof metric.name !== 'string') {
      throw new Error('Metric name must be a string');
    }
    if (!METRIC_TYPES.includes(metric.type as MetricType)) {
      throw new Error(`Invalid metric type: ${metric.type}`);
    }
    if (typeof metric.config !== 'object') {
      throw new Error('Metric config must be an object');
    }
    if (typeof metric.isActive !== 'boolean') {
      throw new Error('Metric isActive must be a boolean');
    }
  }
}