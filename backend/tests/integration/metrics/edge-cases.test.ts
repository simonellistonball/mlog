import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper, TestUser } from '../../helpers/auth-helpers';
import { MetricsTestHelper } from '../../helpers/metrics-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import {
  MetricFactory,
  MetricEdgeCases,
} from '../../fixtures/metrics-fixtures';
import { MetricType } from '../../../src/services/metrics';

describe('Metrics API - Edge Cases', () => {
  let testUser: TestUser;
  let proUser: TestUser;

  beforeAll(async () => {
    await DatabaseTestHelper.waitForDatabase();
    await DatabaseTestHelper.waitForRedis();
  });

  beforeEach(async () => {
    await DatabaseTestHelper.fullCleanup();
    MetricFactory.reset();

    // Create test users
    testUser = await AuthTestHelper.createAndLoginUser({
      email: 'test@example.com',
      password: 'Sample123!',
    });

    proUser = await AuthTestHelper.createAndLoginUser({
      email: 'pro@example.com',
      password: 'Test123!',
    });

    // Upgrade pro user to PRO tier
    await DatabaseTestHelper.updateUserSubscription(proUser.id, 'PRO');
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('Metric Limits by Subscription Tier', () => {
    it('should enforce 5 metric limit for FREE users', async () => {
      // Create 5 metrics (the limit)
      for (let i = 0; i < 5; i++) {
        const response = await MetricsTestHelper.createMetric(
          testUser,
          MetricFactory.createValidNumberMetric({ name: `Metric ${i + 1}` })
        );
        expect(response.statusCode).toBe(201);
      }

      // Try to create 6th metric
      const response = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric({ name: 'Metric 6' })
      );

      expect(response.statusCode).toBe(403);
      expect(response.json().error).toContain('Metric limit reached');
    });

    it('should allow unlimited metrics for PRO users', async () => {
      // Create more than 5 metrics
      for (let i = 0; i < 10; i++) {
        const response = await MetricsTestHelper.createMetric(
          proUser,
          MetricFactory.createValidNumberMetric({ name: `Metric ${i + 1}` })
        );
        expect(response.statusCode).toBe(201);
      }

      // Verify all metrics were created
      const listResponse = await MetricsTestHelper.getMetrics(proUser);
      expect(listResponse.json().metrics).toHaveLength(10);
    });

    it('should count only active metrics towards limit', async () => {
      // Create 5 metrics
      const metrics = [];
      for (let i = 0; i < 5; i++) {
        const response = await MetricsTestHelper.createMetric(
          testUser,
          MetricFactory.createValidNumberMetric({ name: `Metric ${i + 1}` })
        );
        metrics.push(response.json().metric);
      }

      // Delete one metric
      await MetricsTestHelper.deleteMetric(testUser, metrics[0].id);

      // Should be able to create another metric
      const response = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric({ name: 'New Metric' })
      );
      expect(response.statusCode).toBe(201);
    });
  });

  describe('Unicode and Special Characters', () => {
    it('should handle unicode characters in metric names', async () => {
      const metricData = {
        ...MetricFactory.createValidNumberMetric(),
        name: MetricEdgeCases.unicodeName,
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      expect(response.json().metric.name).toBe(MetricEdgeCases.unicodeName);
    });

    MetricEdgeCases.specialCharNames.forEach(specialName => {
      it(`should handle special characters: ${specialName}`, async () => {
        const metricData = {
          ...MetricFactory.createValidNumberMetric(),
          name: specialName,
        };

        const response = await MetricsTestHelper.createMetric(
          testUser,
          metricData
        );

        expect(response.statusCode).toBe(201);
        expect(response.json().metric.name).toBe(specialName);
      });
    });

    it('should handle maximum length name', async () => {
      const metricData = {
        ...MetricFactory.createValidNumberMetric(),
        name: MetricEdgeCases.maxLengthName,
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      expect(response.json().metric.name).toBe(MetricEdgeCases.maxLengthName);
    });
  });

  describe('Extreme Numeric Values', () => {
    MetricEdgeCases.extremeNumberConfigs.forEach((config, index) => {
      it(`should handle extreme number config ${index + 1}`, async () => {
        const metricData = {
          ...MetricFactory.createValidNumberMetric(),
          config,
        };

        const response = await MetricsTestHelper.createMetric(
          testUser,
          metricData
        );

        expect(response.statusCode).toBe(201);
        expect(response.json().metric.config).toMatchObject(config);
      });
    });

    it('should handle very small step values for SCALE metrics', async () => {
      const metricData = {
        ...MetricFactory.createValidScaleMetric(),
        config: {
          min: 0,
          max: 1,
          step: 0.001,
        },
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      expect(response.json().metric.config.step).toBe(0.001);
    });
  });

  describe('Large Choice Options', () => {
    it('should handle metrics with many choice options', async () => {
      const metricData = {
        ...MetricFactory.createValidChoiceMetric(),
        config: {
          options: MetricEdgeCases.manyChoiceOptions,
          multiSelect: true,
          maxSelections: 10,
        },
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      expect(response.json().metric.config.options).toHaveLength(100);
    });
  });

  describe('Concurrent Operations', () => {
    it('should handle concurrent metric creation', async () => {
      const promises = [];
      for (let i = 0; i < 5; i++) {
        promises.push(
          MetricsTestHelper.createMetric(
            proUser,
            MetricFactory.createValidNumberMetric({ name: `Concurrent ${i}` })
          )
        );
      }

      const responses = await Promise.all(promises);

      // All should succeed
      responses.forEach(response => {
        expect(response.statusCode).toBe(201);
      });

      // Verify all were created
      const listResponse = await MetricsTestHelper.getMetrics(proUser);
      expect(listResponse.json().metrics).toHaveLength(5);
    });

    it('should handle concurrent updates to the same metric', async () => {
      // Create a metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metricId = createResponse.json().metric.id;

      // Concurrent updates
      const promises = [
        MetricsTestHelper.updateMetric(testUser, metricId, {
          name: 'Update 1',
        }),
        MetricsTestHelper.updateMetric(testUser, metricId, {
          name: 'Update 2',
        }),
        MetricsTestHelper.updateMetric(testUser, metricId, {
          name: 'Update 3',
        }),
      ];

      const responses = await Promise.all(promises);

      // All should succeed (last write wins)
      responses.forEach(response => {
        expect(response.statusCode).toBe(200);
      });

      // Get final state
      const getResponse = await MetricsTestHelper.getMetric(testUser, metricId);
      const finalName = getResponse.json().metric.name;
      expect(['Update 1', 'Update 2', 'Update 3']).toContain(finalName);
    });
  });

  describe('Null vs Undefined Handling', () => {
    it('should treat null values appropriately', async () => {
      const metricData = {
        name: 'Test Metric',
        type: 'NUMBER' as MetricType,
        config: {},
        category: null,
        icon: null,
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData as any
      );

      expect(response.statusCode).toBe(201);
      const metric = response.json().metric;
      expect(metric.category).toBeNull();
      expect(metric.icon).toBeNull();
    });

    it('should use defaults for undefined optional fields', async () => {
      const metricData = {
        name: 'Test Metric',
        type: 'NUMBER' as MetricType,
        // config, category, icon, color are undefined
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const metric = response.json().metric;
      expect(metric.config).toEqual({});
      expect(metric.color).toBe('#3B82F6'); // Default color
      expect(metric.sortOrder).toBe(0);
    });
  });

  describe('Empty Collections', () => {
    it('should handle empty tags array in future entry creation', async () => {
      const metricData = {
        ...MetricFactory.createValidNumberMetric(),
        tags: [], // For future use when creating entries
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData as any
      );

      expect(response.statusCode).toBe(201);
    });

    it('should handle metrics with no entries gracefully', async () => {
      // Create multiple metrics
      await MetricsTestHelper.bulkCreateMetrics(
        testUser,
        MetricFactory.createMetricBatch(3)
      );

      // Get metrics (all should have zero entries)
      const response = await MetricsTestHelper.getMetrics(testUser);

      expect(response.statusCode).toBe(200);
      expect(response.json().metrics).toHaveLength(3);
    });
  });

  describe('Timezone Considerations', () => {
    it('should handle metrics created in different timezones', async () => {
      // Update user timezone
      await DatabaseTestHelper.updateUserTimezone(
        testUser.id,
        'America/New_York'
      );

      const response = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );

      expect(response.statusCode).toBe(201);

      // Verify timestamps are in UTC
      const metric = response.json().metric;
      expect(new Date(metric.createdAt)).toBe(metric.createdAt);
      expect(new Date(metric.updatedAt)).toBe(metric.updatedAt);
    });
  });

  describe('Pagination Edge Cases', () => {
    beforeEach(async () => {
      // Create exactly 10 metrics
      await MetricsTestHelper.bulkCreateMetrics(
        proUser,
        MetricFactory.createMetricBatch(10)
      );
    });

    it('should handle offset beyond total count', async () => {
      const response = await MetricsTestHelper.getMetrics(proUser, {
        limit: 10,
        offset: 20, // Beyond total
      });

      expect(response.statusCode).toBe(200);
      expect(response.json().metrics).toHaveLength(0);
      expect(response.json().total).toBe(10);
    });

    it('should handle limit of 0', async () => {
      const response = await MetricsTestHelper.getMetrics(proUser, {
        limit: 0,
        offset: 0,
      });

      expect(response.statusCode).toBe(200);
      expect(response.json().metrics).toHaveLength(0);
      expect(response.json().total).toBe(10);
    });

    it('should handle very large limit values', async () => {
      const response = await MetricsTestHelper.getMetrics(proUser, {
        limit: 1000000,
        offset: 0,
      });

      expect(response.statusCode).toBe(200);
      expect(response.json().metrics).toHaveLength(10); // Only 10 exist
      expect(response.json().total).toBe(10);
    });
  });

  describe('Sort Order Edge Cases', () => {
    it('should handle negative sort order values', async () => {
      const metricData = {
        ...MetricFactory.createValidNumberMetric(),
        sortOrder: -1,
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(400);
      expect(response.json().details).toContain('sort');
    });

    it('should handle very large sort order values', async () => {
      const metricData = {
        ...MetricFactory.createValidNumberMetric(),
        sortOrder: 999999,
      };

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      expect(response.json().metric.sortOrder).toBe(999999);
    });

    it('should handle duplicate sort orders gracefully', async () => {
      // Create two metrics with same sort order
      const response1 = await MetricsTestHelper.createMetric(testUser, {
        ...MetricFactory.createValidNumberMetric(),
        name: 'Metric 1',
        sortOrder: 5,
      });

      const response2 = await MetricsTestHelper.createMetric(testUser, {
        ...MetricFactory.createValidNumberMetric(),
        name: 'Metric 2',
        sortOrder: 5,
      });

      expect(response1.statusCode).toBe(201);
      expect(response2.statusCode).toBe(201);

      // Both should exist with same sort order
      const listResponse = await MetricsTestHelper.getMetrics(testUser);
      const metrics = listResponse.json().metrics;
      expect(metrics).toHaveLength(2);
      expect(metrics.filter((m: any) => m.sortOrder === 5)).toHaveLength(2);
    });
  });
});
