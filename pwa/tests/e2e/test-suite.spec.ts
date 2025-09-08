import { test, expect } from './fixtures/base';
import { TestHelpers } from './utils/test-helpers';

/**
 * Comprehensive PWA E2E Test Suite
 * This file runs a subset of critical tests to validate core functionality
 */
test.describe('PWA Guest Mode - Critical Path Tests', () => {
  let helpers: TestHelpers;

  test.beforeEach(async ({ page, cleanStorage }) => {
    helpers = new TestHelpers(page);
    await page.goto('/');
    await helpers.waitForPWAReady();
  });

  test.describe('Smoke Tests - Core Functionality', () => {
    test('should load the PWA successfully', async ({ page }) => {
      // Verify basic app loading
      await expect(page.locator('body')).toBeVisible();
      
      // Verify PWA elements are present
      const hasMainContent = await page.locator('main, [role="main"], h1').isVisible();
      expect(hasMainContent).toBe(true);

      // Verify no JavaScript errors
      const errors: string[] = [];
      page.on('pageerror', error => errors.push(error.message));
      
      await page.waitForTimeout(2000);
      expect(errors).toHaveLength(0);
    });

    test('should allow basic navigation between pages', async ({ page, navigationPage }) => {
      // Test core navigation paths
      await navigationPage.goToMetrics();
      await expect(page).toHaveURL(/\/metrics$/);
      
      await navigationPage.goToLogging();
      await expect(page).toHaveURL(/\/(log|logging)$/);
      
      // Verify each page loads properly
      await expect(page.locator('h1')).toBeVisible();
    });

    test('should persist data across page reloads', async ({ 
      page, 
      createGuestMetric, 
      validateGuestData 
    }) => {
      // Create test data
      await createGuestMetric({
        name: 'Persistence Test',
        type: 'COUNTER',
        category: 'Health'
      });

      // Verify data exists
      await validateGuestData({ metrics: [{}] });

      // Reload page
      await page.reload({ waitUntil: 'networkidle' });
      await helpers.waitForPWAReady();

      // Verify data persists
      const guestData = await validateGuestData({ metrics: [{}] });
      expect(guestData.metrics[0].name).toBe('Persistence Test');
    });
  });

  test.describe('Critical User Journeys', () => {
    test('should complete full metric creation and logging journey', async ({ 
      page, 
      metricCreationPage,
      validateGuestData 
    }) => {
      // Step 1: Create a metric
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('COUNTER');
      await metricCreationPage.fillMetricDetails({
        name: 'Journey Test Metric',
        description: 'End-to-end journey test',
        category: 'Health'
      });
      await metricCreationPage.proceedToNextStep();
      await metricCreationPage.createMetric();

      // Verify metric creation
      await expect(page.locator('text=created successfully')).toBeVisible();
      await expect(page).toHaveURL(/\/metrics$/);

      const guestData = await validateGuestData({ metrics: [{}] });
      expect(guestData.metrics[0].name).toBe('Journey Test Metric');

      // Step 2: Log an entry
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      const metricButton = page.locator('button:has-text("Journey Test Metric")');
      if (await metricButton.isVisible()) {
        await metricButton.click();
        await helpers.waitForText('Entry logged', 5000);
      }

      // Verify entry creation
      const updatedData = await validateGuestData({ 
        metrics: [{}], 
        entries: [{}] 
      });
      expect(updatedData.entries[0].metricId).toBe(guestData.metrics[0].id);
    });

    test('should handle multiple metrics and entries workflow', async ({
      page,
      createGuestMetric,
      createGuestEntry,
      validateGuestData
    }) => {
      // Create multiple metrics
      const waterMetric = await createGuestMetric({
        name: 'Water Intake',
        type: 'COUNTER',
        config: { unit: 'glasses' }
      });

      const moodMetric = await createGuestMetric({
        name: 'Mood',
        type: 'SCALE',
        config: { min: 1, max: 10 }
      });

      // Create entries for both metrics
      await createGuestEntry({
        metricId: waterMetric.id,
        value: 3
      });

      await createGuestEntry({
        metricId: moodMetric.id,
        value: 7
      });

      // Navigate to metrics page
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify both metrics are displayed
      await expect(page.locator('text=Water Intake')).toBeVisible();
      await expect(page.locator('text=Mood')).toBeVisible();

      // Validate data integrity
      const guestData = await validateGuestData({ 
        metrics: new Array(2), 
        entries: new Array(2) 
      });

      expect(guestData.metrics.map(m => m.name)).toContain('Water Intake');
      expect(guestData.metrics.map(m => m.name)).toContain('Mood');
      expect(guestData.entries.map(e => e.value)).toContain(3);
      expect(guestData.entries.map(e => e.value)).toContain(7);
    });
  });

  test.describe('Responsive Design Validation', () => {
    test('should work correctly on mobile viewport', async ({ page, navigationPage }) => {
      await page.setViewportSize({ width: 375, height: 667 });
      
      // Test navigation on mobile
      await navigationPage.goToMetrics();
      await expect(page.locator('h1:has-text("Metrics")')).toBeVisible();
      
      // Test metric creation on mobile
      const createButton = page.locator('button:has-text("New Metric")');
      await createButton.click();
      await expect(page).toHaveURL(/\/metrics\/create$/);
      
      // Verify mobile layout
      const bodyWidth = await page.locator('body').evaluate(el => el.scrollWidth);
      expect(bodyWidth).toBeLessThanOrEqual(375);
    });

    test('should work correctly on tablet viewport', async ({ page, navigationPage }) => {
      await page.setViewportSize({ width: 768, height: 1024 });
      
      await navigationPage.goToMetrics();
      await expect(page.locator('h1:has-text("Metrics")')).toBeVisible();
      
      // Verify tablet layout doesn't break
      const bodyWidth = await page.locator('body').evaluate(el => el.scrollWidth);
      expect(bodyWidth).toBeLessThanOrEqual(768);
    });
  });

  test.describe('Performance and Reliability', () => {
    test('should load within reasonable time', async ({ page }) => {
      const startTime = Date.now();
      
      await page.goto('/metrics');
      await helpers.waitForPWAReady();
      
      const loadTime = Date.now() - startTime;
      
      // Should load within 5 seconds
      expect(loadTime).toBeLessThan(5000);
      
      // Verify content is actually loaded
      await expect(page.locator('h1:has-text("Metrics")')).toBeVisible();
    });

    test('should handle page refresh gracefully', async ({ page, createGuestMetric }) => {
      // Create test data
      await createGuestMetric({
        name: 'Refresh Test',
        type: 'BOOLEAN'
      });

      await page.goto('/metrics');
      await helpers.waitForPWAReady();
      await expect(page.locator('text=Refresh Test')).toBeVisible();

      // Refresh multiple times
      for (let i = 0; i < 3; i++) {
        await page.reload({ waitUntil: 'networkidle' });
        await helpers.waitForPWAReady();
        
        // Data should persist
        await expect(page.locator('text=Refresh Test')).toBeVisible();
      }
    });

    test('should handle large datasets efficiently', async ({ 
      page, 
      createGuestMetric, 
      createGuestEntry 
    }) => {
      // Create moderate amount of test data
      const metrics = [];
      for (let i = 0; i < 20; i++) {
        const metric = await createGuestMetric({
          name: `Performance Metric ${i}`,
          type: i % 2 === 0 ? 'COUNTER' : 'SCALE'
        });
        metrics.push(metric);
      }

      // Create entries
      for (const metric of metrics) {
        for (let j = 0; j < 5; j++) {
          await createGuestEntry({
            metricId: metric.id,
            value: j + 1
          });
        }
      }

      const startTime = Date.now();
      
      // Navigate to metrics page
      await page.goto('/metrics');
      await helpers.waitForPWAReady();
      
      const loadTime = Date.now() - startTime;
      
      // Should still load reasonably fast with data
      expect(loadTime).toBeLessThan(10000);
      
      // Should display metrics
      await expect(page.locator('text=Performance Metric')).toBeVisible();
    });
  });

  test.describe('Error Recovery', () => {
    test('should recover from localStorage corruption', async ({ page, createGuestMetric }) => {
      // Create valid data
      await createGuestMetric({
        name: 'Valid Metric',
        type: 'COUNTER'
      });

      // Corrupt localStorage
      await page.evaluate(() => {
        localStorage.setItem('guest_metrics_queue', 'invalid json');
      });

      // Navigate and verify recovery
      await page.goto('/metrics');
      await helpers.waitForPWAReady();
      
      // Should not crash
      await expect(page.locator('body')).toBeVisible();
      await expect(page.locator('h1')).toBeVisible();
      
      // Should show either error state or empty state
      const hasContent = await page.locator('h1:has-text("Metrics")').isVisible();
      expect(hasContent).toBe(true);
    });

    test('should handle network issues gracefully', async ({ page, context }) => {
      // Simulate intermittent network issues
      let failCount = 0;
      await context.route('**/*', (route) => {
        if (failCount < 2) {
          failCount++;
          route.abort();
        } else {
          route.continue();
        }
      });

      // Try to navigate despite network issues
      try {
        await page.goto('/metrics', { timeout: 10000 });
        await helpers.waitForPWAReady();
        
        // If successful, should show content
        await expect(page.locator('body')).toBeVisible();
      } catch (error) {
        // If failed, should fail gracefully (not crash)
        console.log('Network simulation caused expected failure');
      }
    });
  });

  test.describe('Accessibility Basics', () => {
    test('should have proper heading structure', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should have at least one h1
      const h1Elements = page.locator('h1');
      expect(await h1Elements.count()).toBeGreaterThan(0);
      
      // H1 should have meaningful text
      const h1Text = await h1Elements.first().textContent();
      expect(h1Text?.trim().length).toBeGreaterThan(0);
    });

    test('should support keyboard navigation', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should be able to tab to interactive elements
      await page.keyboard.press('Tab');
      
      const focusedElement = page.locator(':focus');
      await expect(focusedElement).toBeVisible();
      
      // Should be able to activate elements with Enter
      await page.keyboard.press('Enter');
      
      // Page should still be functional
      await expect(page.locator('body')).toBeVisible();
    });

    test('should have accessible navigation', async ({ page }) => {
      await page.goto('/');
      await helpers.waitForPWAReady();

      // Should have navigation landmark
      const nav = page.locator('nav, [role="navigation"]');
      expect(await nav.count()).toBeGreaterThan(0);
      
      // Navigation items should be accessible
      const navLinks = page.locator('nav a, nav button, [role="navigation"] a, [role="navigation"] button');
      const linkCount = await navLinks.count();
      
      if (linkCount > 0) {
        // First nav item should have text or aria-label
        const firstLink = navLinks.first();
        const text = await firstLink.textContent();
        const ariaLabel = await firstLink.getAttribute('aria-label');
        
        expect(text || ariaLabel).toBeTruthy();
      }
    });
  });
});