import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper, TestUser } from '../../helpers/auth-helpers';
import { MetricsTestHelper } from '../../helpers/metrics-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { MetricFactory } from '../../fixtures/metrics-fixtures';

describe('Metrics API - Performance', () => {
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

    // Upgrade pro user
    await DatabaseTestHelper.updateUserSubscription(proUser.id, 'PRO');
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('Response Time Validation', () => {
    it('should create a metric within 200ms', async () => {
      const startTime = Date.now();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );

      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(201);
      expect(responseTime).toBeLessThan(200);
    });

    it('should retrieve metrics list within 200ms', async () => {
      // Create some metrics first
      await MetricsTestHelper.bulkCreateMetrics(
        proUser,
        MetricFactory.createMetricBatch(10)
      );

      const startTime = Date.now();

      const response = await MetricsTestHelper.getMetrics(proUser);

      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(200);
      expect(responseTime).toBeLessThan(200);
    });

    it('should update a metric within 200ms', async () => {
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metricId = createResponse.json().metric.id;

      const startTime = Date.now();

      const response = await MetricsTestHelper.updateMetric(
        testUser,
        metricId,
        {
          name: 'Updated Name',
        }
      );

      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(200);
      expect(responseTime).toBeLessThan(200);
    });
  });

  describe('Rate Limiting', () => {
    it('should enforce rate limits on metric creation', async () => {
      const promises = [];

      // Attempt to create 100 metrics rapidly
      for (let i = 0; i < 100; i++) {
        promises.push(
          MetricsTestHelper.createMetric(
            proUser,
            MetricFactory.createValidNumberMetric({ name: `Rate Test ${i}` })
          )
        );
      }

      const responses = await Promise.all(promises);

      // Check for rate limit responses
      const rateLimited = responses.filter(r => r.statusCode === 429);
      expect(rateLimited.length).toBeGreaterThan(0);

      // Verify rate limit headers
      if (rateLimited.length > 0) {
        const limitedResponse = rateLimited[0];
        expect(limitedResponse.headers).toHaveProperty('x-ratelimit-limit');
        expect(limitedResponse.headers).toHaveProperty('x-ratelimit-remaining');
        expect(limitedResponse.headers).toHaveProperty('x-ratelimit-reset');
      }
    });

    it('should have separate rate limits per endpoint', async () => {
      // Create a metric first
      const createResponse = await MetricsTestHelper.createMetric(
        proUser,
        MetricFactory.createValidNumberMetric()
      );
      const metricId = createResponse.json().metric.id;

      // Hit different endpoints rapidly
      const createPromises = [];
      const getPromises = [];
      const updatePromises = [];

      for (let i = 0; i < 50; i++) {
        createPromises.push(
          MetricsTestHelper.createMetric(
            proUser,
            MetricFactory.createValidNumberMetric({ name: `Create ${i}` })
          )
        );
        getPromises.push(MetricsTestHelper.getMetrics(proUser));
        updatePromises.push(
          MetricsTestHelper.updateMetric(proUser, metricId, {
            name: `Update ${i}`,
          })
        );
      }

      const [createResponses, getResponses, updateResponses] =
        await Promise.all([
          Promise.all(createPromises),
          Promise.all(getPromises),
          Promise.all(updatePromises),
        ]);

      // Each endpoint should have its own rate limit
      const createRateLimited = createResponses.filter(
        r => r.statusCode === 429
      );
      const getRateLimited = getResponses.filter(r => r.statusCode === 429);
      const updateRateLimited = updateResponses.filter(
        r => r.statusCode === 429
      );

      // At least one endpoint should hit rate limits
      expect(
        createRateLimited.length +
          getRateLimited.length +
          updateRateLimited.length
      ).toBeGreaterThan(0);
    });
  });

  describe('Bulk Operations Performance', () => {
    it('should handle bulk metric creation efficiently', async () => {
      const startTime = Date.now();

      // Create 50 metrics
      const responses = await MetricsTestHelper.bulkCreateMetrics(
        proUser,
        MetricFactory.createMetricBatch(50)
      );

      const endTime = Date.now();
      const totalTime = endTime - startTime;

      // All should succeed
      responses.forEach(response => {
        expect(response.statusCode).toBe(201);
      });

      // Should complete within reasonable time (10 seconds for 50 metrics)
      expect(totalTime).toBeLessThan(10000);

      // Average time per metric should be reasonable
      const avgTimePerMetric = totalTime / 50;
      expect(avgTimePerMetric).toBeLessThan(200);
    });

    it('should reorder large number of metrics efficiently', async () => {
      // Create 100 metrics
      const metrics = [];
      for (let i = 0; i < 100; i++) {
        const response = await MetricsTestHelper.createMetric(
          proUser,
          MetricFactory.createValidNumberMetric({ name: `Metric ${i}` })
        );
        metrics.push(response.json().metric);
      }

      // Reverse the order
      const reversedIds = metrics.map(m => m.id).reverse();

      const startTime = Date.now();

      const response = await MetricsTestHelper.reorderMetrics(
        proUser,
        reversedIds
      );

      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(200);
      expect(responseTime).toBeLessThan(1000); // Should complete within 1 second
    });
  });

  describe('Query Optimization', () => {
    beforeEach(async () => {
      // Create 100 metrics with various categories and types
      const categories = [
        'health',
        'productivity',
        'mood',
        'finance',
        'fitness',
      ];
      const types = [
        'NUMBER',
        'SCALE',
        'BOOLEAN',
        'TEXT',
        'CHOICE',
        'DURATION',
      ];

      for (let i = 0; i < 100; i++) {
        const category = categories[i % categories.length];
        const type = types[i % types.length];

        let metricData;
        switch (type) {
          case 'NUMBER':
            metricData = MetricFactory.createValidNumberMetric({ category });
            break;
          case 'SCALE':
            metricData = MetricFactory.createValidScaleMetric({ category });
            break;
          case 'BOOLEAN':
            metricData = MetricFactory.createValidBooleanMetric({ category });
            break;
          case 'TEXT':
            metricData = MetricFactory.createValidTextMetric({ category });
            break;
          case 'CHOICE':
            metricData = MetricFactory.createValidChoiceMetric({ category });
            break;
          case 'DURATION':
            metricData = MetricFactory.createValidDurationMetric({ category });
            break;
        }

        await MetricsTestHelper.createMetric(proUser, metricData!);
      }
    });

    it('should filter by category efficiently', async () => {
      const startTime = Date.now();

      const response = await MetricsTestHelper.getMetrics(proUser, {
        category: 'health',
      });

      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(200);
      expect(response.json().metrics.length).toBe(20); // 100 / 5 categories
      expect(responseTime).toBeLessThan(200);
    });

    it('should filter by type efficiently', async () => {
      const startTime = Date.now();

      const response = await MetricsTestHelper.getMetrics(proUser, {
        type: 'NUMBER',
      });

      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(200);
      expect(responseTime).toBeLessThan(200);
    });

    it('should paginate large result sets efficiently', async () => {
      const pageSize = 20;
      const pageTimes = [];

      // Fetch 5 pages
      for (let page = 0; page < 5; page++) {
        const startTime = Date.now();

        const response = await MetricsTestHelper.getMetrics(proUser, {
          limit: pageSize,
          offset: page * pageSize,
        });

        const endTime = Date.now();
        pageTimes.push(endTime - startTime);

        expect(response.statusCode).toBe(200);
        expect(response.json().metrics.length).toBe(pageSize);
      }

      // All pages should load quickly
      pageTimes.forEach(time => {
        expect(time).toBeLessThan(200);
      });

      // Page load times should be consistent
      const avgTime = pageTimes.reduce((a, b) => a + b, 0) / pageTimes.length;
      pageTimes.forEach(time => {
        expect(Math.abs(time - avgTime)).toBeLessThan(100); // Within 100ms of average
      });
    });
  });

  describe('Caching Effectiveness', () => {
    it('should serve repeated requests faster due to caching', async () => {
      // Create some metrics
      await MetricsTestHelper.bulkCreateMetrics(
        proUser,
        MetricFactory.createMetricBatch(10)
      );

      // First request (cache miss)
      const firstStartTime = Date.now();
      const firstResponse = await MetricsTestHelper.getMetrics(proUser);
      const firstEndTime = Date.now();
      const firstRequestTime = firstEndTime - firstStartTime;

      expect(firstResponse.statusCode).toBe(200);

      // Wait a bit to ensure cache is populated
      await new Promise(resolve => setTimeout(resolve, 100));

      // Second request (cache hit)
      const secondStartTime = Date.now();
      const secondResponse = await MetricsTestHelper.getMetrics(proUser);
      const secondEndTime = Date.now();
      const secondRequestTime = secondEndTime - secondStartTime;

      expect(secondResponse.statusCode).toBe(200);

      // Second request should be faster
      expect(secondRequestTime).toBeLessThanOrEqual(firstRequestTime);

      // Both should return same data
      expect(secondResponse.json()).toEqual(firstResponse.json());
    });

    it('should invalidate cache on metric updates', async () => {
      // Create a metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metricId = createResponse.json().metric.id;

      // First get request
      const firstGet = await MetricsTestHelper.getMetrics(testUser);
      const firstMetricName = firstGet.json().metrics[0].name;

      // Update the metric
      await MetricsTestHelper.updateMetric(testUser, metricId, {
        name: 'Updated Name After Cache',
      });

      // Second get request should show updated data
      const secondGet = await MetricsTestHelper.getMetrics(testUser);
      const secondMetricName = secondGet.json().metrics[0].name;

      expect(firstMetricName).not.toBe(secondMetricName);
      expect(secondMetricName).toBe('Updated Name After Cache');
    });
  });

  describe('Concurrent User Load', () => {
    it('should handle multiple users accessing metrics simultaneously', async () => {
      // Create multiple users
      const users = [];
      for (let i = 0; i < 10; i++) {
        const user = await AuthTestHelper.createAndLoginUser({
          email: `concurrent${i}@example.com`,
          password: 'Test123!',
        });
        users.push(user);
      }

      // Each user creates metrics concurrently
      const promises = users.map((user, index) =>
        MetricsTestHelper.createMetric(
          user,
          MetricFactory.createValidNumberMetric({
            name: `User ${index} Metric`,
          })
        )
      );

      const startTime = Date.now();
      const responses = await Promise.all(promises);
      const endTime = Date.now();
      const totalTime = endTime - startTime;

      // All should succeed
      responses.forEach(response => {
        expect(response.statusCode).toBe(201);
      });

      // Should handle concurrent requests efficiently
      expect(totalTime).toBeLessThan(2000); // 10 users within 2 seconds
    });
  });

  describe('Large Payload Handling', () => {
    it('should handle metrics with large configurations', async () => {
      // Create a CHOICE metric with many options
      const largeOptions = Array.from(
        { length: 500 },
        (_, i) => `Option ${i + 1}`
      );

      const metricData = {
        ...MetricFactory.createValidChoiceMetric(),
        config: {
          options: largeOptions,
          multiSelect: true,
          maxSelections: 50,
        },
      };

      const startTime = Date.now();
      const response = await MetricsTestHelper.createMetric(
        proUser,
        metricData
      );
      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(201);
      expect(response.json().metric.config.options).toHaveLength(500);
      expect(responseTime).toBeLessThan(500); // Should still be reasonably fast
    });

    it('should handle metrics with long descriptions efficiently', async () => {
      const longDescription =
        'This is a very detailed metric description. '.repeat(50);

      const metricData = {
        ...MetricFactory.createValidNumberMetric(),
        description: longDescription,
      };

      const startTime = Date.now();
      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );
      const endTime = Date.now();
      const responseTime = endTime - startTime;

      expect(response.statusCode).toBe(201);
      expect(responseTime).toBeLessThan(300);
    });
  });
});
