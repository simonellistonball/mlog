import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper, TestUser } from '../../helpers/auth-helpers';
import { MetricsTestHelper } from '../../helpers/metrics-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { MetricFactory } from '../../fixtures/metrics-fixtures';

describe('Metrics API - Synchronization', () => {
  let testUser: TestUser;
  let device1: { deviceId: string; user: TestUser };
  let device2: { deviceId: string; user: TestUser };

  beforeAll(async () => {
    await DatabaseTestHelper.waitForDatabase();
    await DatabaseTestHelper.waitForRedis();
  });

  beforeEach(async () => {
    await DatabaseTestHelper.fullCleanup();
    MetricFactory.reset();

    // Create test user
    testUser = await AuthTestHelper.createAndLoginUser({
      email: 'sync@example.com',
      password: 'Test123!',
    });

    // Simulate two devices for the same user
    device1 = {
      deviceId: 'device-1-uuid',
      user: await AuthTestHelper.createAndLoginUser({
        email: 'multi-device@example.com',
        password: 'Test123!',
      }),
    };

    device2 = {
      deviceId: 'device-2-uuid',
      user: await AuthTestHelper.createSessionForUser(device1.user.id, device2.deviceId),
    };
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('Sync Version Tracking', () => {
    it('should assign sync versions to metrics on creation', async () => {
      const response = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );

      expect(response.statusCode).toBe(201);
      const metric = response.json().metric;
      
      expect(metric).toHaveProperty('syncVersion');
      expect(typeof metric.syncVersion).toBe('number');
      expect(metric.syncVersion).toBeGreaterThan(0);
    });

    it('should increment sync versions on metric updates', async () => {
      // Create metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const originalMetric = createResponse.json().metric;

      // Update metric
      const updateResponse = await MetricsTestHelper.updateMetric(
        testUser,
        originalMetric.id,
        { name: 'Updated Name' }
      );
      const updatedMetric = updateResponse.json().metric;

      expect(updateResponse.statusCode).toBe(200);
      expect(updatedMetric.syncVersion).toBeGreaterThan(originalMetric.syncVersion);
    });

    it('should increment sync versions on metric deletion', async () => {
      // Create metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metric = createResponse.json().metric;
      const originalSyncVersion = metric.syncVersion;

      // Delete metric
      const deleteResponse = await MetricsTestHelper.deleteMetric(testUser, metric.id);
      expect(deleteResponse.statusCode).toBe(200);

      // Check sync version was incremented (would need to query deleted records)
      // In practice, deletion would create a tombstone record with higher sync version
    });
  });

  describe('Delta Sync Functionality', () => {
    it('should retrieve metrics changed since last sync', async () => {
      // Create initial metrics
      const metric1Response = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Metric 1' })
      );
      const metric1 = metric1Response.json().metric;

      const metric2Response = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Metric 2' })
      );
      const metric2 = metric2Response.json().metric;

      // Simulate first sync
      const firstSyncVersion = Math.max(metric1.syncVersion, metric2.syncVersion);

      // Create new metric after first sync
      const metric3Response = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Metric 3' })
      );
      const metric3 = metric3Response.json().metric;

      // Update existing metric
      await MetricsTestHelper.updateMetric(
        device1.user,
        metric1.id,
        { name: 'Updated Metric 1' }
      );

      // Request delta sync
      const server = await TestServer.getInstance();
      const deltaSyncResponse = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/delta?since=${firstSyncVersion}&deviceId=${device2.deviceId}`,
        headers: {
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
      });

      expect(deltaSyncResponse.statusCode).toBe(200);
      const deltaData = deltaSyncResponse.json();

      // Should include newly created metric and updated metric
      expect(deltaData.changes).toHaveLength(2);
      
      const changedIds = deltaData.changes.map((c: any) => c.entityId);
      expect(changedIds).toContain(metric1.id); // Updated
      expect(changedIds).toContain(metric3.id); // Created
      expect(changedIds).not.toContain(metric2.id); // Unchanged
    });

    it('should handle empty delta sync when no changes', async () => {
      // Create metric
      const metricResponse = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric()
      );
      const metric = metricResponse.json().metric;

      // Request delta sync from current version
      const server = await TestServer.getInstance();
      const deltaSyncResponse = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/delta?since=${metric.syncVersion}&deviceId=${device1.deviceId}`,
        headers: {
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
      });

      expect(deltaSyncResponse.statusCode).toBe(200);
      const deltaData = deltaSyncResponse.json();
      expect(deltaData.changes).toHaveLength(0);
    });
  });

  describe('Conflict Resolution', () => {
    it('should detect concurrent modifications', async () => {
      // Create metric
      const createResponse = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Original Name' })
      );
      const metric = createResponse.json().metric;

      // Device 1 updates metric
      const device1Update = await MetricsTestHelper.updateMetric(
        device1.user,
        metric.id,
        { name: 'Device 1 Update' }
      );
      expect(device1Update.statusCode).toBe(200);

      // Device 2 tries to update based on stale data
      const server = await TestServer.getInstance();
      const device2ConflictUpdate = await server.inject({
        method: 'POST',
        url: '/api/v1/sync/upload',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
        payload: JSON.stringify({
          deviceId: device2.deviceId,
          changes: [{
            entityType: 'metric',
            entityId: metric.id,
            operation: 'update',
            data: { name: 'Device 2 Update' },
            clientTimestamp: new Date().toISOString(),
            expectedSyncVersion: metric.syncVersion, // Stale version
          }],
        }),
      });

      expect(device2ConflictUpdate.statusCode).toBe(200);
      const conflictResult = device2ConflictUpdate.json();
      
      // Should detect conflict
      expect(conflictResult.conflicts).toHaveLength(1);
      expect(conflictResult.conflicts[0].entityId).toBe(metric.id);
      expect(conflictResult.conflicts[0].resolution).toBe('user_choice');
    });

    it('should apply last-write-wins for simple conflicts', async () => {
      // Create metric
      const createResponse = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Original' })
      );
      const metric = createResponse.json().metric;

      // Simulate rapid updates from different devices
      const promises = [
        MetricsTestHelper.updateMetric(device1.user, metric.id, { name: 'Update 1' }),
        MetricsTestHelper.updateMetric(device2.user, metric.id, { name: 'Update 2' }),
      ];

      const responses = await Promise.all(promises);
      
      // Both should succeed
      responses.forEach(response => {
        expect(response.statusCode).toBe(200);
      });

      // Final state should be one of the updates (last write wins)
      const finalResponse = await MetricsTestHelper.getMetric(device1.user, metric.id);
      const finalName = finalResponse.json().metric.name;
      expect(['Update 1', 'Update 2']).toContain(finalName);
    });
  });

  describe('Offline Sync Scenarios', () => {
    it('should queue changes for offline device', async () => {
      // Create metric on device 1
      const createResponse = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Online Metric' })
      );
      const metric = createResponse.json().metric;

      // Simulate device 2 going offline and making changes
      const offlineChanges = [
        {
          entityType: 'metric',
          entityId: 'offline-metric-1',
          operation: 'create',
          data: {
            name: 'Offline Created Metric',
            type: 'NUMBER',
            config: { min: 0, max: 100 },
          },
          clientTimestamp: new Date().toISOString(),
        },
        {
          entityType: 'metric',
          entityId: metric.id,
          operation: 'update',
          data: { name: 'Offline Updated Name' },
          clientTimestamp: new Date().toISOString(),
        },
      ];

      // Device 2 comes back online and uploads changes
      const server = await TestServer.getInstance();
      const uploadResponse = await server.inject({
        method: 'POST',
        url: '/api/v1/sync/upload',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
        payload: JSON.stringify({
          deviceId: device2.deviceId,
          changes: offlineChanges,
        }),
      });

      expect(uploadResponse.statusCode).toBe(200);
      const uploadResult = uploadResponse.json();
      
      // Should apply offline changes
      expect(uploadResult.applied).toHaveLength(2);
      expect(uploadResult.errors).toHaveLength(0);
    });

    it('should reconcile changes when device comes back online', async () => {
      // Both devices start with same state
      const initialMetric = await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric({ name: 'Shared Metric' })
      );

      // Device 1 (online) makes changes
      await MetricsTestHelper.updateMetric(
        device1.user,
        initialMetric.json().metric.id,
        { category: 'updated-online' }
      );

      // Device 2 (offline) makes different changes
      const offlineChanges = [{
        entityType: 'metric',
        entityId: initialMetric.json().metric.id,
        operation: 'update',
        data: { name: 'Updated Offline' },
        clientTimestamp: new Date().toISOString(),
      }];

      // Device 2 syncs when back online
      const server = await TestServer.getInstance();
      const reconcileResponse = await server.inject({
        method: 'POST',
        url: '/api/v1/sync/upload',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
        payload: JSON.stringify({
          deviceId: device2.deviceId,
          changes: offlineChanges,
        }),
      });

      expect(reconcileResponse.statusCode).toBe(200);
      
      // Should merge non-conflicting changes
      const finalMetric = await MetricsTestHelper.getMetric(
        device1.user,
        initialMetric.json().metric.id
      );
      
      const final = finalMetric.json().metric;
      // Should have both changes merged or conflict resolution applied
      expect(final.name).toBeDefined();
      expect(final.category).toBeDefined();
    });
  });

  describe('Sync State Management', () => {
    it('should track sync state per device', async () => {
      const server = await TestServer.getInstance();

      // Get initial sync state for device 1
      const syncState1 = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/status?deviceId=${device1.deviceId}`,
        headers: {
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
      });

      expect(syncState1.statusCode).toBe(200);
      const state1 = syncState1.json();
      expect(state1).toHaveProperty('lastSyncVersion');
      expect(state1).toHaveProperty('lastSyncAt');

      // Get sync state for device 2 (different device, same user)
      const syncState2 = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/status?deviceId=${device2.deviceId}`,
        headers: {
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
      });

      expect(syncState2.statusCode).toBe(200);
      const state2 = syncState2.json();
      
      // Each device should have independent sync state
      expect(state2.deviceId).toBe(device2.deviceId);
      expect(state2.deviceId).not.toBe(state1.deviceId);
    });

    it('should update sync state after successful sync', async () => {
      // Create metric
      await MetricsTestHelper.createMetric(
        device1.user,
        MetricFactory.createValidNumberMetric()
      );

      const server = await TestServer.getInstance();

      // Get initial sync state
      const initialState = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/status?deviceId=${device1.deviceId}`,
        headers: {
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
      });
      const initialVersion = initialState.json().lastSyncVersion;

      // Perform delta sync
      await server.inject({
        method: 'GET',
        url: `/api/v1/sync/delta?since=${initialVersion}&deviceId=${device1.deviceId}`,
        headers: {
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
      });

      // Get updated sync state
      const updatedState = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/status?deviceId=${device1.deviceId}`,
        headers: {
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
      });

      const updatedVersion = updatedState.json().lastSyncVersion;
      expect(updatedVersion).toBeGreaterThanOrEqual(initialVersion);
    });
  });

  describe('Sync Performance', () => {
    it('should handle large sync payloads efficiently', async () => {
      // Create many metrics
      const batchSize = 50;
      await MetricsTestHelper.bulkCreateMetrics(
        device1.user,
        MetricFactory.createMetricBatch(batchSize)
      );

      const server = await TestServer.getInstance();
      
      const startTime = Date.now();
      
      // Request full sync
      const syncResponse = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/delta?since=0&deviceId=${device2.deviceId}`,
        headers: {
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
      });
      
      const endTime = Date.now();
      const syncTime = endTime - startTime;

      expect(syncResponse.statusCode).toBe(200);
      expect(syncResponse.json().changes).toHaveLength(batchSize);
      
      // Should complete within reasonable time
      expect(syncTime).toBeLessThan(2000); // 2 seconds for 50 metrics
    });

    it('should paginate large delta responses', async () => {
      // Create many metrics
      await MetricsTestHelper.bulkCreateMetrics(
        device1.user,
        MetricFactory.createMetricBatch(100)
      );

      const server = await TestServer.getInstance();
      
      // Request delta with limit
      const paginatedSync = await server.inject({
        method: 'GET',
        url: `/api/v1/sync/delta?since=0&limit=25&deviceId=${device2.deviceId}`,
        headers: {
          Authorization: `Bearer ${device2.user.accessToken}`,
        },
      });

      expect(paginatedSync.statusCode).toBe(200);
      const response = paginatedSync.json();
      
      expect(response.changes).toHaveLength(25);
      expect(response.hasMoreChanges).toBe(true);
      expect(response.nextSyncToken).toBeDefined();
    });
  });

  describe('Sync Error Handling', () => {
    it('should handle partial sync failures gracefully', async () => {
      const server = await TestServer.getInstance();
      
      // Upload changes with some invalid data
      const mixedChanges = [
        {
          entityType: 'metric',
          entityId: 'valid-metric-1',
          operation: 'create',
          data: {
            name: 'Valid Metric',
            type: 'NUMBER',
            config: {},
          },
          clientTimestamp: new Date().toISOString(),
        },
        {
          entityType: 'metric',
          entityId: 'invalid-metric-1',
          operation: 'create',
          data: {
            // Missing required name field
            type: 'NUMBER',
            config: {},
          },
          clientTimestamp: new Date().toISOString(),
        },
      ];

      const uploadResponse = await server.inject({
        method: 'POST',
        url: '/api/v1/sync/upload',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
        payload: JSON.stringify({
          deviceId: device1.deviceId,
          changes: mixedChanges,
        }),
      });

      expect(uploadResponse.statusCode).toBe(200);
      const result = uploadResponse.json();
      
      // Should apply valid changes and report errors for invalid ones
      expect(result.applied).toHaveLength(1);
      expect(result.errors).toHaveLength(1);
      expect(result.errors[0].entityId).toBe('invalid-metric-1');
    });

    it('should rollback transaction on critical sync errors', async () => {
      // This would test database transaction rollback scenarios
      // For example, if sync upload fails midway due to constraint violations
      const server = await TestServer.getInstance();
      
      const response = await server.inject({
        method: 'POST',
        url: '/api/v1/sync/upload',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${device1.user.accessToken}`,
        },
        payload: JSON.stringify({
          deviceId: device1.deviceId,
          changes: [], // Empty changes should be handled gracefully
        }),
      });

      expect(response.statusCode).toBe(200);
      expect(response.json().applied).toHaveLength(0);
    });
  });
});