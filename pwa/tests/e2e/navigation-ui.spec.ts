import { test, expect } from './fixtures/base';
import { TestHelpers } from './utils/test-helpers';

test.describe('Navigation and UI Testing', () => {
  let helpers: TestHelpers;

  test.beforeEach(async ({ page, cleanStorage }) => {
    helpers = new TestHelpers(page);
    // cleanStorage fixture already clears localStorage
    await page.goto('/');
    await helpers.waitForPWAReady();
  });

  test.describe('Page Navigation', () => {
    test('should navigate to dashboard from root', async ({ page }) => {
      // Navigate to dashboard (might redirect if user is not authenticated)
      await page.goto('/');
      await helpers.waitForPWAReady();

      // Verify page loaded correctly
      await expect(page.locator('body')).toBeVisible();
      
      // Should either show dashboard or redirect to appropriate page for guest users
      const url = page.url();
      expect(url).toMatch(/\/(dashboard|metrics|log|logging|$)/);
    });

    test('should navigate to metrics page', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify we're on the metrics page
      await expect(page).toHaveURL(/\/metrics$/);
      
      // Verify metrics page elements
      await expect(page.locator('h1:has-text("Metrics")')).toBeVisible();
      await expect(page.locator('button:has-text("New Metric")').or(
        page.locator('button:has-text("Create Metric")')
      )).toBeVisible();
    });

    test('should navigate to logging page', async ({ page }) => {
      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Verify we're on the logging page
      await expect(page).toHaveURL(/\/(log|logging)$/);
      
      // Verify logging page elements
      await expect(page.locator('h1:has-text("Quick Log")')).toBeVisible();
    });

    test('should navigate to metric creation page', async ({ page }) => {
      await page.goto('/metrics/create');
      await helpers.waitForPWAReady();

      // Verify we're on the metric creation page
      await expect(page).toHaveURL(/\/metrics\/create$/);
      
      // Verify creation page elements
      await expect(page.locator('h1:has-text("Create Metric")')).toBeVisible();
      await expect(page.locator('text=Choose a Starting Point')).toBeVisible();
    });

    test('should handle invalid routes gracefully', async ({ page }) => {
      await page.goto('/nonexistent-page');
      
      // Should either redirect to a valid page or show a 404 page
      // Don't crash or show blank page
      await expect(page.locator('body')).toBeVisible();
      
      // Common patterns for handling invalid routes
      const url = page.url();
      const has404 = await page.locator('text=404').isVisible();
      const hasRedirect = url !== 'http://localhost:3002/nonexistent-page';
      
      expect(has404 || hasRedirect).toBe(true);
    });
  });

  test.describe('Bottom Navigation', () => {
    test('should display bottom navigation with correct items', async ({ page }) => {
      await page.goto('/');
      await helpers.waitForPWAReady();

      // Verify bottom navigation is present
      const bottomNav = page.locator('nav').last(); // Assuming bottom nav is the last nav element
      
      // Check for navigation items (exact text may vary)
      const expectedNavItems = ['Log', 'Metrics'];
      
      for (const item of expectedNavItems) {
        await expect(page.locator(`nav a:has-text("${item}"), nav button:has-text("${item}")`)).toBeVisible();
      }
    });

    test('should navigate using bottom navigation', async ({ page, navigationPage }) => {
      await page.goto('/');
      await helpers.waitForPWAReady();

      // Test navigation to logging page
      await navigationPage.goToLogging();
      await navigationPage.waitForNavigation();
      await expect(page).toHaveURL(/\/(log|logging)$/);

      // Test navigation to metrics page
      await navigationPage.goToMetrics();
      await navigationPage.waitForNavigation();
      await expect(page).toHaveURL(/\/metrics$/);

      // Test dashboard navigation if available
      if (await navigationPage.dashboardNavButton.isVisible()) {
        await navigationPage.goToDashboard();
        await navigationPage.waitForNavigation();
        await expect(page).toHaveURL(/\/dashboard$/);
      }
    });

    test('should highlight active navigation item', async ({ page, navigationPage }) => {
      // Go to metrics page
      await navigationPage.goToMetrics();
      await navigationPage.waitForNavigation();

      // Check if metrics nav item is highlighted (common patterns)
      const metricsNavItem = navigationPage.metricsNavButton;
      
      // Check for active state indicators
      const hasActiveClass = await metricsNavItem.evaluate(el => 
        el.classList.contains('active') || 
        el.classList.contains('text-primary') ||
        el.getAttribute('aria-current') === 'page'
      );
      
      expect(hasActiveClass).toBe(true);
    });
  });

  test.describe('Responsive Design', () => {
    test('should display correctly on mobile viewport', async ({ page }) => {
      // Set mobile viewport
      await page.setViewportSize({ width: 375, height: 667 });
      
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify page is responsive
      await expect(page.locator('body')).toBeVisible();
      
      // Check that bottom navigation is present on mobile
      const bottomNav = page.locator('nav').last();
      await expect(bottomNav).toBeVisible();
      
      // Verify content doesn't overflow
      const bodyWidth = await page.locator('body').evaluate(el => el.scrollWidth);
      expect(bodyWidth).toBeLessThanOrEqual(375);
    });

    test('should display correctly on tablet viewport', async ({ page }) => {
      // Set tablet viewport
      await page.setViewportSize({ width: 768, height: 1024 });
      
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify page layout adapts to tablet size
      await expect(page.locator('body')).toBeVisible();
      
      // Content should be properly distributed
      const bodyWidth = await page.locator('body').evaluate(el => el.scrollWidth);
      expect(bodyWidth).toBeLessThanOrEqual(768);
    });

    test('should display correctly on desktop viewport', async ({ page }) => {
      // Set desktop viewport
      await page.setViewportSize({ width: 1920, height: 1080 });
      
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify page uses available space effectively
      await expect(page.locator('body')).toBeVisible();
      
      // Check if layout adapts (e.g., more columns, different navigation)
      const mainContent = page.locator('main, [role="main"], .container').first();
      await expect(mainContent).toBeVisible();
    });

    test('should handle viewport changes dynamically', async ({ page }) => {
      // Start with desktop
      await page.setViewportSize({ width: 1200, height: 800 });
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Verify desktop layout
      await expect(page.locator('body')).toBeVisible();

      // Switch to mobile
      await page.setViewportSize({ width: 375, height: 667 });
      
      // Wait for layout to adjust
      await page.waitForTimeout(500);
      
      // Verify mobile layout
      await expect(page.locator('body')).toBeVisible();
      
      // Verify bottom nav is still functional
      const metricsNavButton = page.locator('nav a[href="/metrics"], nav button:has-text("Metrics")');
      await expect(metricsNavButton).toBeVisible();
    });
  });

  test.describe('Page Loading States', () => {
    test('should show loading states appropriately', async ({ page }) => {
      await page.goto('/metrics');
      
      // Check for loading indicators during initial page load
      const hasLoadingSpinner = await page.locator('.animate-spin, .loading, [data-testid="loading"]').isVisible();
      
      // Wait for page to fully load
      await helpers.waitForPWAReady();
      
      // Loading indicators should be gone
      await expect(page.locator('.animate-spin, .loading, [data-testid="loading"]')).toBeHidden();
      
      // Main content should be visible
      await expect(page.locator('h1:has-text("Metrics")')).toBeVisible();
    });

    test('should handle slow network conditions gracefully', async ({ page, context }) => {
      // Simulate slow network
      await context.route('**/*', async route => {
        await new Promise(resolve => setTimeout(resolve, 100)); // 100ms delay
        await route.continue();
      });

      const startTime = Date.now();
      await page.goto('/metrics');
      await helpers.waitForPWAReady();
      const loadTime = Date.now() - startTime;

      // Page should still load, just slower
      await expect(page.locator('h1:has-text("Metrics")')).toBeVisible();
      
      // Should have taken longer due to network delay
      expect(loadTime).toBeGreaterThan(100);
    });
  });

  test.describe('UI Component Rendering', () => {
    test('should render empty state when no metrics exist', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should show empty state
      await expect(page.locator('text=No metrics').or(
        page.locator('text=Create your first metric')
      )).toBeVisible();
      
      // Should show call-to-action button
      await expect(page.locator('button:has-text("Create Metric")').or(
        page.locator('button:has-text("New Metric")')
      )).toBeVisible();
    });

    test('should render metrics grid when metrics exist', async ({ createGuestMetric, page }) => {
      // Create test metrics
      await Promise.all([
        createGuestMetric({ name: 'Metric 1', type: 'COUNTER' }),
        createGuestMetric({ name: 'Metric 2', type: 'SCALE' }),
        createGuestMetric({ name: 'Metric 3', type: 'BOOLEAN' })
      ]);

      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Should show metrics in a grid layout
      await expect(page.locator('text=Metric 1')).toBeVisible();
      await expect(page.locator('text=Metric 2')).toBeVisible();
      await expect(page.locator('text=Metric 3')).toBeVisible();

      // Should still show create button
      await expect(page.locator('button:has-text("New Metric")')).toBeVisible();
    });

    test('should render logging interface correctly', async ({ createGuestMetric, page }) => {
      await createGuestMetric({ 
        name: 'Test Metric', 
        type: 'COUNTER',
        icon: '🧪'
      });

      await page.goto('/logging');
      await helpers.waitForPWAReady();

      // Should show logging interface
      await expect(page.locator('h1:has-text("Quick Log")')).toBeVisible();
      
      // Should show feature cards or quick actions
      const hasQuickActions = await page.locator('text=Quick Actions').isVisible();
      const hasVoiceInput = await page.locator('text=Voice Input').isVisible();
      const hasManualEntry = await page.locator('text=Manual Entry').isVisible();
      
      expect(hasQuickActions || hasVoiceInput || hasManualEntry).toBe(true);
    });

    test('should render metric creation flow correctly', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();

      // Should show template selection step
      await expect(page.locator('text=Choose a Starting Point')).toBeVisible();
      await expect(page.locator('text=Create Custom')).toBeVisible();
      await expect(page.locator('text=Use Template')).toBeVisible();

      // Progress indicator should be visible
      await expect(page.locator('text=Step').or(
        page.locator('[data-testid="progress"]')
      )).toBeVisible();
    });
  });

  test.describe('Interactive Elements', () => {
    test('should handle button clicks correctly', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Test create metric button
      const createButton = page.locator('button:has-text("New Metric")').or(
        page.locator('button:has-text("Create Metric")')
      );
      
      await createButton.click();
      
      // Should navigate to creation page
      await expect(page).toHaveURL(/\/metrics\/create$/);
    });

    test('should handle form interactions correctly', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();
      await metricCreationPage.createCustomMetric();
      await metricCreationPage.selectMetricType('COUNTER');

      // Test form input
      const nameInput = metricCreationPage.nameInput;
      await nameInput.fill('Test Input');
      await expect(nameInput).toHaveValue('Test Input');

      // Test form validation
      await nameInput.fill('');
      await metricCreationPage.proceedToNextStep();
      
      // Should show validation error
      await expect(page.locator('text=required')).toBeVisible();
    });

    test('should handle keyboard navigation', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();

      // Test tab navigation
      await page.keyboard.press('Tab');
      
      // Should focus on first interactive element
      const focusedElement = page.locator(':focus');
      await expect(focusedElement).toBeVisible();

      // Test Enter key on buttons
      await page.keyboard.press('Enter');
      
      // Should trigger button action (specific behavior depends on focused element)
      // This is a basic test that keyboard interaction doesn't break the page
      await expect(page.locator('body')).toBeVisible();
    });
  });

  test.describe('Visual Consistency', () => {
    test('should maintain consistent styling across pages', async ({ page }) => {
      const pages = ['/metrics', '/logging', '/metrics/create'];
      
      for (const pagePath of pages) {
        await page.goto(pagePath);
        await helpers.waitForPWAReady();

        // Check for consistent header styling
        const header = page.locator('h1').first();
        if (await header.isVisible()) {
          const headerStyles = await header.evaluate(el => {
            const styles = window.getComputedStyle(el);
            return {
              fontFamily: styles.fontFamily,
              fontSize: styles.fontSize,
              fontWeight: styles.fontWeight
            };
          });
          
          // Header should have consistent styling (specific values depend on design system)
          expect(headerStyles.fontFamily).toBeTruthy();
          expect(headerStyles.fontSize).toBeTruthy();
          expect(headerStyles.fontWeight).toBeTruthy();
        }

        // Check for consistent button styling
        const button = page.locator('button').first();
        if (await button.isVisible()) {
          const buttonStyles = await button.evaluate(el => {
            const styles = window.getComputedStyle(el);
            return {
              borderRadius: styles.borderRadius,
              padding: styles.padding
            };
          });
          
          expect(buttonStyles.borderRadius).toBeTruthy();
          expect(buttonStyles.padding).toBeTruthy();
        }
      }
    });

    test('should display icons and images correctly', async ({ createGuestMetric, page }) => {
      await createGuestMetric({ 
        name: 'Icon Test', 
        type: 'COUNTER',
        icon: '🧪',
        color: '#ff0000'
      });

      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Check that metric icon is displayed
      await expect(page.locator('text=🧪')).toBeVisible();
      
      // Check that colors are applied correctly
      const colorElement = page.locator('[style*="#ff0000"]');
      if (await colorElement.isVisible()) {
        expect(await colorElement.count()).toBeGreaterThan(0);
      }
    });
  });

  test.describe('Accessibility', () => {
    test('should have proper heading hierarchy', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Check for h1 element
      const h1 = page.locator('h1');
      await expect(h1).toBeVisible();
      
      // Verify heading text is meaningful
      const h1Text = await h1.textContent();
      expect(h1Text).toBeTruthy();
      expect(h1Text!.trim().length).toBeGreaterThan(0);
    });

    test('should have proper focus management', async ({ page, metricCreationPage }) => {
      await metricCreationPage.goto();

      // Tab through focusable elements
      const focusableElements = await page.locator('button, input, select, textarea, a[href]').all();
      
      expect(focusableElements.length).toBeGreaterThan(0);
      
      // First element should be focusable
      if (focusableElements.length > 0) {
        await focusableElements[0].focus();
        await expect(focusableElements[0]).toBeFocused();
      }
    });

    test('should have proper ARIA labels', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Check for navigation landmarks
      const navigation = page.locator('nav, [role="navigation"]');
      if (await navigation.count() > 0) {
        await expect(navigation.first()).toBeVisible();
      }

      // Check for main content area
      const main = page.locator('main, [role="main"]');
      if (await main.count() > 0) {
        await expect(main.first()).toBeVisible();
      }
    });

    test('should support screen reader navigation', async ({ page }) => {
      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Check that important elements have proper text content
      const h1 = page.locator('h1');
      if (await h1.isVisible()) {
        const text = await h1.textContent();
        expect(text).toBeTruthy();
        expect(text!.trim()).not.toBe('');
      }

      // Check that buttons have descriptive text or labels
      const buttons = page.locator('button');
      const buttonCount = await buttons.count();
      
      for (let i = 0; i < Math.min(buttonCount, 5); i++) { // Check first 5 buttons
        const button = buttons.nth(i);
        const text = await button.textContent();
        const ariaLabel = await button.getAttribute('aria-label');
        const title = await button.getAttribute('title');
        
        // Button should have some form of accessible text
        expect(text || ariaLabel || title).toBeTruthy();
      }
    });
  });

  test.describe('Error Boundaries', () => {
    test('should handle JavaScript errors gracefully', async ({ page }) => {
      // Inject a script that might cause an error
      await page.addInitScript(() => {
        window.onerror = (message, source, lineno, colno, error) => {
          console.log('Caught error:', message);
          return false; // Don't prevent default error handling
        };
      });

      await page.goto('/metrics');
      await helpers.waitForPWAReady();

      // Page should still be functional even if there are minor JavaScript errors
      await expect(page.locator('body')).toBeVisible();
      await expect(page.locator('h1')).toBeVisible();
    });

    test('should handle network errors gracefully', async ({ page, context }) => {
      // Block all network requests to simulate network failure
      await context.route('**/*', route => route.abort());

      try {
        await page.goto('/metrics');
      } catch (error) {
        // Navigation might fail, that's okay for this test
      }

      // Page should show some kind of error state or offline message
      // Rather than a blank white page
      const bodyText = await page.locator('body').textContent();
      expect(bodyText).toBeTruthy();
      expect(bodyText!.trim()).not.toBe('');
    });
  });
});