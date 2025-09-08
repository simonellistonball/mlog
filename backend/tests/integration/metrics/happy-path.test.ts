import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper, TestUser } from '../../helpers/auth-helpers';
import { MetricsTestHelper } from '../../helpers/metrics-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { MetricFactory } from '../../fixtures/metrics-fixtures';

describe('Metrics API - Happy Path', () => {
  let testUser: TestUser;
  let anotherUser: TestUser;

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

    anotherUser = await AuthTestHelper.createAndLoginUser({
      email: 'another@example.com',
      password: 'Test123!',
    });
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('POST /api/v1/metrics', () => {
    it('should create a NUMBER metric with valid data', async () => {
      const metricData = MetricFactory.createValidNumberMetric();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const body = response.json();
      expect(body).toMatchObject({
        id: expect.any(String),
        userId: testUser.id,
        name: metricData.name,
        type: 'NUMBER',
        config: expect.objectContaining(metricData.config),
        category: metricData.category,
        icon: metricData.icon,
        color: metricData.color,
        isTemplate: false,
        isActive: true,
        sortOrder: 0,
        createdAt: expect.any(String),
        updatedAt: expect.any(String),
      });

      // Validate response structure
      MetricsTestHelper.validateMetricResponse(body);
    });

    it('should create a SCALE metric with valid data', async () => {
      const metricData = MetricFactory.createValidScaleMetric();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const body = response.json();
      expect(body.type).toBe('SCALE');
      expect(body.config).toMatchObject({
        min: 1,
        max: 10,
        step: 1,
        labels: { min: 'Low', max: 'High' },
      });
    });

    it('should create a BOOLEAN metric with valid data', async () => {
      const metricData = MetricFactory.createValidBooleanMetric();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const body = response.json();
      expect(body.type).toBe('BOOLEAN');
      expect(body.config).toMatchObject({
        labels: { true: 'Yes', false: 'No' },
      });
    });

    it('should create a TEXT metric with valid data', async () => {
      const metricData = MetricFactory.createValidTextMetric();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const body = response.json();
      expect(body.type).toBe('TEXT');
      expect(body.config).toMatchObject({
        maxLength: 500,
        multiline: true,
        placeholder: 'Enter your notes here...',
      });
    });

    it('should create a CHOICE metric with valid data', async () => {
      const metricData = MetricFactory.createValidChoiceMetric();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const body = response.json();
      expect(body.type).toBe('CHOICE');
      expect(body.config).toMatchObject({
        options: [
          {
            label: 'Option A',
            value: 'option-a',
          },
          {
            label: 'Option B',
            value: 'option-b',
          },
          {
            label: 'Option C',
            value: 'option-c',
          },
        ],
        allowMultiple: false,
        allowOther: false,
      });
    });

    it('should create a DURATION metric with valid data', async () => {
      const metricData = MetricFactory.createValidDurationMetric();

      const response = await MetricsTestHelper.createMetric(
        testUser,
        metricData
      );

      expect(response.statusCode).toBe(201);
      const body = response.json();
      expect(body.type).toBe('DURATION');
      expect(body.config).toMatchObject({
        format: 'time',
      });
    });

    it('should auto-assign sort order to new metrics', async () => {
      // Create multiple metrics
      const metrics = [];
      for (let i = 0; i < 3; i++) {
        const response = await MetricsTestHelper.createMetric(
          testUser,
          MetricFactory.createValidNumberMetric()
        );
        expect(response.statusCode).toBe(201);
        metrics.push(response.json().metric);
      }

      // Check sort orders are sequential
      expect(metrics[0].sortOrder).toBe(0);
      expect(metrics[1].sortOrder).toBe(1);
      expect(metrics[2].sortOrder).toBe(2);
    });
  });

  describe('GET /api/v1/metrics', () => {
    it('should retrieve all active metrics for a user', async () => {
      // Create test metrics
      const metricTypes = [
        'NUMBER',
        'SCALE',
        'BOOLEAN',
        'TEXT',
        'CHOICE',
        'DURATION',
      ];
      const createdMetrics = [] as any[];

      for (const type of metricTypes) {
        let metricData;
        switch (type) {
          case 'NUMBER':
            metricData = MetricFactory.createValidNumberMetric();
            break;
          case 'SCALE':
            metricData = MetricFactory.createValidScaleMetric();
            break;
          case 'BOOLEAN':
            metricData = MetricFactory.createValidBooleanMetric();
            break;
          case 'TEXT':
            metricData = MetricFactory.createValidTextMetric();
            break;
          case 'CHOICE':
            metricData = MetricFactory.createValidChoiceMetric();
            break;
          case 'DURATION':
            metricData = MetricFactory.createValidDurationMetric();
            break;
        }

        const response = await MetricsTestHelper.createMetric(
          testUser,
          metricData!
        );
        expect(response.statusCode).toBe(201);
        createdMetrics.push(response.json());
      }

      // Retrieve all metrics
      const response = await MetricsTestHelper.getMetrics(testUser);

      expect(response.statusCode).toBe(200);
      const body = response.json();
      expect(body.metrics).toHaveLength(6);
      expect(body.pagination.total).toBe(6);

      // Verify all created metrics are returned
      for (const createdMetric of createdMetrics as any[]) {
        const foundMetric = body.metrics.find(
          (m: any) => m.id === createdMetric.id
        );
        expect(foundMetric).toBeTruthy();
        expect(foundMetric.name).toBe(createdMetric.name);
      }
    });

    it('should filter metrics by category', async () => {
      // Create metrics with different categories
      await MetricsTestHelper.createMetric(testUser, {
        ...MetricFactory.createValidNumberMetric(),
        category: 'health',
      });
      await MetricsTestHelper.createMetric(testUser, {
        ...MetricFactory.createValidNumberMetric(),
        category: 'health',
      });
      await MetricsTestHelper.createMetric(testUser, {
        ...MetricFactory.createValidNumberMetric(),
        category: 'productivity',
      });

      // Filter by category
      const response = await MetricsTestHelper.getMetrics(testUser, {
        category: 'health',
      });

      expect(response.statusCode).toBe(200);
      const body = response.json();
      expect(body.metrics).toHaveLength(2);
      expect(body.metrics.every((m: any) => m.category === 'health')).toBe(
        true
      );
    });

    it('should filter metrics by type', async () => {
      // Create metrics of different types
      await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidScaleMetric()
      );
      await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidBooleanMetric()
      );

      // Filter by type
      const response = await MetricsTestHelper.getMetrics(testUser, {
        type: 'NUMBER',
      });

      expect(response.statusCode).toBe(200);
      const body = response.json();
      expect(body.metrics).toHaveLength(1);
      expect(body.metrics[0].type).toBe('NUMBER');
    });

    it('should include inactive metrics when requested', async () => {
      // Create active metric
      const activeResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const activeMetric = activeResponse.json();

      // Deactivate the metric
      await MetricsTestHelper.updateMetric(testUser, activeMetric.id, {
        isActive: false,
      });

      // Get metrics without includeInactive
      const response1 = await MetricsTestHelper.getMetrics(testUser);
      expect(response1.json().metrics).toHaveLength(0);

      // Get metrics with includeInactive
      const response2 = await MetricsTestHelper.getMetrics(testUser, {
        includeInactive: true,
      });
      expect(response2.json().metrics).toHaveLength(1);
      expect(response2.json().metrics[0].isActive).toBe(false);
    });

    it('should paginate results correctly', async () => {
      // Create 10 metrics
      await MetricsTestHelper.bulkCreateMetrics(
        testUser,
        MetricFactory.createMetricBatch(10)
      );

      // Get first page
      const page1 = await MetricsTestHelper.getMetrics(testUser, {
        limit: 5,
        offset: 0,
      });
      expect(page1.json().metrics).toHaveLength(5);
      expect(page1.json().pagination.total).toBe(10);

      // Get second page
      const page2 = await MetricsTestHelper.getMetrics(testUser, {
        limit: 5,
        offset: 5,
      });
      expect(page2.json().metrics).toHaveLength(5);
      expect(page2.json().pagination.total).toBe(10);

      // Ensure no overlap between pages
      const page1Ids = page1.json().metrics.map((m: any) => m.id);
      const page2Ids = page2.json().metrics.map((m: any) => m.id);
      const overlap = page1Ids.filter((id: string) => page2Ids.includes(id));
      expect(overlap).toHaveLength(0);
    });
  });

  describe('GET /api/v1/metrics/:id', () => {
    it('should retrieve a specific metric by ID', async () => {
      // Create a metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const createdMetric = createResponse.json();

      // Retrieve the metric
      const response = await MetricsTestHelper.getMetric(
        testUser,
        createdMetric.id
      );

      expect(response.statusCode).toBe(200);
      const body = response.json();
      expect(body).toMatchObject({
        id: createdMetric.id,
        name: createdMetric.name,
        type: createdMetric.type,
        config: createdMetric.config,
      });
    });
  });

  describe('PUT /api/v1/metrics/:id', () => {
    it('should update metric properties', async () => {
      // Create a metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metric = createResponse.json();

      // Update the metric
      const updates = {
        name: 'Updated Metric Name',
        category: 'updated-category',
        icon: 'updated-icon',
        color: '#FF0000',
      };

      const response = await MetricsTestHelper.updateMetric(
        testUser,
        metric.id,
        updates
      );

      expect(response.statusCode).toBe(200);
      const body = response.json();
      expect(body).toMatchObject({
        id: metric.id,
        name: updates.name,
        category: updates.category,
        icon: updates.icon,
        color: updates.color,
        // Unchanged properties
        type: metric.type,
        config: metric.config,
      });
      expect(new Date(body.updatedAt).getTime()).toBeGreaterThan(
        new Date(metric.updatedAt).getTime()
      );
    });

    it('should update metric configuration', async () => {
      // Create a NUMBER metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metric = createResponse.json();

      // Update config
      const newConfig = {
        min: -100,
        max: 100,
        unit: 'cm',
        precision: 1,
      };

      const response = await MetricsTestHelper.updateMetric(
        testUser,
        metric.id,
        {
          config: newConfig,
        }
      );

      expect(response.statusCode).toBe(200);
      expect(response.json().config).toMatchObject(newConfig);
    });

    it('should toggle metric active status', async () => {
      // Create an active metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metric = createResponse.json();
      expect(metric.isActive).toBe(true);

      // Deactivate
      const deactivateResponse = await MetricsTestHelper.updateMetric(
        testUser,
        metric.id,
        {
          isActive: false,
        }
      );
      expect(deactivateResponse.statusCode).toBe(200);
      expect(deactivateResponse.json().isActive).toBe(false);

      // Reactivate
      const activateResponse = await MetricsTestHelper.updateMetric(
        testUser,
        metric.id,
        {
          isActive: true,
        }
      );
      expect(activateResponse.statusCode).toBe(200);
      expect(activateResponse.json().isActive).toBe(true);
    });
  });

  describe('DELETE /api/v1/metrics/:id', () => {
    it('should soft delete a metric', async () => {
      // Create a metric
      const createResponse = await MetricsTestHelper.createMetric(
        testUser,
        MetricFactory.createValidNumberMetric()
      );
      const metric = createResponse.json();

      // Delete the metric
      const deleteResponse = await MetricsTestHelper.deleteMetric(
        testUser,
        metric.id
      );

      expect(deleteResponse.statusCode).toBe(200);
      expect(deleteResponse.json()).toMatchObject({
        message: 'Metric deleted successfully',
      });

      // Verify metric is not in active list
      const listResponse = await MetricsTestHelper.getMetrics(testUser);
      const foundMetric = listResponse
        .json()
        .metrics.find((m: any) => m.id === metric.id);
      expect(foundMetric).toBeUndefined();

      // Verify metric still exists but is marked as deleted
      const getResponse = await MetricsTestHelper.getMetric(
        testUser,
        metric.id
      );
      expect(getResponse.statusCode).toBe(404);
    });
  });

  describe('PUT /api/v1/metrics/reorder', () => {
    it('should reorder metrics successfully', async () => {
      // Create multiple metrics
      const metrics = [];
      for (let i = 0; i < 4; i++) {
        const response = await MetricsTestHelper.createMetric(
          testUser,
          MetricFactory.createValidNumberMetric({ name: `Metric ${i}` })
        );
        metrics.push(response.json());
      }

      // Reverse the order
      const reversedIds = metrics.map(m => m.id).reverse();
      const response = await MetricsTestHelper.reorderMetrics(
        testUser,
        reversedIds
      );

      expect(response.statusCode).toBe(200);

      // Verify new order
      const listResponse = await MetricsTestHelper.getMetrics(testUser);
      const reorderedMetrics = listResponse.json().metrics;

      expect(reorderedMetrics[0].id).toBe(reversedIds[0]);
      expect(reorderedMetrics[1].id).toBe(reversedIds[1]);
      expect(reorderedMetrics[2].id).toBe(reversedIds[2]);
      expect(reorderedMetrics[3].id).toBe(reversedIds[3]);

      // Check sort orders
      expect(reorderedMetrics[0].sortOrder).toBe(0);
      expect(reorderedMetrics[1].sortOrder).toBe(1);
      expect(reorderedMetrics[2].sortOrder).toBe(2);
      expect(reorderedMetrics[3].sortOrder).toBe(3);
    });
  });

  describe('Metric Templates', () => {
    it('should retrieve available metric templates', async () => {
      const response = await MetricsTestHelper.getMetricTemplates(testUser);

      expect(response.statusCode).toBe(200);
      const body = response.json();
      expect(body.templates).toBeInstanceOf(Array);

      if (body.templates.length > 0) {
        const template = body.templates[0];
        expect(template).toHaveProperty('id');
        expect(template).toHaveProperty('name');
        expect(template).toHaveProperty('type');
        expect(template).toHaveProperty('config');
        expect(template).toHaveProperty('category');
        expect(template.isTemplate).toBe(true);
      }
    });

    it('should create a metric from template', async () => {
      // First get templates
      const templatesResponse =
        await MetricsTestHelper.getMetricTemplates(testUser);
      const templates = templatesResponse.json().templates;

      if (templates.length > 0) {
        const template = templates[0];

        // Create metric from template
        const response = await MetricsTestHelper.createFromTemplate(
          testUser,
          template.id,
          { name: 'My Custom Metric from Template' }
        );

        expect(response.statusCode).toBe(201);
        const body = response.json();
        expect(body.name).toBe('My Custom Metric from Template');
        expect(body.type).toBe(template.type);
        expect(body.isTemplate).toBe(false);
      }
    });
  });
});
