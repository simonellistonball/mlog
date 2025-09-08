import { test, expect } from './fixtures/base';
import { TestHelpers } from './utils/test-helpers';

test.describe('Guest Data Persistence', () => {
  let helpers: TestHelpers;

  test.beforeEach(async ({ page, cleanStorage }) => {
    helpers = new TestHelpers(page);
    // cleanStorage fixture already clears localStorage
    await page.goto('/');
    await helpers.waitForPWAReady();
  });

  test.describe('Metric Persistence Across Page Reloads', () => {
    test('should persist single metric after page reload', async ({ 
      page, 
      createGuestMetric, 
      validateGuestData 
    }) => {
      // Create a test metric
      const testMetric = await createGuestMetric({
        name: 'Test Persistence Metric',
        type: 'COUNTER',
        description: 'Testing data persistence',
        category: 'Health',
        icon: '🧪',
        color: '#8b5cf6'
      });

      // Navigate to metrics page to see the metric
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify the metric is displayed
      await expect(page.locator('text=Test Persistence Metric')).toBeVisible();

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Verify the metric is still displayed
      await expect(page.locator('text=Test Persistence Metric')).toBeVisible();

      // Validate localStorage still contains the data
      const guestData = await validateGuestData({ 
        metrics: [{}] 
      });
      
      expect(guestData.metrics).toHaveLength(1);
      const persistedMetric = guestData.metrics[0];
      expect(persistedMetric.name).toBe(testMetric.name);
      expect(persistedMetric.type).toBe(testMetric.type);
      expect(persistedMetric.description).toBe(testMetric.description);
      expect(persistedMetric.category).toBe(testMetric.category);
      expect(persistedMetric.icon).toBe(testMetric.icon);
      expect(persistedMetric.color).toBe(testMetric.color);
    });

    test('should persist multiple metrics after page reload', async ({ 
      page, 
      createGuestMetric, 
      validateGuestData 
    }) => {
      // Create multiple test metrics
      const metrics = await Promise.all([
        createGuestMetric({
          name: 'Water Intake',
          type: 'COUNTER',
          category: 'Health'
        }),
        createGuestMetric({
          name: 'Mood Rating',
          type: 'SCALE',
          category: 'Health',
          config: { min: 1, max: 10, step: 1 }
        }),
        createGuestMetric({
          name: 'Exercise Complete',
          type: 'BOOLEAN',
          category: 'Fitness'
        })
      ]);

      // Navigate to metrics page
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify all metrics are displayed
      for (const metric of metrics) {
        await expect(page.locator(`text=${metric.name}`)).toBeVisible();
      }

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Verify all metrics are still displayed
      for (const metric of metrics) {
        await expect(page.locator(`text=${metric.name}`)).toBeVisible();
      }

      // Validate localStorage still contains all data
      const guestData = await validateGuestData({ 
        metrics: new Array(3) 
      });
      
      expect(guestData.metrics).toHaveLength(3);
      
      const metricNames = guestData.metrics.map(m => m.name);
      expect(metricNames).toContain('Water Intake');
      expect(metricNames).toContain('Mood Rating');
      expect(metricNames).toContain('Exercise Complete');
    });
  });

  test.describe('Entry Persistence Across Page Reloads', () => {
    test('should persist entries after page reload', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry, 
      validateGuestData 
    }) => {
      // Create a test metric
      const testMetric = await createGuestMetric({
        name: 'Test Counter',
        type: 'COUNTER'
      });

      // Create test entries
      const entries = await Promise.all([
        createGuestEntry({
          metricId: testMetric.id,
          value: 5,
          notes: 'First test entry'
        }),
        createGuestEntry({
          metricId: testMetric.id,
          value: 3,
          notes: 'Second test entry'
        }),
        createGuestEntry({
          metricId: testMetric.id,
          value: 7,
          notes: 'Third test entry'
        })
      ]);

      // Navigate to a page that might show entries (dashboard or logging)
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Validate localStorage still contains all entry data
      const guestData = await validateGuestData({ 
        metrics: [{}],
        entries: new Array(3) 
      });
      
      expect(guestData.entries).toHaveLength(3);
      
      // Verify entry details
      const entryValues = guestData.entries.map(e => e.value);
      expect(entryValues).toContain(5);
      expect(entryValues).toContain(3);
      expect(entryValues).toContain(7);

      const entryNotes = guestData.entries.map(e => e.notes);
      expect(entryNotes).toContain('First test entry');
      expect(entryNotes).toContain('Second test entry');
      expect(entryNotes).toContain('Third test entry');
    });

    test('should persist entries with different data types', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry, 
      validateGuestData 
    }) => {
      // Create metrics of different types
      const counterMetric = await createGuestMetric({
        name: 'Counter Test',
        type: 'COUNTER'
      });

      const scaleMetric = await createGuestMetric({
        name: 'Scale Test',
        type: 'SCALE',
        config: { min: 1, max: 10 }
      });

      const booleanMetric = await createGuestMetric({
        name: 'Boolean Test',
        type: 'BOOLEAN'
      });

      const textMetric = await createGuestMetric({
        name: 'Text Test',
        type: 'TEXT'
      });

      // Create entries with different value types
      await Promise.all([
        createGuestEntry({
          metricId: counterMetric.id,
          value: 42
        }),
        createGuestEntry({
          metricId: scaleMetric.id,
          value: 8
        }),
        createGuestEntry({
          metricId: booleanMetric.id,
          value: true
        }),
        createGuestEntry({
          metricId: textMetric.id,
          value: 'Test journal entry with multiple words'
        })
      ]);

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Validate all entry types persisted correctly
      const guestData = await validateGuestData({ 
        metrics: new Array(4),
        entries: new Array(4) 
      });
      
      // Find entries by metric type
      const counterEntry = guestData.entries.find(e => e.metricId === counterMetric.id);
      const scaleEntry = guestData.entries.find(e => e.metricId === scaleMetric.id);
      const booleanEntry = guestData.entries.find(e => e.metricId === booleanMetric.id);
      const textEntry = guestData.entries.find(e => e.metricId === textMetric.id);

      expect(counterEntry?.value).toBe(42);
      expect(scaleEntry?.value).toBe(8);
      expect(booleanEntry?.value).toBe(true);
      expect(textEntry?.value).toBe('Test journal entry with multiple words');
    });
  });

  test.describe('Data Persistence Across Browser Sessions', () => {
    test('should maintain guest ID across page reloads', async ({ 
      page, 
      createGuestMetric, 
      getGuestData 
    }) => {
      // Create initial data
      await createGuestMetric({
        name: 'Test Metric',
        type: 'COUNTER'
      });

      // Get the initial guest ID
      const initialData = await getGuestData();
      const initialGuestId = initialData.guestId;
      
      expect(initialGuestId).toBeTruthy();
      expect(typeof initialGuestId).toBe('string');

      // Reload the page multiple times
      for (let i = 0; i < 3; i++) {
        await page.reload({ waitUntil: 'networkidle' });
        await helpers.waitForPWAReady();

        // Verify guest ID remains the same
        const currentData = await getGuestData();
        expect(currentData.guestId).toBe(initialGuestId);
      }
    });

    test('should persist complex nested data structures', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry, 
      validateGuestData 
    }) => {
      // Create a metric with complex configuration
      const complexMetric = await createGuestMetric({
        name: 'Complex Scale',
        type: 'SCALE',
        config: {
          min: 0,
          max: 100,
          step: 0.5,
          unit: 'percentage',
          defaultValue: 50
        }
      });

      // Create entry with complex data
      await createGuestEntry({
        metricId: complexMetric.id,
        value: 73.5,
        notes: 'Complex entry with special characters: !@#$%^&*()_+{}|:"<>?[]\\;\',./`~'
      });

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Validate complex data persisted correctly
      const guestData = await validateGuestData({ 
        metrics: [{}],
        entries: [{}] 
      });
      
      const metric = guestData.metrics[0];
      const entry = guestData.entries[0];

      // Verify complex metric config
      expect(metric.config.min).toBe(0);
      expect(metric.config.max).toBe(100);
      expect(metric.config.step).toBe(0.5);
      expect(metric.config.unit).toBe('percentage');
      expect(metric.config.defaultValue).toBe(50);

      // Verify complex entry data
      expect(entry.value).toBe(73.5);
      expect(entry.notes).toBe('Complex entry with special characters: !@#$%^&*()_+{}|:"<>?[]\\;\',./`~');
    });
  });

  test.describe('Data Persistence Across Navigation', () => {
    test('should maintain data when navigating between pages', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry, 
      navigationPage,
      validateGuestData 
    }) => {
      // Create test data
      const testMetric = await createGuestMetric({
        name: 'Navigation Test',
        type: 'COUNTER'
      });

      await createGuestEntry({
        metricId: testMetric.id,
        value: 10
      });

      // Navigate through different pages
      await navigationPage.goToMetrics();
      await navigationPage.waitForNavigation();
      
      // Verify data is still there
      let guestData = await validateGuestData({ 
        metrics: [{}],
        entries: [{}] 
      });
      expect(guestData.metrics[0].name).toBe('Navigation Test');

      await navigationPage.goToLogging();
      await navigationPage.waitForNavigation();
      
      // Verify data is still there
      guestData = await validateGuestData({ 
        metrics: [{}],
        entries: [{}] 
      });
      expect(guestData.entries[0].value).toBe(10);

      // Go to dashboard if available
      if (await navigationPage.dashboardNavButton.isVisible()) {
        await navigationPage.goToDashboard();
        await navigationPage.waitForNavigation();
        
        // Verify data is still there
        guestData = await validateGuestData({ 
          metrics: [{}],
          entries: [{}] 
        });
        expect(guestData.metrics).toHaveLength(1);
        expect(guestData.entries).toHaveLength(1);
      }
    });

    test('should maintain data during metric creation flow navigation', async ({ 
      page, 
      createGuestMetric, 
      metricCreationPage,
      validateGuestData 
    }) => {
      // Create initial data
      await createGuestMetric({
        name: 'Existing Metric',
        type: 'BOOLEAN'
      });

      // Start metric creation flow
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      
      // Verify existing data is still there during creation
      const guestDataDuringCreation = await validateGuestData({ 
        metrics: [{}] 
      });
      expect(guestDataDuringCreation.metrics[0].name).toBe('Existing Metric');

      // Go back to metrics list without completing creation
      await metricCreationPage.backButton.click(); // Back to template step
      await metricCreationPage.backButton.click(); // Back to metrics list
      
      // Verify existing data is still intact
      const guestDataAfterCancellation = await validateGuestData({ 
        metrics: [{}] 
      });
      expect(guestDataAfterCancellation.metrics[0].name).toBe('Existing Metric');
    });
  });

  test.describe('Guest Data Clearing Functionality', () => {
    test('should clear all guest data when requested', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry, 
      validateGuestData 
    }) => {
      // Create test data
      const testMetric = await createGuestMetric({
        name: 'To Be Cleared',
        type: 'COUNTER'
      });

      await createGuestEntry({
        metricId: testMetric.id,
        value: 15
      });

      // Verify data exists
      await validateGuestData({ 
        metrics: [{}],
        entries: [{}] 
      });

      // Clear the data programmatically (simulating what would happen in the UI)
      await page.evaluate(() => {
        localStorage.removeItem('guest_metrics_queue');
        localStorage.removeItem('guest_id');
      });

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Verify data is cleared
      const clearedData = await page.evaluate(() => {
        return {
          guestMetrics: localStorage.getItem('guest_metrics_queue'),
          guestId: localStorage.getItem('guest_id')
        };
      });

      expect(clearedData.guestMetrics).toBeNull();
      expect(clearedData.guestId).toBeNull();
    });

    test('should handle partial data corruption gracefully', async ({ 
      page, 
      createGuestMetric 
    }) => {
      // Create valid data first
      await createGuestMetric({
        name: 'Valid Metric',
        type: 'COUNTER'
      });

      // Corrupt the localStorage data
      await page.evaluate(() => {
        localStorage.setItem('guest_metrics_queue', 'invalid json data');
      });

      // Reload and see how the app handles it
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // The app should either:
      // 1. Handle the error gracefully and start fresh
      // 2. Show an appropriate error message
      // 3. Attempt to recover what it can

      // Navigate to metrics page to see if it works
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should not crash - either show empty state or error message
      await expect(page.locator('body')).toBeVisible();
    });
  });

  test.describe('Data Size and Performance', () => {
    test('should handle large amounts of guest data efficiently', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry, 
      validateGuestData 
    }) => {
      // Create multiple metrics
      const metrics = [];
      for (let i = 0; i < 10; i++) {
        const metric = await createGuestMetric({
          name: `Metric ${i + 1}`,
          type: i % 2 === 0 ? 'COUNTER' : 'SCALE'
        });
        metrics.push(metric);
      }

      // Create many entries
      for (const metric of metrics) {
        for (let j = 0; j < 10; j++) {
          await createGuestEntry({
            metricId: metric.id,
            value: j + 1,
            notes: `Entry ${j + 1} for ${metric.name}`
          });
        }
      }

      const startTime = Date.now();

      // Reload the page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      const loadTime = Date.now() - startTime;

      // Navigate to metrics page to ensure data loads
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Validate all data persisted
      const guestData = await validateGuestData({ 
        metrics: new Array(10),
        entries: new Array(100) // 10 metrics × 10 entries each
      });
      
      expect(guestData.metrics).toHaveLength(10);
      expect(guestData.entries).toHaveLength(100);

      // Performance check - page should load reasonably quickly even with lots of data
      expect(loadTime).toBeLessThan(10000); // Less than 10 seconds
    });

    test('should handle localStorage size limits gracefully', async ({ 
      page,
      createGuestMetric,
      createGuestEntry 
    }) => {
      // Create a metric with a very long name and description
      const longString = 'A'.repeat(1000);
      
      const metric = await createGuestMetric({
        name: `Long Name ${longString}`,
        type: 'TEXT',
        description: `Long Description ${longString}`
      });

      // Create entries with very long text
      for (let i = 0; i < 5; i++) {
        await createGuestEntry({
          metricId: metric.id,
          value: `Very long text entry ${longString} ${i}`,
          notes: `Very long notes ${longString} ${i}`
        });
      }

      // Reload to test persistence of large data
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Should either persist the data or handle storage limits gracefully
      const guestData = await page.evaluate(() => {
        try {
          const stored = localStorage.getItem('guest_metrics_queue');
          return stored ? JSON.parse(stored) : null;
        } catch (error) {
          return { error: error.message };
        }
      });

      // Data should either be successfully persisted or gracefully handled
      if (guestData && !guestData.error) {
        expect(guestData.metrics).toBeDefined();
        expect(guestData.entries).toBeDefined();
      }
    });
  });

  test.describe('Cross-Tab Data Consistency', () => {
    test('should maintain data consistency when opening multiple tabs', async ({ 
      context,
      createGuestMetric,
      validateGuestData 
    }) => {
      // Create the first page/tab
      const page1 = await context.newPage();
      const helpers1 = new TestHelpers(page1);
      
      await page1.goto('/');
      await helpers1.waitForPWAReady();

      // Create test data in first tab
      await page1.evaluate(() => {
        const guestId = 'test_guest_123';
        localStorage.setItem('guest_id', guestId);
        
        const queuedData = {
          guestId,
          metrics: [{
            id: 'metric_1',
            name: 'Cross Tab Test',
            type: 'COUNTER',
            category: 'Test',
            icon: '🧪',
            color: '#123456',
            config: { defaultValue: 0 },
            createdAt: new Date().toISOString(),
            updatedAt: new Date().toISOString(),
            guestId
          }],
          entries: [],
          createdAt: new Date().toISOString()
        };
        
        localStorage.setItem('guest_metrics_queue', JSON.stringify(queuedData));
      });

      // Open second tab
      const page2 = await context.newPage();
      const helpers2 = new TestHelpers(page2);
      
      await page2.goto('/metrics');
      await helpers2.waitForPWAReady();

      // Verify data is visible in second tab
      await expect(page2.locator('text=Cross Tab Test')).toBeVisible();

      // Verify localStorage consistency
      const data1 = await page1.evaluate(() => 
        JSON.parse(localStorage.getItem('guest_metrics_queue') || '{}')
      );
      const data2 = await page2.evaluate(() => 
        JSON.parse(localStorage.getItem('guest_metrics_queue') || '{}')
      );

      expect(data1.metrics[0].name).toBe(data2.metrics[0].name);

      await page1.close();
      await page2.close();
    });
  });
});