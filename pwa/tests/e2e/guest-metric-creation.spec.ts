import { test, expect } from './fixtures/base';
import { TestHelpers } from './utils/test-helpers';

test.describe('Guest Metric Creation Flow', () => {
  let helpers: TestHelpers;

  test.beforeEach(async ({ page, cleanStorage }) => {
    helpers = new TestHelpers(page);
    // cleanStorage fixture already clears localStorage
    await page.goto('/');
    await helpers.waitForPWAReady();
  });

  test.describe('Navigation to Metric Creation', () => {
    test('should navigate to metric creation from metrics page', async ({ page, navigationPage }) => {
      // Go to metrics page
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Click on "New Metric" or "Create Metric" button
      const createMetricButton = page.locator('button:has-text("New Metric")').or(
        page.locator('button:has-text("Create Metric")')
      );
      
      await expect(createMetricButton).toBeVisible();
      await createMetricButton.click();

      // Verify navigation to create page
      await expect(page).toHaveURL(/\/metrics\/create/);
      
      // Verify the creation page is loaded
      await expect(page.locator('h1:has-text("Create Metric")')).toBeVisible();
    });

    test('should navigate to metric creation via direct URL', async ({ page }) => {
      await page.goto('/metrics/create');
      await helpers.waitForPWAReady();

      // Verify the page loaded correctly
      await expect(page.locator('h1:has-text("Create Metric")')).toBeVisible();
      await expect(page.locator('text=Choose a Starting Point')).toBeVisible();
    });
  });

  test.describe('Template vs Custom Selection', () => {
    test('should show template selection step initially', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      await helpers.waitForPWAReady();

      // Verify template selection step is shown
      await expect(page.locator('text=Choose a Starting Point')).toBeVisible();
      await expect(page.locator('text=Create Custom')).toBeVisible();
      await expect(page.locator('text=Use Template')).toBeVisible();
    });

    test('should proceed to type selection when Create Custom is clicked', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      await helpers.waitForPWAReady();

      // Click Create Custom
      await metricCreationPage.createCustomButton.click();

      // Verify we're now on type selection step
      await expect(page.locator('text=Choose Metric Type')).toBeVisible();
      await expect(page.locator('text=Counter')).toBeVisible();
      await expect(page.locator('text=Scale')).toBeVisible();
    });
  });

  test.describe('Metric Type Selection', () => {
    test.beforeEach(async ({ metricCreationPage }) => {
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
    });

    test('should display all metric types', async ({ page }) => {
      const expectedTypes = ['Counter', 'Scale', 'Time', 'Yes/No', 'Text', 'Checklist'];
      
      for (const type of expectedTypes) {
        await expect(page.locator(`text=${type}`).first()).toBeVisible();
      }
    });

    test('should proceed to details step when Counter type is selected', async ({ page, metricCreationPage }) => {
      await metricCreationPage.selectMetricType('COUNTER');

      // Verify we're on details step
      await expect(page.locator('text=Metric Details')).toBeVisible();
      await expect(page.locator('label:has-text("Name")')).toBeVisible();
    });

    test('should proceed to details step when Scale type is selected', async ({ page, metricCreationPage }) => {
      await metricCreationPage.selectMetricType('SCALE');

      // Verify we're on details step
      await expect(page.locator('text=Metric Details')).toBeVisible();
      await expect(page.locator('label:has-text("Name")')).toBeVisible();
    });

    test('should proceed to details step when Boolean type is selected', async ({ page, metricCreationPage }) => {
      await metricCreationPage.selectMetricType('BOOLEAN');

      // Verify we're on details step
      await expect(page.locator('text=Metric Details')).toBeVisible();
      await expect(page.locator('label:has-text("Name")')).toBeVisible();
    });

    test('should proceed to details step when Text type is selected', async ({ page, metricCreationPage }) => {
      await metricCreationPage.selectMetricType('TEXT');

      // Verify we're on details step
      await expect(page.locator('text=Metric Details')).toBeVisible();
      await expect(page.locator('label:has-text("Name")')).toBeVisible();
    });
  });

  test.describe('Metric Details Form', () => {
    test.beforeEach(async ({ metricCreationPage }) => {
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('COUNTER');
    });

    test('should validate required name field', async ({ page, metricCreationPage }) => {
      // Try to proceed without filling name
      await metricCreationPage.proceedToNextStep();

      // Should show validation error
      await expect(page.locator('text=Metric name is required')).toBeVisible();
    });

    test('should validate name minimum length', async ({ page, metricCreationPage }) => {
      await metricCreationPage.nameInput.fill('A');
      await metricCreationPage.proceedToNextStep();

      // Should show validation error
      await expect(page.locator('text=Metric name must be at least 2 characters')).toBeVisible();
    });

    test('should allow filling all form fields', async ({ page, metricCreationPage }) => {
      const testDetails = {
        name: 'Test Counter Metric',
        description: 'A test metric for counting things',
        category: 'Health',
        icon: '💪',
        color: '#ef4444'
      };

      await metricCreationPage.fillMetricDetails(testDetails);

      // Verify fields are filled
      await expect(metricCreationPage.nameInput).toHaveValue(testDetails.name);
      await expect(metricCreationPage.descriptionTextarea).toHaveValue(testDetails.description);
    });

    test('should show icon selection options', async ({ page }) => {
      const expectedIcons = ['📊', '💪', '🏃', '💧', '😴', '🍎', '💰', '📚', '🎯', '⭐'];
      
      for (const icon of expectedIcons) {
        await expect(page.locator(`button:has-text("${icon}")`)).toBeVisible();
      }
    });

    test('should show color selection options', async ({ page }) => {
      // Check that color buttons are present
      const colorButtons = page.locator('button[style*="background-color"]');
      await expect(colorButtons).toHaveCount(10); // Expecting 10 color options
    });

    test('should proceed to config step with valid data', async ({ page, metricCreationPage }) => {
      await metricCreationPage.fillMetricDetails({
        name: 'Test Metric',
        description: 'Test description',
        category: 'Health'
      });

      await metricCreationPage.proceedToNextStep();

      // Should be on config step
      await expect(page.locator('text=Configure COUNTER')).toBeVisible();
    });
  });

  test.describe('Scale Metric Configuration', () => {
    test.beforeEach(async ({ metricCreationPage }) => {
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('SCALE');
      await metricCreationPage.fillMetricDetails({
        name: 'Test Scale Metric',
        category: 'Health'
      });
      await metricCreationPage.proceedToNextStep();
    });

    test('should show scale configuration options', async ({ page }) => {
      await expect(page.locator('text=Configure SCALE')).toBeVisible();
      await expect(page.locator('label:has-text("Minimum")')).toBeVisible();
      await expect(page.locator('label:has-text("Maximum")')).toBeVisible();
      await expect(page.locator('label:has-text("Step")')).toBeVisible();
      await expect(page.locator('label:has-text("Unit")')).toBeVisible();
    });

    test('should allow configuring scale parameters', async ({ metricCreationPage }) => {
      const config = {
        min: 1,
        max: 10,
        step: 0.5,
        unit: 'points'
      };

      await metricCreationPage.fillScaleConfig(config);

      // Verify values are set
      await expect(metricCreationPage.minInput).toHaveValue('1');
      await expect(metricCreationPage.maxInput).toHaveValue('10');
      await expect(metricCreationPage.stepInput).toHaveValue('0.5');
      await expect(metricCreationPage.unitInput).toHaveValue('points');
    });
  });

  test.describe('Complete Metric Creation Flow', () => {
    test('should create a Counter metric successfully', async ({ 
      page, 
      metricCreationPage, 
      validateGuestData 
    }) => {
      const metricDetails = {
        type: 'COUNTER',
        name: 'Daily Steps',
        description: 'Track daily step count',
        category: 'Fitness',
        icon: '🏃',
        color: '#10b981'
      };

      await metricCreationPage.createCompleteMetric(metricDetails);

      // Wait for success message or navigation
      await expect(page.locator('text=created successfully')).toBeVisible({ timeout: 10000 });

      // Verify navigation to metrics list
      await expect(page).toHaveURL(/\/metrics$/);

      // Validate localStorage data
      const guestData = await validateGuestData({ metrics: [{}] });
      expect(guestData.metrics).toHaveLength(1);
      
      const createdMetric = guestData.metrics[0];
      expect(createdMetric.name).toBe(metricDetails.name);
      expect(createdMetric.type).toBe(metricDetails.type);
      expect(createdMetric.description).toBe(metricDetails.description);
      expect(createdMetric.category).toBe(metricDetails.category);
      expect(createdMetric.icon).toBe(metricDetails.icon);
      expect(createdMetric.color).toBe(metricDetails.color);
    });

    test('should create a Scale metric with configuration', async ({ 
      page, 
      metricCreationPage, 
      validateGuestData 
    }) => {
      const metricDetails = {
        type: 'SCALE',
        name: 'Mood Rating',
        description: 'Rate your daily mood',
        category: 'Health',
        icon: '😊',
        color: '#f59e0b',
        config: {
          min: 1,
          max: 10,
          step: 1,
          unit: 'points'
        }
      };

      await metricCreationPage.createCompleteMetric(metricDetails);

      // Wait for success message
      await expect(page.locator('text=created successfully')).toBeVisible({ timeout: 10000 });

      // Validate localStorage data
      const guestData = await validateGuestData({ metrics: [{}] });
      const createdMetric = guestData.metrics[0];
      expect(createdMetric.config.min).toBe(1);
      expect(createdMetric.config.max).toBe(10);
      expect(createdMetric.config.step).toBe(1);
      expect(createdMetric.config.unit).toBe('points');
    });

    test('should create a Boolean metric successfully', async ({ 
      page, 
      metricCreationPage, 
      validateGuestData 
    }) => {
      const metricDetails = {
        type: 'BOOLEAN',
        name: 'Workout Completed',
        description: 'Did you complete your workout today?',
        category: 'Fitness'
      };

      await metricCreationPage.createCompleteMetric(metricDetails);

      // Wait for success message
      await expect(page.locator('text=created successfully')).toBeVisible({ timeout: 10000 });

      // Validate localStorage data
      const guestData = await validateGuestData({ metrics: [{}] });
      const createdMetric = guestData.metrics[0];
      expect(createdMetric.type).toBe('BOOLEAN');
      expect(createdMetric.config.defaultValue).toBe(false);
    });

    test('should create a Text metric successfully', async ({ 
      page, 
      metricCreationPage, 
      validateGuestData 
    }) => {
      const metricDetails = {
        type: 'TEXT',
        name: 'Daily Journal',
        description: 'Write about your day',
        category: 'Lifestyle'
      };

      await metricCreationPage.createCompleteMetric(metricDetails);

      // Wait for success message
      await expect(page.locator('text=created successfully')).toBeVisible({ timeout: 10000 });

      // Validate localStorage data
      const guestData = await validateGuestData({ metrics: [{}] });
      const createdMetric = guestData.metrics[0];
      expect(createdMetric.type).toBe('TEXT');
      expect(createdMetric.config.defaultValue).toBe('');
    });
  });

  test.describe('Multiple Metric Creation', () => {
    test('should create multiple different metrics', async ({ 
      page, 
      metricCreationPage, 
      validateGuestData 
    }) => {
      const metrics = [
        {
          type: 'COUNTER',
          name: 'Water Intake',
          category: 'Health'
        },
        {
          type: 'BOOLEAN',
          name: 'Morning Exercise',
          category: 'Fitness'
        },
        {
          type: 'SCALE',
          name: 'Energy Level',
          category: 'Health',
          config: { min: 1, max: 5, step: 1 }
        }
      ];

      // Create each metric
      for (let i = 0; i < metrics.length; i++) {
        await metricCreationPage.createCompleteMetric(metrics[i]);
        
        // Wait for success message and navigation
        await expect(page.locator('text=created successfully')).toBeVisible({ timeout: 10000 });
        await expect(page).toHaveURL(/\/metrics$/);

        // Validate current count
        const guestData = await validateGuestData({ metrics: new Array(i + 1) });
        expect(guestData.metrics).toHaveLength(i + 1);

        // If not the last metric, go to create next one
        if (i < metrics.length - 1) {
          const newMetricButton = page.locator('button:has-text("New Metric")');
          await newMetricButton.click();
        }
      }

      // Final validation
      const finalData = await validateGuestData({ metrics: new Array(3) });
      expect(finalData.metrics).toHaveLength(3);
      
      // Verify each metric was created correctly
      const metricNames = finalData.metrics.map(m => m.name);
      expect(metricNames).toContain('Water Intake');
      expect(metricNames).toContain('Morning Exercise');
      expect(metricNames).toContain('Energy Level');
    });
  });

  test.describe('Back Navigation', () => {
    test('should allow navigating back through creation steps', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      
      // Go to type selection
      await metricCreationPage.createCustomButton.click();
      await expect(page.locator('text=Choose Metric Type')).toBeVisible();
      
      // Go to details
      await metricCreationPage.selectMetricType('COUNTER');
      await expect(page.locator('text=Metric Details')).toBeVisible();
      
      // Go back to type selection
      await metricCreationPage.backButton.click();
      await expect(page.locator('text=Choose Metric Type')).toBeVisible();
      
      // Go back to template selection
      await metricCreationPage.backButton.click();
      await expect(page.locator('text=Choose a Starting Point')).toBeVisible();
    });

    test('should navigate back to metrics list from template step', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      
      // Click back from initial step
      await metricCreationPage.backButton.click();
      
      // Should navigate to metrics list
      await expect(page).toHaveURL(/\/metrics$/);
    });
  });

  test.describe('Error Handling', () => {
    test('should handle metric creation errors gracefully', async ({ page, metricCreationPage }) => {
      // This test would require mocking the creation service to return an error
      // For now, we'll test that validation errors are handled properly
      
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('COUNTER');
      
      // Try to create without required fields
      await metricCreationPage.proceedToNextStep();
      
      // Should show validation errors
      await expect(page.locator('text=Metric name is required')).toBeVisible();
    });
  });
});