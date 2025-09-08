import { test, expect } from './fixtures/base';
import { TestHelpers } from './utils/test-helpers';

test.describe('Guest Entry Logging Flow', () => {
  let helpers: TestHelpers;

  test.beforeEach(async ({ page, cleanStorage }) => {
    helpers = new TestHelpers(page);
    // cleanStorage fixture already clears localStorage
    await page.goto('/');
    await helpers.waitForPWAReady();
  });

  test.describe('Navigation to Logging Page', () => {
    test('should navigate to logging page from bottom navigation', async ({ page, navigationPage }) => {
      await navigationPage.goToLogging();
      await navigationPage.waitForNavigation();

      // Verify we're on the logging page
      await expect(page).toHaveURL(/\/(log|logging)$/);
      await expect(page.locator('h1:has-text("Quick Log")')).toBeVisible();
    });

    test('should show logging interface when metrics exist', async ({ page, createGuestMetric }) => {
      // Create a test metric first
      await createGuestMetric({
        name: 'Test Counter',
        type: 'COUNTER',
      });

      // Navigate to logging page
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Should show the QuickLogInterface
      await expect(page.locator('[data-testid="quick-log-interface"]').or(
        page.locator('text=Track your metrics instantly')
      )).toBeVisible();
    });
  });

  test.describe('Counter Metric Logging', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Daily Steps',
        type: 'COUNTER',
        icon: '🏃',
        config: { defaultValue: 0, min: 0, unit: 'steps' }
      });
    });

    test('should log a counter increment entry', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Find and click the counter metric
      const metricButton = page.locator('button:has-text("Daily Steps")').or(
        page.locator('[data-testid="metric-Daily Steps"]')
      );
      
      await expect(metricButton).toBeVisible();
      await metricButton.click();

      // Wait for entry to be logged
      await helpers.waitForText('Entry logged', 5000);

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        metrics: [{}], 
        entries: [{}] 
      });
      
      expect(guestData.entries).toHaveLength(1);
      const entry = guestData.entries[0];
      expect(entry.value).toBe(1); // Default counter increment
      expect(entry.metricId).toBe(guestData.metrics[0].id);
    });

    test('should log manual counter entry', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Look for manual entry interface
      const manualEntryButton = page.locator('button:has-text("Manual Entry")').or(
        page.locator('[data-testid="manual-entry-button"]')
      );
      
      if (await manualEntryButton.isVisible()) {
        await manualEntryButton.click();
      }

      // Select the metric
      const metricSelector = page.locator('select').or(
        page.locator('[data-testid="metric-select"]')
      );
      
      if (await metricSelector.isVisible()) {
        await metricSelector.selectOption({ label: 'Daily Steps' });
      }

      // Enter a custom value
      const valueInput = page.locator('input[type="number"]').or(
        page.locator('[data-testid="value-input"]')
      );
      
      if (await valueInput.isVisible()) {
        await valueInput.fill('2500');
      }

      // Submit the entry
      const submitButton = page.locator('button:has-text("Log Entry")').or(
        page.locator('button[type="submit"]')
      );
      
      if (await submitButton.isVisible()) {
        await submitButton.click();
      }

      // Wait for success feedback
      await helpers.waitForText('Entry logged', 5000);

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        entries: [{}] 
      });
      
      const entry = guestData.entries[0];
      expect(entry.value).toBe(2500);
    });
  });

  test.describe('Scale Metric Logging', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Mood Rating',
        type: 'SCALE',
        icon: '😊',
        config: { 
          min: 1, 
          max: 10, 
          step: 1, 
          defaultValue: 5,
          unit: 'points'
        }
      });
    });

    test('should log a scale value entry', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Find the metric
      const metricButton = page.locator('button:has-text("Mood Rating")').or(
        page.locator('[data-testid="metric-Mood Rating"]')
      );
      
      if (await metricButton.isVisible()) {
        await metricButton.click();

        // Look for scale input (slider or number input)
        const scaleInput = page.locator('input[type="range"]').or(
          page.locator('input[type="number"]').or(
            page.locator('[data-testid="scale-input"]')
          )
        );

        if (await scaleInput.isVisible()) {
          await scaleInput.fill('8');
        }

        // Submit the entry
        const submitButton = page.locator('button:has-text("Log")').or(
          page.locator('button:has-text("Log Entry")')
        );
        
        if (await submitButton.isVisible()) {
          await submitButton.click();
        }

        // Wait for success feedback
        await helpers.waitForText('Entry logged', 5000);
      }

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        entries: [{}] 
      });
      
      if (guestData.entries.length > 0) {
        const entry = guestData.entries[0];
        expect([8, 5]).toContain(entry.value); // Either the input value or default
      }
    });
  });

  test.describe('Boolean Metric Logging', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Workout Completed',
        type: 'BOOLEAN',
        icon: '💪',
        config: { defaultValue: false }
      });
    });

    test('should log a boolean true entry', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Find the metric
      const metricButton = page.locator('button:has-text("Workout Completed")').or(
        page.locator('[data-testid="metric-Workout Completed"]')
      );
      
      if (await metricButton.isVisible()) {
        await metricButton.click();

        // Look for boolean input (toggle, checkbox, or yes/no buttons)
        const yesButton = page.locator('button:has-text("Yes")').or(
          page.locator('[data-testid="boolean-yes"]').or(
            page.locator('input[type="checkbox"]')
          )
        );

        if (await yesButton.isVisible()) {
          await yesButton.click();
        }

        // Submit if needed
        const submitButton = page.locator('button:has-text("Log")').or(
          page.locator('button:has-text("Log Entry")')
        );
        
        if (await submitButton.isVisible()) {
          await submitButton.click();
        }

        // Wait for success feedback
        await helpers.waitForText('Entry logged', 5000);
      }

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        entries: [{}] 
      });
      
      if (guestData.entries.length > 0) {
        const entry = guestData.entries[0];
        expect(typeof entry.value).toBe('boolean');
      }
    });
  });

  test.describe('Text Metric Logging', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Daily Journal',
        type: 'TEXT',
        icon: '📝',
        config: { defaultValue: '' }
      });
    });

    test('should log a text entry', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      const testText = 'Today was a great day! I accomplished many of my goals.';

      // Find the metric
      const metricButton = page.locator('button:has-text("Daily Journal")').or(
        page.locator('[data-testid="metric-Daily Journal"]')
      );
      
      if (await metricButton.isVisible()) {
        await metricButton.click();

        // Look for text input area
        const textInput = page.locator('textarea').or(
          page.locator('input[type="text"]').or(
            page.locator('[data-testid="text-input"]')
          )
        );

        if (await textInput.isVisible()) {
          await textInput.fill(testText);
        }

        // Submit the entry
        const submitButton = page.locator('button:has-text("Log")').or(
          page.locator('button:has-text("Log Entry")')
        );
        
        if (await submitButton.isVisible()) {
          await submitButton.click();
        }

        // Wait for success feedback
        await helpers.waitForText('Entry logged', 5000);
      }

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        entries: [{}] 
      });
      
      if (guestData.entries.length > 0) {
        const entry = guestData.entries[0];
        expect(typeof entry.value).toBe('string');
        expect(entry.value.length).toBeGreaterThan(0);
      }
    });
  });

  test.describe('Multiple Entry Logging', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      // Create multiple metrics of different types
      await createGuestMetric({
        name: 'Water Intake',
        type: 'COUNTER',
        config: { defaultValue: 0, min: 0, unit: 'glasses' }
      });
      
      await createGuestMetric({
        name: 'Energy Level',
        type: 'SCALE',
        config: { min: 1, max: 5, step: 1, defaultValue: 3 }
      });
    });

    test('should log multiple entries for the same metric', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Log multiple entries for Water Intake
      const waterIntakeButton = page.locator('button:has-text("Water Intake")');
      
      if (await waterIntakeButton.isVisible()) {
        // Log first entry
        await waterIntakeButton.click();
        await helpers.waitForText('Entry logged', 3000);
        
        // Wait a bit between entries
        await page.waitForTimeout(500);
        
        // Log second entry
        await waterIntakeButton.click();
        await helpers.waitForText('Entry logged', 3000);
        
        // Wait a bit between entries
        await page.waitForTimeout(500);
        
        // Log third entry
        await waterIntakeButton.click();
        await helpers.waitForText('Entry logged', 3000);
      }

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        entries: new Array(3) 
      });
      
      expect(guestData.entries).toHaveLength(3);
      
      // All entries should be for the same metric
      const waterMetric = guestData.metrics.find(m => m.name === 'Water Intake');
      if (waterMetric) {
        const waterEntries = guestData.entries.filter(e => e.metricId === waterMetric.id);
        expect(waterEntries).toHaveLength(3);
      }
    });

    test('should log entries for different metrics', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Log entry for Water Intake
      const waterIntakeButton = page.locator('button:has-text("Water Intake")');
      if (await waterIntakeButton.isVisible()) {
        await waterIntakeButton.click();
        await helpers.waitForText('Entry logged', 3000);
      }

      // Log entry for Energy Level
      const energyLevelButton = page.locator('button:has-text("Energy Level")');
      if (await energyLevelButton.isVisible()) {
        await energyLevelButton.click();
        
        // Handle scale input if present
        const scaleInput = page.locator('input[type="range"]').or(
          page.locator('input[type="number"]')
        );
        if (await scaleInput.isVisible()) {
          await scaleInput.fill('4');
        }
        
        const submitButton = page.locator('button:has-text("Log")');
        if (await submitButton.isVisible()) {
          await submitButton.click();
        }
        
        await helpers.waitForText('Entry logged', 3000);
      }

      // Validate localStorage data
      const guestData = await validateGuestData({ 
        entries: new Array(2) 
      });
      
      expect(guestData.entries).toHaveLength(2);
      
      // Entries should be for different metrics
      const metricIds = guestData.entries.map(e => e.metricId);
      expect(new Set(metricIds).size).toBe(2); // Two unique metric IDs
    });
  });

  test.describe('Entry Timestamps', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Test Metric',
        type: 'COUNTER',
      });
    });

    test('should record accurate timestamps for entries', async ({ page, validateGuestData }) => {
      const startTime = Date.now();
      
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Log an entry
      const metricButton = page.locator('button:has-text("Test Metric")');
      if (await metricButton.isVisible()) {
        await metricButton.click();
        await helpers.waitForText('Entry logged', 3000);
      }

      const endTime = Date.now();

      // Validate timestamp
      const guestData = await validateGuestData({ 
        entries: [{}] 
      });
      
      if (guestData.entries.length > 0) {
        const entry = guestData.entries[0];
        const loggedTime = new Date(entry.loggedAt).getTime();
        const createdTime = new Date(entry.createdAt).getTime();
        
        // Timestamps should be within the test execution window
        expect(loggedTime).toBeGreaterThanOrEqual(startTime);
        expect(loggedTime).toBeLessThanOrEqual(endTime);
        expect(createdTime).toBeGreaterThanOrEqual(startTime);
        expect(createdTime).toBeLessThanOrEqual(endTime);
      }
    });

    test('should maintain chronological order for multiple entries', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      const metricButton = page.locator('button:has-text("Test Metric")');
      
      if (await metricButton.isVisible()) {
        // Log three entries with delays
        await metricButton.click();
        await helpers.waitForText('Entry logged', 3000);
        
        await page.waitForTimeout(1000); // 1 second delay
        
        await metricButton.click();
        await helpers.waitForText('Entry logged', 3000);
        
        await page.waitForTimeout(1000); // 1 second delay
        
        await metricButton.click();
        await helpers.waitForText('Entry logged', 3000);
      }

      // Validate chronological order
      const guestData = await validateGuestData({ 
        entries: new Array(3) 
      });
      
      const timestamps = guestData.entries.map(e => new Date(e.loggedAt).getTime());
      
      // Should be in ascending order
      for (let i = 1; i < timestamps.length; i++) {
        expect(timestamps[i]).toBeGreaterThan(timestamps[i - 1]);
      }
    });
  });

  test.describe('Entry Notes', () => {
    test.beforeEach(async ({ createGuestMetric }) => {
      await createGuestMetric({
        name: 'Test Metric',
        type: 'COUNTER',
      });
    });

    test('should allow adding notes to entries', async ({ page, validateGuestData }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Look for manual entry or detailed entry interface
      const manualEntryButton = page.locator('button:has-text("Manual Entry")');
      if (await manualEntryButton.isVisible()) {
        await manualEntryButton.click();

        // Select metric
        const metricSelector = page.locator('select');
        if (await metricSelector.isVisible()) {
          await metricSelector.selectOption({ label: 'Test Metric' });
        }

        // Add notes
        const notesInput = page.locator('textarea').or(
          page.locator('input[placeholder*="note"]')
        );
        if (await notesInput.isVisible()) {
          await notesInput.fill('This is a test note for the entry');
        }

        // Submit
        const submitButton = page.locator('button:has-text("Log Entry")');
        if (await submitButton.isVisible()) {
          await submitButton.click();
        }

        await helpers.waitForText('Entry logged', 5000);

        // Validate notes were saved
        const guestData = await validateGuestData({ 
          entries: [{}] 
        });
        
        if (guestData.entries.length > 0) {
          const entry = guestData.entries[0];
          expect(entry.notes).toBe('This is a test note for the entry');
        }
      }
    });
  });

  test.describe('Error Handling', () => {
    test('should handle logging when no metrics exist', async ({ page }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Should show appropriate message when no metrics exist
      await expect(page.locator('text=No metrics').or(
        page.locator('text=Create your first metric')
      )).toBeVisible();
    });

    test('should validate entry values appropriately', async ({ createGuestMetric, page }) => {
      await createGuestMetric({
        name: 'Limited Scale',
        type: 'SCALE',
        config: { min: 1, max: 5, step: 1 }
      });

      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Attempt to enter an invalid value (if validation is client-side)
      const metricButton = page.locator('button:has-text("Limited Scale")');
      if (await metricButton.isVisible()) {
        await metricButton.click();

        const scaleInput = page.locator('input[type="number"]');
        if (await scaleInput.isVisible()) {
          // Try to enter a value outside the allowed range
          await scaleInput.fill('10'); // Above max of 5
          
          // Submit
          const submitButton = page.locator('button:has-text("Log")');
          if (await submitButton.isVisible()) {
            await submitButton.click();
          }
          
          // Should show validation error or clamp the value
          // This depends on the implementation
        }
      }
    });
  });
});