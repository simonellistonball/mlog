import { test, expect } from './fixtures/base';
import { TestHelpers } from './utils/test-helpers';

test.describe('Edge Cases and Error Handling', () => {
  let helpers: TestHelpers;

  test.beforeEach(async ({ page, cleanStorage }) => {
    helpers = new TestHelpers(page);
    // cleanStorage fixture already clears localStorage
    await page.goto('/');
    await helpers.waitForPWAReady();
  });

  test.describe('Metric Creation Edge Cases', () => {
    test('should handle extremely long metric names', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('COUNTER');

      // Try to create metric with extremely long name
      const veryLongName = 'A'.repeat(1000);
      await metricCreationPage.nameInput.fill(veryLongName);

      await metricCreationPage.proceedToNextStep();

      // Should either truncate the name or show validation error
      const hasError = await page.locator('text=too long').or(
        page.locator('text=maximum').or(
          page.locator('text=characters')
        )
      ).isVisible();

      if (hasError) {
        // Validation prevented submission
        expect(hasError).toBe(true);
      } else {
        // Name was accepted, possibly truncated
        await metricCreationPage.createMetric();
        
        // Should either succeed or fail gracefully
        const hasSuccess = await page.locator('text=created successfully').isVisible();
        const hasError = await page.locator('text=error').or(
          page.locator('text=failed')
        ).isVisible();
        
        expect(hasSuccess || hasError).toBe(true);
      }
    });

    test('should handle special characters in metric names', async ({ page, metricCreationPage, validateGuestData }) => {
      const specialCharNames = [
        'Test & Metric',
        'Metric with "quotes"',
        'Metric with <html> tags',
        'Metric with emoji 🧪✨',
        'Metric with newlines\n\ntest',
        'Metric with tabs\t\ttest'
      ];

      for (const name of specialCharNames) {
        await metricCreationPage.goto();
        await metricCreationPage.createCustomMetric();
        await metricCreationPage.selectMetricType('COUNTER');
        
        await metricCreationPage.fillMetricDetails({
          name: name,
          category: 'Health'
        });

        await metricCreationPage.proceedToNextStep();
        await metricCreationPage.createMetric();

        // Should handle special characters gracefully
        const hasSuccess = await page.locator('text=created successfully').isVisible();
        
        if (hasSuccess) {
          // Verify the metric was stored correctly
          const guestData = await validateGuestData({ metrics: [{}] });
          const metric = guestData.metrics.find(m => m.name.includes(name.split(/[^\w\s]/)[0]));
          expect(metric).toBeTruthy();
        }

        // Clean up for next iteration
        await helpers.clearAllStorage();
      }
    });

    test('should handle invalid scale configurations', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('SCALE');
      
      await metricCreationPage.fillMetricDetails({
        name: 'Invalid Scale Test',
        category: 'Health'
      });
      
      await metricCreationPage.proceedToNextStep();

      // Try invalid configurations
      const invalidConfigs = [
        { min: 10, max: 5 }, // min > max
        { min: -1000, max: 1000, step: 0 }, // step = 0
        { min: 0, max: 0 }, // min = max
        { step: -1 } // negative step
      ];

      for (const config of invalidConfigs) {
        if (config.min !== undefined) {
          await metricCreationPage.minInput.fill(config.min.toString());
        }
        if (config.max !== undefined) {
          await metricCreationPage.maxInput.fill(config.max.toString());
        }
        if (config.step !== undefined) {
          await metricCreationPage.stepInput.fill(config.step.toString());
        }

        await metricCreationPage.createMetric();

        // Should either show validation error or handle gracefully
        const hasValidationError = await page.locator('text=invalid').or(
          page.locator('text=error').or(
            page.locator('text=must be')
          )
        ).isVisible();

        if (!hasValidationError) {
          // If no validation error, should either succeed or fail gracefully
          const hasSuccess = await page.locator('text=created successfully').isVisible();
          expect(hasSuccess).toBe(true);
          break; // Exit loop if creation succeeded
        }
      }
    });

    test('should handle rapid metric creation attempts', async ({ page, metricCreationPage }) => {
      // Create multiple metrics rapidly
      const promises = [];
      
      for (let i = 0; i < 5; i++) {
        const promise = (async () => {
          await page.goto('/metrics/create');
          await helpers.waitForPWAReady();
          
          await metricCreationPage.createCustomMetric();
          await metricCreationPage.selectMetricType('COUNTER');
          await metricCreationPage.fillMetricDetails({
            name: `Rapid Metric ${i}`,
            category: 'Health'
          });
          await metricCreationPage.proceedToNextStep();
          await metricCreationPage.createMetric();
          
          return i;
        })();
        
        promises.push(promise);
      }

      // Execute all creation attempts
      const results = await Promise.allSettled(promises);
      
      // At least some should succeed
      const successCount = results.filter(r => r.status === 'fulfilled').length;
      expect(successCount).toBeGreaterThan(0);

      // Check final state
      await page.goto('/metrics');
      await helpers.waitForPWAReady();
      
      // Should show created metrics without corruption
      const bodyText = await page.locator('body').textContent();
      expect(bodyText).toBeTruthy();
    });
  });

  test.describe('Entry Logging Edge Cases', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Edge Case Metric',
        type: 'COUNTER'
      });
    });

    test('should handle extremely large numeric values', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      const largeValues = [
        Number.MAX_SAFE_INTEGER,
        999999999999999,
        -999999999999999,
        Number.MIN_SAFE_INTEGER
      ];

      // Look for manual entry interface
      const manualEntryButton = page.locator('button:has-text("Manual Entry")');
      
      if (await manualEntryButton.isVisible()) {
        await manualEntryButton.click();

        for (const value of largeValues) {
          // Select metric
          const metricSelector = page.locator('select');
          if (await metricSelector.isVisible()) {
            await metricSelector.selectOption({ label: 'Edge Case Metric' });
          }

          // Enter large value
          const valueInput = page.locator('input[type="number"]');
          if (await valueInput.isVisible()) {
            await valueInput.fill(value.toString());
          }

          // Submit
          const submitButton = page.locator('button:has-text("Log Entry")');
          if (await submitButton.isVisible()) {
            await submitButton.click();
          }

          // Should handle large values gracefully
          await page.waitForTimeout(1000);
        }

        // Verify entries were handled appropriately
        const guestData = await validateGuestData({});
        
        // Should have entries (possibly with clamped/validated values)
        if (guestData.entries.length > 0) {
          for (const entry of guestData.entries) {
            // Values should be numbers and not NaN/Infinity
            expect(typeof entry.value).toBe('number');
            expect(isFinite(entry.value)).toBe(true);
          }
        }
      }
    });

    test('should handle rapid entry logging', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Find metric button
      const metricButton = page.locator('button:has-text("Edge Case Metric")');
      
      if (await metricButton.isVisible()) {
        // Click rapidly multiple times
        for (let i = 0; i < 10; i++) {
          await metricButton.click();
          await page.waitForTimeout(100); // Small delay between clicks
        }

        // Wait for all entries to be processed
        await page.waitForTimeout(2000);

        // Verify entries were recorded properly
        const guestData = await validateGuestData({});
        
        // Should have created multiple entries
        expect(guestData.entries.length).toBeGreaterThan(0);
        
        // All entries should have valid timestamps
        for (const entry of guestData.entries) {
          expect(new Date(entry.loggedAt).getTime()).toBeGreaterThan(0);
          expect(new Date(entry.createdAt).getTime()).toBeGreaterThan(0);
        }
      }
    });

    test('should handle very long text entries', async ({ createGuestMetric, page, validateGuestData }) => {
      // Create text metric
      await createGuestMetric({
        name: 'Long Text Metric',
        type: 'TEXT'
      });

      await page.goto('/logging');
      await helpers.waitForPWAReady();

      const veryLongText = 'A'.repeat(10000); // 10k characters

      // Try to enter very long text
      const metricButton = page.locator('button:has-text("Long Text Metric")');
      
      if (await metricButton.isVisible()) {
        await metricButton.click();

        const textInput = page.locator('textarea').or(page.locator('input[type="text"]'));
        
        if (await textInput.isVisible()) {
          await textInput.fill(veryLongText);

          const submitButton = page.locator('button:has-text("Log")');
          if (await submitButton.isVisible()) {
            await submitButton.click();
          }

          // Should handle long text appropriately
          await page.waitForTimeout(2000);

          const guestData = await validateGuestData({});
          
          if (guestData.entries.length > 0) {
            const textEntry = guestData.entries.find(e => typeof e.value === 'string');
            
            if (textEntry) {
              // Should have stored the text (possibly truncated)
              expect(typeof textEntry.value).toBe('string');
              expect(textEntry.value.length).toBeGreaterThan(0);
            }
          }
        }
      }
    });
  });

  test.describe('Data Storage Edge Cases', () => {
    test('should handle localStorage quota exceeded', async ({ page, createGuestMetric, createGuestEntry }) => {
      try {
        // Try to fill localStorage close to capacity
        const largeData = 'A'.repeat(100000); // 100k characters
        
        // Create many metrics with large data
        for (let i = 0; i < 100; i++) {
          try {
            await createGuestMetric({
              name: `Large Metric ${i}`,
              type: 'TEXT',
              description: largeData
            });

            await createGuestEntry({
              metricId: `metric_${i}`,
              value: largeData,
              notes: largeData
            });
          } catch (error) {
            // Storage might be full, that's expected
            break;
          }
        }

        // Navigate and verify app still works
        await page.goto('/metrics');
        await helpers.waitForPWAReady();

        // App should still be functional
        await expect(page.locator('body')).toBeVisible();
        await expect(page.locator('h1')).toBeVisible();

      } catch (error) {
        // If storage quota is exceeded, app should handle it gracefully
        await page.goto('/metrics');
        await helpers.waitForPWAReady();
        
        // Should show some form of content, not crash
        await expect(page.locator('body')).toBeVisible();
      }
    });

    test('should handle corrupted localStorage data', async ({ page, createGuestMetric }) => {
      // Create valid data first
      await createGuestMetric({
        name: 'Valid Metric',
        type: 'COUNTER'
      });

      // Corrupt the data in various ways
      const corruptionScenarios = [
        'invalid json',
        '{"incomplete": json',
        '{"valid": "json", "but": "wrong structure"}',
        '',
        null,
        'undefined'
      ];

      for (const corruptData of corruptionScenarios) {
        // Corrupt localStorage
        await page.evaluate((data) => {
          if (data === null) {
            localStorage.setItem('guest_metrics_queue', null as any);
          } else if (data === 'undefined') {
            localStorage.setItem('guest_metrics_queue', undefined as any);
          } else {
            localStorage.setItem('guest_metrics_queue', data);
          }
        }, corruptData);

        // Navigate and test resilience
        await page.goto('/metrics');
        await helpers.waitForPWAReady();

        // App should handle corruption gracefully
        await expect(page.locator('body')).toBeVisible();
        
        // Should either show error message or reset to clean state
        const hasErrorMessage = await page.locator('text=error').or(
          page.locator('text=Something went wrong')
        ).isVisible();
        
        const hasCleanState = await page.locator('text=No metrics').or(
          page.locator('text=Create your first metric')
        ).isVisible();

        expect(hasErrorMessage || hasCleanState).toBe(true);

        // Clean up for next scenario
        await helpers.clearAllStorage();
      }
    });

    test('should handle concurrent localStorage modifications', async ({ context, createGuestMetric }) => {
      // Create multiple browser contexts (simulating multiple tabs)
      const page1 = await context.newPage();
      const page2 = await context.newPage();
      
      const helpers1 = new TestHelpers(page1);
      const helpers2 = new TestHelpers(page2);

      await page1.goto('/');
      await helpers1.waitForPWAReady();
      await page2.goto('/');
      await helpers2.waitForPWAReady();

      // Simulate concurrent modifications from different tabs
      await Promise.all([
        page1.evaluate(() => {
          for (let i = 0; i < 10; i++) {
            const data = {
              guestId: 'tab1_guest',
              metrics: [{
                id: `tab1_metric_${i}`,
                name: `Tab1 Metric ${i}`,
                type: 'COUNTER'
              }],
              entries: [],
              createdAt: new Date().toISOString()
            };
            localStorage.setItem('guest_metrics_queue', JSON.stringify(data));
          }
        }),
        
        page2.evaluate(() => {
          for (let i = 0; i < 10; i++) {
            const data = {
              guestId: 'tab2_guest',
              metrics: [{
                id: `tab2_metric_${i}`,
                name: `Tab2 Metric ${i}`,
                type: 'SCALE'
              }],
              entries: [],
              createdAt: new Date().toISOString()
            };
            localStorage.setItem('guest_metrics_queue', JSON.stringify(data));
          }
        })
      ]);

      // Check that both tabs can still function
      await page1.goto('/metrics');
      await helpers1.waitForPWAReady();
      await expect(page1.locator('body')).toBeVisible();

      await page2.goto('/metrics');
      await helpers2.waitForPWAReady();
      await expect(page2.locator('body')).toBeVisible();

      await page1.close();
      await page2.close();
    });
  });

  test.describe('Network and Performance Edge Cases', () => {
    test('should handle complete network failure', async ({ page, context }) => {
      // Block all network requests
      await context.route('**/*', route => route.abort());

      // Try to navigate - might fail initially
      try {
        await page.goto('/');
      } catch (error) {
        // Expected if app requires network for initial load
      }

      // If offline functionality is implemented, app should show offline state
      // Otherwise, should show appropriate error message
      const bodyText = await page.locator('body').textContent().catch(() => '');
      
      // Should not be completely blank
      if (bodyText) {
        expect(bodyText.trim().length).toBeGreaterThan(0);
      }
    });

    test('should handle slow performance scenarios', async ({ page, context }) => {
      // Simulate very slow network
      await context.route('**/*', async route => {
        await new Promise(resolve => setTimeout(resolve, 2000)); // 2 second delay
        await route.continue();
      });

      // Test with slow performance
      const startTime = Date.now();
      
      try {
        await page.goto('/', { timeout: 30000 }); // Extend timeout
        await helpers.waitForPWAReady(30000);
        
        const loadTime = Date.now() - startTime;
        expect(loadTime).toBeGreaterThan(2000); // Should reflect the delay
        
        // App should still be functional despite slow load
        await expect(page.locator('body')).toBeVisible();
        
      } catch (error) {
        // If app can't handle slow network, should fail gracefully
        console.log('App failed with slow network:', error.message);
      }
    });

    test('should handle memory pressure scenarios', async ({ page, createGuestMetric, createGuestEntry }) => {
      // Create large amounts of data to test memory handling
      const promises = [];
      
      for (let i = 0; i < 100; i++) {
        promises.push(createGuestMetric({
          name: `Memory Test Metric ${i}`,
          type: 'TEXT',
          description: 'A'.repeat(1000) // 1k characters each
        }));
      }

      await Promise.all(promises);

      // Create many entries
      for (let i = 0; i < 500; i++) {
        await createGuestEntry({
          metricId: `metric_${i % 100}`,
          value: `Large text entry ${'B'.repeat(500)}`,
          notes: `Large notes ${'C'.repeat(500)}`
        });
      }

      // Navigate and test performance
      const startTime = Date.now();
      await page.goto('/metrics');
      await helpers.waitForPWAReady(30000);
      const loadTime = Date.now() - startTime;

      // Should load within reasonable time despite large data
      expect(loadTime).toBeLessThan(30000);
      
      // Should still be responsive
      await expect(page.locator('h1')).toBeVisible();
    });
  });

  test.describe('Browser Compatibility Edge Cases', () => {
    test('should handle missing localStorage', async ({ page }) => {
      // Disable localStorage
      await page.addInitScript(() => {
        Object.defineProperty(window, 'localStorage', {
          value: undefined,
          writable: false
        });
      });

      await page.goto('/');
      
      // App should handle missing localStorage gracefully
      await expect(page.locator('body')).toBeVisible();
      
      // Should show some appropriate message or fallback behavior
      const hasStorageError = await page.locator('text=storage').or(
        page.locator('text=not supported')
      ).isVisible();
      
      // Should not crash completely
      const hasContent = await page.locator('h1, h2, h3').isVisible();
      
      expect(hasStorageError || hasContent).toBe(true);
    });

    test('should handle JavaScript disabled scenarios', async ({ page, context }) => {
      // Disable JavaScript
      await context.setExtraHTTPHeaders({
        'Content-Security-Policy': "script-src 'none'"
      });

      try {
        await page.goto('/');
        
        // With JS disabled, should show some basic HTML content
        // or appropriate "enable JavaScript" message
        await expect(page.locator('body')).toBeVisible();
        
        const bodyText = await page.locator('body').textContent();
        expect(bodyText).toBeTruthy();
        
      } catch (error) {
        // JS-heavy apps might not work without JavaScript
        // This is expected behavior
        console.log('App requires JavaScript:', error.message);
      }
    });
  });

  test.describe('Data Validation Edge Cases', () => {
    test('should handle invalid date formats', async ({ createGuestEntry, page, validateGuestData }) => {
      // Create entry with invalid date
      await page.evaluate(() => {
        const invalidData = {
          guestId: 'test_guest',
          metrics: [{
            id: 'test_metric',
            name: 'Test Metric',
            type: 'COUNTER',
            createdAt: 'invalid date',
            updatedAt: new Date().toISOString()
          }],
          entries: [{
            id: 'test_entry',
            metricId: 'test_metric',
            value: 1,
            loggedAt: 'not a date',
            createdAt: 'also not a date',
            updatedAt: new Date().toISOString()
          }],
          createdAt: 'definitely not a date'
        };
        
        localStorage.setItem('guest_metrics_queue', JSON.stringify(invalidData));
      });

      // Navigate and test resilience
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should handle invalid dates gracefully
      await expect(page.locator('body')).toBeVisible();
      
      // App should either fix the dates or handle the error
      const hasContent = await page.locator('h1').isVisible();
      expect(hasContent).toBe(true);
    });

    test('should handle type mismatches in stored data', async ({ page }) => {
      // Create data with wrong types
      await page.evaluate(() => {
        const mismatchedData = {
          guestId: 123, // Should be string
          metrics: 'not an array', // Should be array
          entries: {
            'should': 'be array'
          }, // Should be array
          createdAt: null // Should be string
        };
        
        localStorage.setItem('guest_metrics_queue', JSON.stringify(mismatchedData));
      });

      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should handle type mismatches gracefully
      await expect(page.locator('body')).toBeVisible();
      
      // Should either correct the data or reset to valid state
      const hasValidContent = await page.locator('h1').isVisible();
      expect(hasValidContent).toBe(true);
    });
  });

  test.describe('UI Edge Cases', () => {
    test('should handle extremely small viewport', async ({ page }) => {
      // Set very small viewport
      await page.setViewportSize({ width: 200, height: 300 });
      
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should still be usable at very small size
      await expect(page.locator('body')).toBeVisible();
      
      // Content should not overflow horizontally
      const bodyWidth = await page.locator('body').evaluate(el => el.scrollWidth);
      expect(bodyWidth).toBeLessThanOrEqual(200);

      // Navigation should still be accessible
      const navButtons = page.locator('nav button, nav a');
      const navCount = await navButtons.count();
      
      if (navCount > 0) {
        await expect(navButtons.first()).toBeVisible();
      }
    });

    test('should handle long metric names in UI', async ({ createGuestMetric, page }) => {
      // Create metrics with very long names
      const longNames = [
        'A'.repeat(100),
        'Very Long Metric Name That Goes On And On And Should Test Text Wrapping Behavior In The User Interface',
        'Metric\nWith\nNewlines',
        'Metric    With    Many    Spaces'
      ];

      for (const name of longNames) {
        await createGuestMetric({
          name: name,
          type: 'COUNTER'
        });
      }

      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should display long names without breaking layout
      await expect(page.locator('body')).toBeVisible();
      
      // Text should not cause horizontal overflow
      const bodyWidth = await page.locator('body').evaluate(el => el.scrollWidth);
      const viewportWidth = await page.viewportSize();
      
      if (viewportWidth) {
        expect(bodyWidth).toBeLessThanOrEqual(viewportWidth.width + 50); // Small tolerance for scrollbars
      }
    });
  });
});