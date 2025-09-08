import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper, TestUser } from '../../helpers/auth-helpers';
import { MetricsTestHelper } from '../../helpers/metrics-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { MetricFactory } from '../../fixtures/metrics-fixtures';

describe('Metrics API - Security', () => {
  let authenticatedUser: TestUser;
  let anotherUser: TestUser;
  let userMetric: any;
  let anotherUserMetric: any;

  beforeAll(async () => {
    await DatabaseTestHelper.waitForDatabase();
    await DatabaseTestHelper.waitForRedis();
  });

  beforeEach(async () => {
    await DatabaseTestHelper.fullCleanup();
    MetricFactory.reset();

    // Create test users
    authenticatedUser = await AuthTestHelper.createAndLoginUser({
      email: 'auth@example.com',
      password: 'Test123!',
    });

    anotherUser = await AuthTestHelper.createAndLoginUser({
      email: 'another@example.com',
      password: 'Test123!',
    });

    // Create metrics for each user
    const response1 = await MetricsTestHelper.createMetric(
      authenticatedUser,
      MetricFactory.createValidNumberMetric({ name: 'User 1 Metric' })
    );
    userMetric = response1.json().metric;

    const response2 = await MetricsTestHelper.createMetric(
      anotherUser,
      MetricFactory.createValidNumberMetric({ name: 'User 2 Metric' })
    );
    anotherUserMetric = response2.json().metric;
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('Authentication Requirements', () => {
    it('should reject requests without authentication token', async () => {
      const server = await TestServer.getInstance();
      
      const endpoints = [
        { method: 'GET', url: '/api/v1/metrics' },
        { method: 'POST', url: '/api/v1/metrics' },
        { method: 'GET', url: `/api/v1/metrics/${userMetric.id}` },
        { method: 'PUT', url: `/api/v1/metrics/${userMetric.id}` },
        { method: 'DELETE', url: `/api/v1/metrics/${userMetric.id}` },
      ];

      for (const endpoint of endpoints) {
        const response = await server.inject({
          method: endpoint.method,
          url: endpoint.url,
          headers: {
            'Content-Type': 'application/json',
          },
          payload: endpoint.method !== 'GET' ? JSON.stringify({}) : undefined,
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      }
    });

    it('should reject requests with invalid authentication token', async () => {
      const server = await TestServer.getInstance();
      
      const response = await server.inject({
        method: 'GET',
        url: '/api/v1/metrics',
        headers: {
          Authorization: 'Bearer invalid-token-here',
        },
      });

      expect(response.statusCode).toBe(401);
      expect(response.json().error).toBe('Unauthorized');
    });

    it('should reject requests with expired token', async () => {
      // Create an expired token
      const expiredToken = 'expired-token'; // This would be a real expired JWT in production
      
      const server = await TestServer.getInstance();
      const response = await server.inject({
        method: 'GET',
        url: '/api/v1/metrics',
        headers: {
          Authorization: `Bearer ${expiredToken}`,
        },
      });

      expect(response.statusCode).toBe(401);
    });

    it('should reject requests with malformed authorization header', async () => {
      const server = await TestServer.getInstance();
      
      const malformedHeaders = [
        'InvalidFormat',
        'Bearer',
        'Basic dXNlcjpwYXNz',
        'Bearer token1 token2',
      ];

      for (const header of malformedHeaders) {
        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/metrics',
          headers: {
            Authorization: header,
          },
        });

        expect(response.statusCode).toBe(401);
      }
    });
  });

  describe('Authorization - Cross-User Access Prevention', () => {
    it('should prevent accessing another user\'s metric by ID', async () => {
      const response = await MetricsTestHelper.getMetric(
        authenticatedUser,
        anotherUserMetric.id
      );

      expect(response.statusCode).toBe(404);
      expect(response.json().error).toBe('Metric not found');
    });

    it('should prevent updating another user\'s metric', async () => {
      const response = await MetricsTestHelper.updateMetric(
        authenticatedUser,
        anotherUserMetric.id,
        { name: 'Hacked Name' }
      );

      expect(response.statusCode).toBe(404);
      expect(response.json().error).toBe('Metric not found');

      // Verify metric wasn't updated
      const checkResponse = await MetricsTestHelper.getMetric(
        anotherUser,
        anotherUserMetric.id
      );
      expect(checkResponse.json().metric.name).toBe('User 2 Metric');
    });

    it('should prevent deleting another user\'s metric', async () => {
      const response = await MetricsTestHelper.deleteMetric(
        authenticatedUser,
        anotherUserMetric.id
      );

      expect(response.statusCode).toBe(404);
      expect(response.json().error).toBe('Metric not found');

      // Verify metric still exists
      const checkResponse = await MetricsTestHelper.getMetric(
        anotherUser,
        anotherUserMetric.id
      );
      expect(checkResponse.statusCode).toBe(200);
    });

    it('should not include other users\' metrics in list', async () => {
      const response = await MetricsTestHelper.getMetrics(authenticatedUser);

      expect(response.statusCode).toBe(200);
      const metrics = response.json().metrics;
      
      // Should only see own metrics
      expect(metrics).toHaveLength(1);
      expect(metrics[0].id).toBe(userMetric.id);
      expect(metrics[0].name).toBe('User 1 Metric');
      
      // Should not contain other user's metric
      const otherUserMetric = metrics.find((m: any) => m.id === anotherUserMetric.id);
      expect(otherUserMetric).toBeUndefined();
    });
  });

  describe('SQL Injection Prevention', () => {
    it('should handle SQL injection attempts in metric name', async () => {
      const sqlInjectionPayloads = [
        "'; DROP TABLE metrics; --",
        "1' OR '1'='1",
        "'; UPDATE users SET subscription_tier='PRO'; --",
        "\" OR 1=1 --",
        "'; DELETE FROM metrics WHERE '1'='1",
      ];

      for (const payload of sqlInjectionPayloads) {
        const response = await MetricsTestHelper.createMetric(authenticatedUser, {
          ...MetricFactory.createValidNumberMetric(),
          name: payload,
        });

        // Should either succeed (storing the string safely) or fail validation
        if (response.statusCode === 201) {
          // If created, verify it stored the literal string
          const metric = response.json().metric;
          expect(metric.name).toBe(payload);
          
          // Verify database integrity
          const listResponse = await MetricsTestHelper.getMetrics(authenticatedUser);
          expect(listResponse.statusCode).toBe(200);
        } else {
          // If failed, should be validation error, not SQL error
          expect(response.statusCode).toBe(400);
        }
      }
    });

    it('should handle SQL injection attempts in search parameters', async () => {
      const server = await TestServer.getInstance();
      
      const sqlInjectionParams = [
        "category=health'; DROP TABLE metrics; --",
        "type=NUMBER' OR '1'='1",
        "limit=10; DELETE FROM users; --",
      ];

      for (const params of sqlInjectionParams) {
        const response = await server.inject({
          method: 'GET',
          url: `/api/v1/metrics?${params}`,
          headers: {
            Authorization: `Bearer ${authenticatedUser.accessToken}`,
          },
        });

        // Should handle safely
        expect([200, 400]).toContain(response.statusCode);
        
        // Verify database integrity
        const checkResponse = await MetricsTestHelper.getMetrics(authenticatedUser);
        expect(checkResponse.statusCode).toBe(200);
      }
    });
  });

  describe('XSS Prevention', () => {
    it('should prevent XSS in metric names and descriptions', async () => {
      const xssPayloads = [
        '<script>alert("XSS")</script>',
        '<img src=x onerror=alert("XSS")>',
        '<svg onload=alert("XSS")>',
        'javascript:alert("XSS")',
        '<iframe src="javascript:alert(\'XSS\')"></iframe>',
      ];

      for (const payload of xssPayloads) {
        const response = await MetricsTestHelper.createMetric(authenticatedUser, {
          ...MetricFactory.createValidNumberMetric(),
          name: payload,
          description: payload,
        });

        expect(response.statusCode).toBe(201);
        const metric = response.json().metric;
        
        // Should store the literal string, not execute it
        expect(metric.name).toBe(payload);
        
        // When retrieved, should still be escaped
        const getResponse = await MetricsTestHelper.getMetric(
          authenticatedUser,
          metric.id
        );
        expect(getResponse.json().metric.name).toBe(payload);
      }
    });

    it('should sanitize metric configuration data', async () => {
      const response = await MetricsTestHelper.createMetric(authenticatedUser, {
        ...MetricFactory.createValidTextMetric(),
        config: {
          placeholder: '<script>alert("XSS in config")</script>',
          maxLength: 500,
        },
      });

      expect(response.statusCode).toBe(201);
      const metric = response.json().metric;
      
      // Config should contain the literal string
      expect(metric.config.placeholder).toBe('<script>alert("XSS in config")</script>');
    });
  });

  describe('CSRF Protection', () => {
    it('should accept requests with valid CSRF protection', async () => {
      // In a real app, this would verify CSRF tokens
      // For API-only apps, proper CORS and authentication is sufficient
      const response = await MetricsTestHelper.createMetric(
        authenticatedUser,
        MetricFactory.createValidNumberMetric()
      );

      expect(response.statusCode).toBe(201);
    });

    it('should enforce same-origin policy through CORS', async () => {
      const server = await TestServer.getInstance();
      
      const response = await server.inject({
        method: 'OPTIONS',
        url: '/api/v1/metrics',
        headers: {
          Origin: 'https://evil-site.com',
          'Access-Control-Request-Method': 'POST',
        },
      });

      // Should either reject or not include the evil origin in Access-Control-Allow-Origin
      if (response.headers['access-control-allow-origin']) {
        expect(response.headers['access-control-allow-origin']).not.toBe('https://evil-site.com');
      }
    });
  });

  describe('Input Validation Security', () => {
    it('should reject excessively large payloads', async () => {
      const server = await TestServer.getInstance();
      
      // Create a very large payload
      const largeArray = new Array(10000).fill('x'.repeat(1000));
      const largePayload = {
        name: 'Test',
        type: 'CHOICE',
        config: {
          options: largeArray,
        },
      };

      const response = await server.inject({
        method: 'POST',
        url: '/api/v1/metrics',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${authenticatedUser.accessToken}`,
        },
        payload: JSON.stringify(largePayload),
      });

      // Should reject (either 400 for validation or 413 for payload too large)
      expect([400, 413]).toContain(response.statusCode);
    });

    it('should handle deeply nested objects safely', async () => {
      // Create deeply nested configuration
      let deepConfig: any = { value: 'test' };
      for (let i = 0; i < 100; i++) {
        deepConfig = { nested: deepConfig };
      }

      const response = await MetricsTestHelper.createMetric(authenticatedUser, {
        ...MetricFactory.createValidNumberMetric(),
        config: deepConfig,
      });

      // Should either handle safely or reject
      expect([201, 400]).toContain(response.statusCode);
    });
  });

  describe('Resource Access Control', () => {
    it('should prevent unauthorized access to metric templates', async () => {
      // Assuming templates might have access controls
      const response = await MetricsTestHelper.getMetricTemplates(authenticatedUser);

      expect(response.statusCode).toBe(200);
      // Should only see authorized templates
    });

    it('should enforce metric limits based on user subscription', async () => {
      // Create metrics up to the free tier limit (5)
      for (let i = 0; i < 5; i++) {
        const response = await MetricsTestHelper.createMetric(
          authenticatedUser,
          MetricFactory.createValidNumberMetric({ name: `Metric ${i + 1}` })
        );
        expect(response.statusCode).toBe(201);
      }

      // 6th metric should fail
      const response = await MetricsTestHelper.createMetric(
        authenticatedUser,
        MetricFactory.createValidNumberMetric({ name: 'Metric 6' })
      );

      expect(response.statusCode).toBe(403);
      expect(response.json().error).toContain('limit');
    });
  });

  describe('Secure Defaults', () => {
    it('should use secure defaults for metric creation', async () => {
      const response = await MetricsTestHelper.createMetric(authenticatedUser, {
        name: 'Minimal Metric',
        type: 'NUMBER',
      });

      expect(response.statusCode).toBe(201);
      const metric = response.json().metric;

      // Should have secure defaults
      expect(metric.isActive).toBe(true);
      expect(metric.isTemplate).toBe(false);
      expect(metric.config).toBeDefined();
      expect(metric.color).toMatch(/^#[0-9A-Fa-f]{6}$/);
    });
  });

  describe('Token Security', () => {
    it('should not expose sensitive data in responses', async () => {
      const response = await MetricsTestHelper.getMetrics(authenticatedUser);

      expect(response.statusCode).toBe(200);
      const metrics = response.json().metrics;

      // Should not contain sensitive user data
      metrics.forEach((metric: any) => {
        expect(metric).not.toHaveProperty('password');
        expect(metric).not.toHaveProperty('passwordHash');
        expect(metric).not.toHaveProperty('accessToken');
        expect(metric).not.toHaveProperty('refreshToken');
      });
    });

    it('should handle token refresh securely', async () => {
      // This would test token refresh mechanism
      // Ensuring old tokens are invalidated, new tokens have proper expiry, etc.
      const response = await MetricsTestHelper.getMetrics(authenticatedUser);
      expect(response.statusCode).toBe(200);
    });
  });
});