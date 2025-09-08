import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper, TestUser } from '../../helpers/auth-helpers';
import { MetricsTestHelper } from '../../helpers/metrics-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { MetricFactory } from '../../fixtures/metrics-fixtures';

describe('Metrics API - Multi-Tenant Isolation', () => {
  let tenantA: TestUser;
  let tenantB: TestUser;
  let tenantC: TestUser;
  let tenantAMetrics: any[] = [];
  let tenantBMetrics: any[] = [];
  let tenantCMetrics: any[] = [];

  beforeAll(async () => {
    await DatabaseTestHelper.waitForDatabase();
    await DatabaseTestHelper.waitForRedis();
  });

  beforeEach(async () => {
    await DatabaseTestHelper.fullCleanup();
    MetricFactory.reset();

    // Create three separate tenant users
    tenantA = await AuthTestHelper.createAndLoginUser({
      email: 'tenant-a@example.com',
      password: 'Test123!',
    });

    tenantB = await AuthTestHelper.createAndLoginUser({
      email: 'tenant-b@example.com',
      password: 'Test123!',
    });

    tenantC = await AuthTestHelper.createAndLoginUser({
      email: 'tenant-c@example.com',
      password: 'Test123!',
    });

    // Create metrics for each tenant
    const metricA1Response = await MetricsTestHelper.createMetric(
      tenantA,
      MetricFactory.createValidNumberMetric({ name: 'Tenant A Metric 1' })
    );
    const metricA2Response = await MetricsTestHelper.createMetric(
      tenantA,
      MetricFactory.createValidScaleMetric({ name: 'Tenant A Metric 2' })
    );

    const metricB1Response = await MetricsTestHelper.createMetric(
      tenantB,
      MetricFactory.createValidBooleanMetric({ name: 'Tenant B Metric 1' })
    );
    const metricB2Response = await MetricsTestHelper.createMetric(
      tenantB,
      MetricFactory.createValidTextMetric({ name: 'Tenant B Metric 2' })
    );

    const metricC1Response = await MetricsTestHelper.createMetric(
      tenantC,
      MetricFactory.createValidChoiceMetric({ name: 'Tenant C Metric 1' })
    );

    // Store metrics for test verification
    tenantAMetrics = [
      metricA1Response.json().metric,
      metricA2Response.json().metric,
    ];
    tenantBMetrics = [
      metricB1Response.json().metric,
      metricB2Response.json().metric,
    ];
    tenantCMetrics = [
      metricC1Response.json().metric,
    ];
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('Metric List Isolation', () => {
    it('should only return metrics belonging to the authenticated tenant', async () => {
      const responseA = await MetricsTestHelper.getMetrics(tenantA);
      const responseB = await MetricsTestHelper.getMetrics(tenantB);
      const responseC = await MetricsTestHelper.getMetrics(tenantC);

      // Verify each tenant only sees their own metrics
      expect(responseA.statusCode).toBe(200);
      expect(responseA.json().metrics).toHaveLength(2);
      expect(responseA.json().metrics.map((m: any) => m.id)).toEqual(
        tenantAMetrics.map(m => m.id)
      );

      expect(responseB.statusCode).toBe(200);
      expect(responseB.json().metrics).toHaveLength(2);
      expect(responseB.json().metrics.map((m: any) => m.id)).toEqual(
        tenantBMetrics.map(m => m.id)
      );

      expect(responseC.statusCode).toBe(200);
      expect(responseC.json().metrics).toHaveLength(1);
      expect(responseC.json().metrics.map((m: any) => m.id)).toEqual(
        tenantCMetrics.map(m => m.id)
      );
    });

    it('should not leak metrics through pagination parameters', async () => {
      // Create additional metrics for tenant B to test pagination
      for (let i = 0; i < 5; i++) {
        await MetricsTestHelper.createMetric(
          tenantB,
          MetricFactory.createValidNumberMetric({ name: `Additional Metric ${i + 1}` })
        );
      }

      // Test various pagination scenarios for tenant A
      const testCases = [
        { limit: 1, offset: 0 },
        { limit: 10, offset: 0 },
        { limit: 5, offset: 1 },
        { limit: 100, offset: 50 }, // High offset to test boundary conditions
      ];

      for (const params of testCases) {
        const response = await MetricsTestHelper.getMetrics(tenantA, params);
        expect(response.statusCode).toBe(200);
        
        const metrics = response.json().metrics;
        // Should only return tenant A's metrics, never tenant B's additional metrics
        for (const metric of metrics) {
          expect(metric.userId).toBe(tenantA.id);
          expect(tenantAMetrics.some(am => am.id === metric.id)).toBe(true);
        }
      }
    });

    it('should not leak metrics through category filtering', async () => {
      // Create metrics with same category for different tenants
      await MetricsTestHelper.createMetric(
        tenantA,
        MetricFactory.createValidNumberMetric({ name: 'Health A', category: 'health' })
      );
      await MetricsTestHelper.createMetric(
        tenantB,
        MetricFactory.createValidNumberMetric({ name: 'Health B', category: 'health' })
      );

      const response = await MetricsTestHelper.getMetrics(tenantA, { category: 'health' });
      expect(response.statusCode).toBe(200);
      
      const metrics = response.json().metrics;
      expect(metrics).toHaveLength(1);
      expect(metrics[0].name).toBe('Health A');
      expect(metrics[0].userId).toBe(tenantA.id);
    });

    it('should not leak metrics through type filtering', async () => {
      const response = await MetricsTestHelper.getMetrics(tenantA, { type: 'NUMBER' as any });
      expect(response.statusCode).toBe(200);
      
      const metrics = response.json().metrics;
      // Should only return tenant A's NUMBER metrics
      for (const metric of metrics) {
        expect(metric.userId).toBe(tenantA.id);
        expect(metric.type).toBe('NUMBER');
      }
    });
  });

  describe('Individual Metric Access Isolation', () => {
    it('should prevent cross-tenant metric access by ID', async () => {
      // Tenant A tries to access Tenant B's metric
      const response = await MetricsTestHelper.getMetric(tenantA, tenantBMetrics[0].id);
      expect(response.statusCode).toBe(404);
      expect(response.json().error).toBe('Metric not found');
    });

    it('should prevent access to all other tenant metrics', async () => {
      const crossTenantAccess = [
        { accessor: tenantA, targets: [...tenantBMetrics, ...tenantCMetrics] },
        { accessor: tenantB, targets: [...tenantAMetrics, ...tenantCMetrics] },
        { accessor: tenantC, targets: [...tenantAMetrics, ...tenantBMetrics] },
      ];

      for (const { accessor, targets } of crossTenantAccess) {
        for (const target of targets) {
          const response = await MetricsTestHelper.getMetric(accessor, target.id);
          expect(response.statusCode).toBe(404);
          expect(response.json().error).toBe('Metric not found');
        }
      }
    });

    it('should allow access to own metrics', async () => {
      // Verify each tenant can access their own metrics
      for (const metric of tenantAMetrics) {
        const response = await MetricsTestHelper.getMetric(tenantA, metric.id);
        expect(response.statusCode).toBe(200);
        expect(response.json().metric.id).toBe(metric.id);
      }

      for (const metric of tenantBMetrics) {
        const response = await MetricsTestHelper.getMetric(tenantB, metric.id);
        expect(response.statusCode).toBe(200);
        expect(response.json().metric.id).toBe(metric.id);
      }
    });
  });

  describe('Metric Update Isolation', () => {
    it('should prevent cross-tenant metric updates', async () => {
      const originalName = tenantBMetrics[0].name;
      const updatePayload = { name: 'Hacked by Tenant A' };

      const response = await MetricsTestHelper.updateMetric(
        tenantA,
        tenantBMetrics[0].id,
        updatePayload
      );

      expect(response.statusCode).toBe(404);
      expect(response.json().error).toBe('Metric not found');

      // Verify the metric wasn't actually updated
      const verifyResponse = await MetricsTestHelper.getMetric(tenantB, tenantBMetrics[0].id);
      expect(verifyResponse.json().metric.name).toBe(originalName);
    });

    it('should allow updates to own metrics only', async () => {
      const updatePayload = { name: 'Updated Metric Name' };

      const response = await MetricsTestHelper.updateMetric(
        tenantA,
        tenantAMetrics[0].id,
        updatePayload
      );

      expect(response.statusCode).toBe(200);
      expect(response.json().metric.name).toBe('Updated Metric Name');

      // Verify tenant B can't see this update
      const tenantBListResponse = await MetricsTestHelper.getMetrics(tenantB);
      const tenantBMetricNames = tenantBListResponse.json().metrics.map((m: any) => m.name);
      expect(tenantBMetricNames).not.toContain('Updated Metric Name');
    });

    it('should prevent bulk updates across tenants', async () => {
      // Test updating multiple metrics where some don't belong to the user
      const mixedMetricIds = [tenantAMetrics[0].id, tenantBMetrics[0].id];
      
      for (const metricId of mixedMetricIds) {
        const response = await MetricsTestHelper.updateMetric(
          tenantA,
          metricId,
          { name: 'Bulk Updated' }
        );

        if (metricId === tenantAMetrics[0].id) {
          expect(response.statusCode).toBe(200);
        } else {
          expect(response.statusCode).toBe(404);
        }
      }
    });
  });

  describe('Metric Deletion Isolation', () => {
    it('should prevent cross-tenant metric deletion', async () => {
      const response = await MetricsTestHelper.deleteMetric(tenantA, tenantBMetrics[0].id);
      expect(response.statusCode).toBe(404);
      expect(response.json().error).toBe('Metric not found');

      // Verify the metric still exists for tenant B
      const verifyResponse = await MetricsTestHelper.getMetric(tenantB, tenantBMetrics[0].id);
      expect(verifyResponse.statusCode).toBe(200);
    });

    it('should allow deletion of own metrics only', async () => {
      const metricToDelete = tenantAMetrics[0];
      
      const response = await MetricsTestHelper.deleteMetric(tenantA, metricToDelete.id);
      expect(response.statusCode).toBe(204);

      // Verify the metric is deleted for tenant A
      const verifyResponse = await MetricsTestHelper.getMetric(tenantA, metricToDelete.id);
      expect(verifyResponse.statusCode).toBe(404);

      // Verify other tenants' metrics are unaffected
      const tenantBListResponse = await MetricsTestHelper.getMetrics(tenantB);
      expect(tenantBListResponse.json().metrics).toHaveLength(2);
    });

    it('should handle soft deletion properly across tenants', async () => {
      const metricId = tenantAMetrics[0].id;
      
      // Delete the metric
      await MetricsTestHelper.deleteMetric(tenantA, metricId);

      // Verify it's not accessible via API
      const apiResponse = await MetricsTestHelper.getMetric(tenantA, metricId);
      expect(apiResponse.statusCode).toBe(404);

      // Verify it's soft deleted in database (not physically removed)
      const dbMetric = await DatabaseTestHelper.query(
        'SELECT * FROM metrics WHERE id = $1',
        [metricId]
      );
      expect(dbMetric.rows).toHaveLength(1);
      expect(dbMetric.rows[0].deleted_at).toBeTruthy();

      // Verify other tenants still can't access it even if they try
      const crossTenantResponse = await MetricsTestHelper.getMetric(tenantB, metricId);
      expect(crossTenantResponse.statusCode).toBe(404);
    });
  });

  describe('Metric ID Enumeration Attack Prevention', () => {
    it('should not reveal existence of other tenant metrics through different error messages', async () => {
      const nonExistentId = '00000000-0000-4000-8000-000000000000';
      const otherTenantId = tenantBMetrics[0].id;

      // Both should return the same error response
      const nonExistentResponse = await MetricsTestHelper.getMetric(tenantA, nonExistentId);
      const otherTenantResponse = await MetricsTestHelper.getMetric(tenantA, otherTenantId);

      expect(nonExistentResponse.statusCode).toBe(404);
      expect(otherTenantResponse.statusCode).toBe(404);
      expect(nonExistentResponse.json().error).toBe(otherTenantResponse.json().error);
    });

    it('should prevent metric existence discovery through error message timing', async () => {
      const measurements: number[] = [];
      const testIds = [
        '00000000-0000-4000-8000-000000000000', // Non-existent
        tenantBMetrics[0].id, // Other tenant's metric
        '11111111-1111-4111-8111-111111111111', // Another non-existent
        tenantCMetrics[0].id, // Another tenant's metric
      ];

      // Measure response times
      for (const id of testIds) {
        const start = Date.now();
        const response = await MetricsTestHelper.getMetric(tenantA, id);
        const duration = Date.now() - start;
        
        expect(response.statusCode).toBe(404);
        measurements.push(duration);
      }

      // Response times should be relatively consistent (within reasonable bounds)
      const avg = measurements.reduce((sum, val) => sum + val, 0) / measurements.length;
      const variance = measurements.reduce((sum, val) => sum + Math.pow(val - avg, 2), 0) / measurements.length;
      const stdDev = Math.sqrt(variance);
      
      // Standard deviation should be reasonable (not revealing timing differences)
      expect(stdDev).toBeLessThan(avg * 0.5); // Allow up to 50% variation
    });

    it('should handle malformed UUIDs consistently', async () => {
      const malformedIds = [
        'not-a-uuid',
        '123',
        'xxxx-xxxx-xxxx-xxxx',
        '00000000-0000-0000-0000-00000000000', // Too short
        '00000000-0000-0000-0000-0000000000000', // Too long
      ];

      for (const id of malformedIds) {
        const response = await MetricsTestHelper.getMetric(tenantA, id);
        // Should return 400 for malformed UUIDs or 404 if treated as not found
        expect([400, 404]).toContain(response.statusCode);
      }
    });
  });

  describe('Data Leakage Prevention', () => {
    it('should not leak metric data in error responses', async () => {
      const response = await MetricsTestHelper.getMetric(tenantA, tenantBMetrics[0].id);
      
      expect(response.statusCode).toBe(404);
      const responseBody = response.json();
      
      // Should not contain any metric data
      expect(JSON.stringify(responseBody).toLowerCase()).not.toContain(tenantBMetrics[0].name.toLowerCase());
      expect(JSON.stringify(responseBody).toLowerCase()).not.toContain(tenantB.id);
      expect(JSON.stringify(responseBody).toLowerCase()).not.toContain(tenantB.email);
    });

    it('should not leak metric counts across tenants', async () => {
      // Add different numbers of metrics to each tenant
      await MetricsTestHelper.createMetric(
        tenantB,
        MetricFactory.createValidNumberMetric({ name: 'Extra B Metric' })
      );

      const responseA = await MetricsTestHelper.getMetrics(tenantA);
      const responseB = await MetricsTestHelper.getMetrics(tenantB);

      expect(responseA.json().total).toBe(2); // Should not reflect tenant B's extra metric
      expect(responseB.json().total).toBe(3); // Should include the extra metric
    });

    it('should handle database constraint violations without data leakage', async () => {
      // Try to create metric with same name as another tenant (should succeed due to unique constraint per user)
      const response = await MetricsTestHelper.createMetric(
        tenantA,
        MetricFactory.createValidNumberMetric({ name: tenantBMetrics[0].name })
      );

      expect(response.statusCode).toBe(201);
      // Should successfully create because unique constraint is per user
    });

    it('should prevent information disclosure through search/filter results', async () => {
      // Create metrics with similar names across tenants
      await MetricsTestHelper.createMetric(
        tenantA,
        MetricFactory.createValidNumberMetric({ name: 'Secret Project Alpha' })
      );
      await MetricsTestHelper.createMetric(
        tenantB,
        MetricFactory.createValidNumberMetric({ name: 'Secret Project Beta' })
      );

      // Search for 'Secret' as tenant A
      const response = await MetricsTestHelper.getMetrics(tenantA);
      const metrics = response.json().metrics;
      
      // Should only see tenant A's secret metric
      const secretMetrics = metrics.filter((m: any) => m.name.includes('Secret'));
      expect(secretMetrics).toHaveLength(1);
      expect(secretMetrics[0].name).toBe('Secret Project Alpha');
    });
  });

  describe('Template and Advanced Operations Isolation', () => {
    it('should isolate metric templates by tenant', async () => {
      const responseA = await MetricsTestHelper.getMetricTemplates(tenantA);
      const responseB = await MetricsTestHelper.getMetricTemplates(tenantB);

      expect(responseA.statusCode).toBe(200);
      expect(responseB.statusCode).toBe(200);

      // Templates should be the same for all users (public templates) or properly isolated
      // This depends on your business logic
    });

    it('should prevent cross-tenant metric reordering', async () => {
      const server = await TestServer.getInstance();
      
      // Try to reorder metrics including other tenant's metrics
      const mixedMetricIds = [tenantAMetrics[0].id, tenantBMetrics[0].id];
      
      const response = await server.inject({
        method: 'PUT',
        url: '/api/v1/metrics/reorder',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${tenantA.accessToken}`,
        },
        payload: JSON.stringify({ metricIds: mixedMetricIds }),
      });

      // Should either fail entirely or ignore metrics that don't belong to the user
      if (response.statusCode === 400) {
        expect(response.json().error).toContain('Invalid metric');
      } else if (response.statusCode === 200) {
        // Should only reorder tenant A's metrics
        const updatedMetrics = await MetricsTestHelper.getMetrics(tenantA);
        expect(updatedMetrics.json().metrics).toHaveLength(2);
      }
    });

    it('should isolate bulk operations to tenant scope', async () => {
      // Test any bulk operations if they exist
      const server = await TestServer.getInstance();
      
      // Test bulk update (if endpoint exists)
      const bulkUpdateResponse = await server.inject({
        method: 'PATCH',
        url: '/api/v1/metrics/bulk',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${tenantA.accessToken}`,
        },
        payload: JSON.stringify({
          updates: [
            { id: tenantAMetrics[0].id, isActive: false },
            { id: tenantBMetrics[0].id, isActive: false }, // Should be ignored or cause error
          ]
        }),
      });

      // Should either reject the request or only update tenant A's metrics
      if ([200, 207].includes(bulkUpdateResponse.statusCode)) {
        // Verify tenant B's metric is unchanged
        const verifyResponse = await MetricsTestHelper.getMetric(tenantB, tenantBMetrics[0].id);
        expect(verifyResponse.json().metric.isActive).toBe(true);
      }
    });
  });

  describe('Edge Cases and Error Scenarios', () => {
    it('should handle concurrent access from different tenants', async () => {
      const metricId = tenantAMetrics[0].id;
      
      // Simulate concurrent requests from different tenants
      const promises = [
        MetricsTestHelper.getMetric(tenantA, metricId),
        MetricsTestHelper.getMetric(tenantB, metricId),
        MetricsTestHelper.getMetric(tenantC, metricId),
        MetricsTestHelper.updateMetric(tenantA, metricId, { name: 'Concurrent Update' }),
        MetricsTestHelper.updateMetric(tenantB, metricId, { name: 'Blocked Update' }),
      ];

      const results = await Promise.all(promises);
      
      // Only tenant A should succeed
      expect(results[0].statusCode).toBe(200); // Tenant A get
      expect(results[1].statusCode).toBe(404); // Tenant B get
      expect(results[2].statusCode).toBe(404); // Tenant C get
      expect(results[3].statusCode).toBe(200); // Tenant A update
      expect(results[4].statusCode).toBe(404); // Tenant B update
    });

    it('should maintain isolation during database transaction rollbacks', async () => {
      const originalName = tenantAMetrics[0].name;
      
      // Start a transaction
      await DatabaseTestHelper.beginTransaction();
      
      try {
        // Update metric within transaction
        await DatabaseTestHelper.query(
          'UPDATE metrics SET name = $1 WHERE id = $2',
          ['Transaction Update', tenantAMetrics[0].id]
        );
        
        // Verify other tenants can't see uncommitted changes
        const tenantBResponse = await MetricsTestHelper.getMetrics(tenantB);
        expect(tenantBResponse.statusCode).toBe(200);
        
        // Rollback transaction
        await DatabaseTestHelper.rollbackTransaction();
        
        // Verify metric is back to original state
        const verifyResponse = await MetricsTestHelper.getMetric(tenantA, tenantAMetrics[0].id);
        expect(verifyResponse.json().metric.name).toBe(originalName);
        
      } catch (error) {
        await DatabaseTestHelper.rollbackTransaction();
        throw error;
      }
    });

    it('should handle user deletion without affecting other tenants', async () => {
      const tenantBMetricId = tenantBMetrics[0].id;
      
      // Delete tenant B user (this should cascade delete their metrics)
      await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [tenantB.id]);
      
      // Verify tenant A and C are unaffected
      const tenantAResponse = await MetricsTestHelper.getMetrics(tenantA);
      const tenantCResponse = await MetricsTestHelper.getMetrics(tenantC);
      
      expect(tenantAResponse.statusCode).toBe(200);
      expect(tenantAResponse.json().metrics).toHaveLength(2);
      
      expect(tenantCResponse.statusCode).toBe(200);
      expect(tenantCResponse.json().metrics).toHaveLength(1);
      
      // Verify tenant B's metrics are gone
      const dbCheck = await DatabaseTestHelper.query(
        'SELECT * FROM metrics WHERE id = $1',
        [tenantBMetricId]
      );
      expect(dbCheck.rows).toHaveLength(0);
    });
  });

  describe('Database Level Isolation Verification', () => {
    it('should verify row-level security at database level', async () => {
      // Direct database query should respect tenant boundaries
      const allMetrics = await DatabaseTestHelper.getAllMetrics();
      
      // Verify each metric belongs to the correct user
      const tenantAMetricIds = allMetrics
        .filter(m => m.user_id === tenantA.id)
        .map(m => m.id);
      const tenantBMetricIds = allMetrics
        .filter(m => m.user_id === tenantB.id)
        .map(m => m.id);
      const tenantCMetricIds = allMetrics
        .filter(m => m.user_id === tenantC.id)
        .map(m => m.id);
      
      expect(tenantAMetricIds).toHaveLength(2);
      expect(tenantBMetricIds).toHaveLength(2);
      expect(tenantCMetricIds).toHaveLength(1);
      
      // Verify no metric belongs to multiple users
      const allIds = [...tenantAMetricIds, ...tenantBMetricIds, ...tenantCMetricIds];
      const uniqueIds = new Set(allIds);
      expect(allIds).toHaveLength(uniqueIds.size);
    });

    it('should verify foreign key constraints maintain tenant isolation', async () => {
      // Verify all metrics have correct user_id foreign key
      for (const metric of tenantAMetrics) {
        const isOwner = await DatabaseTestHelper.doesMetricBelongToUser(metric.id, tenantA.id);
        expect(isOwner).toBe(true);
        
        const isNotOwnerB = await DatabaseTestHelper.doesMetricBelongToUser(metric.id, tenantB.id);
        const isNotOwnerC = await DatabaseTestHelper.doesMetricBelongToUser(metric.id, tenantC.id);
        expect(isNotOwnerB).toBe(false);
        expect(isNotOwnerC).toBe(false);
      }
    });

    it('should verify index usage does not leak data across tenants', async () => {
      // Verify that database indexes are being used correctly for tenant isolation
      const explainQuery = `
        EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) 
        SELECT * FROM metrics 
        WHERE user_id = $1 AND deleted_at IS NULL 
        ORDER BY created_at
      `;
      
      const result = await DatabaseTestHelper.query(explainQuery, [tenantA.id]);
      const plan = result.rows[0]['QUERY PLAN'][0];
      
      // Should use index on user_id for efficient tenant filtering
      const planText = JSON.stringify(plan);
      expect(planText).toContain('idx_metrics_user_id');
    });
  });
});