import { Page, expect } from '@playwright/test';
import type { GuestMetric, GuestEntry, QueuedMetricsData } from '../fixtures/base';

/**
 * Utility functions for E2E tests
 */
export class TestHelpers {
  constructor(private page: Page) {}

  /**
   * Wait for the PWA to be fully loaded
   */
  async waitForPWAReady(timeout = 10000) {
    // Wait for React to be loaded and hydrated
    await this.page.waitForFunction(
      () => window.React !== undefined || document.querySelector('[data-reactroot]') !== null,
      { timeout }
    );
    
    // Wait for any loading states to finish
    await this.page.waitForLoadState('networkidle');
    
    // Wait for potential lazy loading
    await this.page.waitForTimeout(500);
  }

  /**
   * Clear all browser storage
   */
  async clearAllStorage() {
    await this.page.evaluate(() => {
      localStorage.clear();
      sessionStorage.clear();
      // Clear IndexedDB if used
      if ('indexedDB' in window) {
        indexedDB.databases?.().then(databases => {
          databases.forEach(({ name }) => {
            if (name) {
              indexedDB.deleteDatabase(name);
            }
          });
        });
      }
    });
  }

  /**
   * Get localStorage data as JSON
   */
  async getLocalStorageItem<T = any>(key: string): Promise<T | null> {
    return await this.page.evaluate((key) => {
      const item = localStorage.getItem(key);
      return item ? JSON.parse(item) : null;
    }, key);
  }

  /**
   * Set localStorage data
   */
  async setLocalStorageItem(key: string, value: any) {
    await this.page.evaluate(
      ({ key, value }) => {
        localStorage.setItem(key, JSON.stringify(value));
      },
      { key, value }
    );
  }

  /**
   * Validate guest metrics data structure and content
   */
  async validateGuestMetricsData(expected?: {
    metricsCount?: number;
    entriesCount?: number;
    hasGuestId?: boolean;
    specificMetric?: Partial<GuestMetric>;
    specificEntry?: Partial<GuestEntry>;
  }): Promise<QueuedMetricsData> {
    const data = await this.getLocalStorageItem<QueuedMetricsData>('guest_metrics_queue');
    
    if (!data) {
      throw new Error('Guest metrics data not found in localStorage');
    }

    // Basic structure validation
    expect(data).toHaveProperty('guestId');
    expect(data).toHaveProperty('metrics');
    expect(data).toHaveProperty('entries');
    expect(data).toHaveProperty('createdAt');
    expect(Array.isArray(data.metrics)).toBe(true);
    expect(Array.isArray(data.entries)).toBe(true);

    if (expected) {
      if (expected.metricsCount !== undefined) {
        expect(data.metrics).toHaveLength(expected.metricsCount);
      }

      if (expected.entriesCount !== undefined) {
        expect(data.entries).toHaveLength(expected.entriesCount);
      }

      if (expected.hasGuestId) {
        expect(data.guestId).toBeTruthy();
        expect(typeof data.guestId).toBe('string');
      }

      if (expected.specificMetric) {
        const metric = data.metrics.find(m => 
          Object.entries(expected.specificMetric!).every(([key, value]) => 
            m[key as keyof GuestMetric] === value
          )
        );
        expect(metric).toBeTruthy();
      }

      if (expected.specificEntry) {
        const entry = data.entries.find(e => 
          Object.entries(expected.specificEntry!).every(([key, value]) => 
            e[key as keyof GuestEntry] === value
          )
        );
        expect(entry).toBeTruthy();
      }
    }

    return data;
  }

  /**
   * Create mock guest data for testing
   */
  async createMockGuestData(options: {
    metricsCount?: number;
    entriesCount?: number;
    customMetrics?: Partial<GuestMetric>[];
    customEntries?: Partial<GuestEntry>[];
  } = {}) {
    const guestId = `test_guest_${Date.now()}`;
    const baseTime = Date.now();

    // Create metrics
    const metrics: GuestMetric[] = [];
    
    // Add custom metrics first
    if (options.customMetrics) {
      for (const customMetric of options.customMetrics) {
        metrics.push({
          id: `metric_${metrics.length + 1}`,
          name: `Test Metric ${metrics.length + 1}`,
          type: 'COUNTER',
          category: 'Health',
          icon: '📊',
          color: '#3b82f6',
          config: { defaultValue: 0, min: 0 },
          createdAt: new Date(baseTime + metrics.length * 1000).toISOString(),
          updatedAt: new Date(baseTime + metrics.length * 1000).toISOString(),
          guestId,
          ...customMetric,
        });
      }
    }

    // Add default metrics to reach desired count
    const targetMetricsCount = options.metricsCount || 0;
    while (metrics.length < targetMetricsCount) {
      const types: GuestMetric['type'][] = ['COUNTER', 'SCALE', 'BOOLEAN', 'TEXT'];
      const type = types[metrics.length % types.length];
      
      metrics.push({
        id: `metric_${metrics.length + 1}`,
        name: `${type} Metric ${metrics.length + 1}`,
        type,
        category: 'Health',
        icon: this.getIconForType(type),
        color: '#3b82f6',
        config: this.getConfigForType(type),
        createdAt: new Date(baseTime + metrics.length * 1000).toISOString(),
        updatedAt: new Date(baseTime + metrics.length * 1000).toISOString(),
        guestId,
      });
    }

    // Create entries
    const entries: GuestEntry[] = [];
    
    // Add custom entries first
    if (options.customEntries) {
      for (const customEntry of options.customEntries) {
        entries.push({
          id: `entry_${entries.length + 1}`,
          metricId: metrics[0]?.id || 'metric_1',
          value: 1,
          loggedAt: new Date(baseTime + entries.length * 1000).toISOString(),
          createdAt: new Date(baseTime + entries.length * 1000).toISOString(),
          updatedAt: new Date(baseTime + entries.length * 1000).toISOString(),
          guestId,
          ...customEntry,
        });
      }
    }

    // Add default entries to reach desired count
    const targetEntriesCount = options.entriesCount || 0;
    while (entries.length < targetEntriesCount && metrics.length > 0) {
      const metric = metrics[entries.length % metrics.length];
      entries.push({
        id: `entry_${entries.length + 1}`,
        metricId: metric.id,
        value: this.getValueForType(metric.type, entries.length),
        loggedAt: new Date(baseTime + entries.length * 1000).toISOString(),
        createdAt: new Date(baseTime + entries.length * 1000).toISOString(),
        updatedAt: new Date(baseTime + entries.length * 1000).toISOString(),
        guestId,
      });
    }

    const queuedData: QueuedMetricsData = {
      guestId,
      metrics,
      entries,
      createdAt: new Date(baseTime).toISOString(),
    };

    // Store in localStorage
    await this.setLocalStorageItem('guest_id', guestId);
    await this.setLocalStorageItem('guest_metrics_queue', queuedData);

    return queuedData;
  }

  /**
   * Wait for a specific element to be visible with custom timeout
   */
  async waitForElementVisible(selector: string, timeout = 10000) {
    await this.page.waitForSelector(selector, { state: 'visible', timeout });
  }

  /**
   * Wait for text to appear on page
   */
  async waitForText(text: string, timeout = 10000) {
    await this.page.waitForFunction(
      (text) => document.body.innerText.includes(text),
      text,
      { timeout }
    );
  }

  /**
   * Take a screenshot for debugging
   */
  async takeDebugScreenshot(name: string) {
    await this.page.screenshot({ 
      path: `test-results/debug-${name}-${Date.now()}.png`,
      fullPage: true 
    });
  }

  /**
   * Simulate page refresh and verify data persistence
   */
  async refreshAndVerifyPersistence() {
    // Store current URL
    const currentUrl = this.page.url();
    
    // Refresh the page
    await this.page.reload({ waitUntil: 'networkidle' });
    
    // Wait for PWA to be ready again
    await this.waitForPWAReady();
    
    // Verify we're on the same page
    expect(this.page.url()).toBe(currentUrl);
  }

  /**
   * Get appropriate icon for metric type
   */
  private getIconForType(type: GuestMetric['type']): string {
    const icons = {
      COUNTER: '🔢',
      SCALE: '📊',
      TIME: '⏱️',
      BOOLEAN: '✅',
      TEXT: '📝',
      CHECKLIST: '☑️'
    };
    return icons[type] || '📊';
  }

  /**
   * Get appropriate config for metric type
   */
  private getConfigForType(type: GuestMetric['type']): GuestMetric['config'] {
    const configs = {
      COUNTER: { defaultValue: 0, min: 0 },
      SCALE: { min: 1, max: 10, step: 1, defaultValue: 5 },
      TIME: { format: 'duration' as const, defaultValue: 0 },
      BOOLEAN: { defaultValue: false },
      TEXT: { defaultValue: '' },
      CHECKLIST: { options: [], defaultValue: [] }
    };
    return configs[type] || { defaultValue: 0 };
  }

  /**
   * Get appropriate test value for metric type
   */
  private getValueForType(type: GuestMetric['type'], index: number): any {
    const values = {
      COUNTER: index + 1,
      SCALE: (index % 10) + 1,
      TIME: (index + 1) * 3600000, // hours in milliseconds
      BOOLEAN: index % 2 === 0,
      TEXT: `Test entry ${index + 1}`,
      CHECKLIST: [`Option ${index + 1}`]
    };
    return values[type] || 0;
  }

  /**
   * Assert element has specific text content
   */
  async assertElementText(selector: string, expectedText: string) {
    const element = this.page.locator(selector);
    await expect(element).toHaveText(expectedText);
  }

  /**
   * Assert element is visible
   */
  async assertElementVisible(selector: string) {
    const element = this.page.locator(selector);
    await expect(element).toBeVisible();
  }

  /**
   * Assert element is hidden
   */
  async assertElementHidden(selector: string) {
    const element = this.page.locator(selector);
    await expect(element).toBeHidden();
  }

  /**
   * Click element and wait for navigation
   */
  async clickAndWaitForNavigation(selector: string) {
    await Promise.all([
      this.page.waitForLoadState('networkidle'),
      this.page.locator(selector).click(),
    ]);
  }
}