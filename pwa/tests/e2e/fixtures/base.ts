import { test as base, expect, Page, Locator } from '@playwright/test';

export interface GuestMetric {
  id: string;
  name: string;
  type: 'COUNTER' | 'SCALE' | 'TIME' | 'BOOLEAN' | 'TEXT' | 'CHECKLIST';
  category: string;
  icon: string;
  color: string;
  description?: string;
  config: {
    min?: number;
    max?: number;
    step?: number;
    unit?: string;
    format?: 'duration' | 'timestamp';
    options?: Array<{ id: string; label: string; value: any; order: number }>;
    defaultValue?: any;
    required?: boolean;
  };
  createdAt: string;
  updatedAt: string;
  guestId: string;
}

export interface GuestEntry {
  id: string;
  metricId: string;
  value: any;
  notes?: string;
  loggedAt: string;
  createdAt: string;
  updatedAt: string;
  guestId: string;
}

export interface QueuedMetricsData {
  guestId: string;
  metrics: GuestMetric[];
  entries: GuestEntry[];
  createdAt: string;
}

/**
 * Extended test fixture with PWA-specific utilities
 */
export const test = base.extend<{
  /**
   * Clears all localStorage data before test
   */
  cleanStorage: Page;
  
  /**
   * Validates localStorage guest data structure
   */
  validateGuestData: (expected?: Partial<QueuedMetricsData>) => Promise<QueuedMetricsData>;
  
  /**
   * Creates a guest metric via localStorage (for test setup)
   */
  createGuestMetric: (metric: Partial<GuestMetric>) => Promise<GuestMetric>;
  
  /**
   * Creates a guest entry via localStorage (for test setup)
   */
  createGuestEntry: (entry: Partial<GuestEntry>) => Promise<GuestEntry>;
  
  /**
   * Gets the current localStorage guest data
   */
  getGuestData: () => Promise<QueuedMetricsData>;
  
  /**
   * Page object for metric creation flow
   */
  metricCreationPage: MetricCreationPage;
  
  /**
   * Page object for navigation
   */
  navigationPage: NavigationPage;
}>({
  cleanStorage: async ({ page }, use) => {
    // Clear all localStorage before the test
    await page.goto('/');
    await page.evaluate(() => {
      localStorage.clear();
      sessionStorage.clear();
    });
    await use(page);
  },

  validateGuestData: async ({ page }, use) => {
    const validator = async (expected?: Partial<QueuedMetricsData>) => {
      const data = await page.evaluate(() => {
        const stored = localStorage.getItem('guest_metrics_queue');
        return stored ? JSON.parse(stored) : null;
      });

      if (!data) {
        throw new Error('No guest metrics data found in localStorage');
      }

      // Validate structure
      expect(data).toHaveProperty('guestId');
      expect(data).toHaveProperty('metrics');
      expect(data).toHaveProperty('entries');
      expect(data).toHaveProperty('createdAt');
      expect(Array.isArray(data.metrics)).toBe(true);
      expect(Array.isArray(data.entries)).toBe(true);

      // Validate against expected data if provided
      if (expected) {
        if (expected.metrics !== undefined) {
          expect(data.metrics).toHaveLength(expected.metrics.length);
        }
        if (expected.entries !== undefined) {
          expect(data.entries).toHaveLength(expected.entries.length);
        }
        if (expected.guestId) {
          expect(data.guestId).toBe(expected.guestId);
        }
      }

      return data as QueuedMetricsData;
    };
    
    await use(validator);
  },

  createGuestMetric: async ({ page }, use) => {
    const creator = async (metric: Partial<GuestMetric>) => {
      const fullMetric: GuestMetric = {
        id: `metric_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`,
        name: 'Test Metric',
        type: 'COUNTER',
        category: 'Health',
        icon: '📊',
        color: '#3b82f6',
        config: { defaultValue: 0, min: 0 },
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
        guestId: `guest_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`,
        ...metric,
      };

      await page.evaluate((metric) => {
        const guestId = localStorage.getItem('guest_id') || metric.guestId;
        if (!localStorage.getItem('guest_id')) {
          localStorage.setItem('guest_id', guestId);
        }

        const existingData = localStorage.getItem('guest_metrics_queue');
        const queuedData = existingData ? JSON.parse(existingData) : {
          guestId,
          metrics: [],
          entries: [],
          createdAt: new Date().toISOString(),
        };

        queuedData.metrics.push(metric);
        localStorage.setItem('guest_metrics_queue', JSON.stringify(queuedData));
      }, fullMetric);

      return fullMetric;
    };
    
    await use(creator);
  },

  createGuestEntry: async ({ page }, use) => {
    const creator = async (entry: Partial<GuestEntry>) => {
      const fullEntry: GuestEntry = {
        id: `entry_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`,
        metricId: '',
        value: 0,
        loggedAt: new Date().toISOString(),
        createdAt: new Date().toISOString(),
        updatedAt: new Date().toISOString(),
        guestId: `guest_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`,
        ...entry,
      };

      await page.evaluate((entry) => {
        const guestId = localStorage.getItem('guest_id') || entry.guestId;
        if (!localStorage.getItem('guest_id')) {
          localStorage.setItem('guest_id', guestId);
        }

        const existingData = localStorage.getItem('guest_metrics_queue');
        const queuedData = existingData ? JSON.parse(existingData) : {
          guestId,
          metrics: [],
          entries: [],
          createdAt: new Date().toISOString(),
        };

        queuedData.entries.push(entry);
        localStorage.setItem('guest_metrics_queue', JSON.stringify(queuedData));
      }, fullEntry);

      return fullEntry;
    };
    
    await use(creator);
  },

  getGuestData: async ({ page }, use) => {
    const getter = async () => {
      const data = await page.evaluate(() => {
        const stored = localStorage.getItem('guest_metrics_queue');
        return stored ? JSON.parse(stored) : {
          guestId: localStorage.getItem('guest_id') || '',
          metrics: [],
          entries: [],
          createdAt: new Date().toISOString(),
        };
      });
      return data as QueuedMetricsData;
    };
    
    await use(getter);
  },

  metricCreationPage: async ({ page }, use) => {
    await use(new MetricCreationPage(page));
  },

  navigationPage: async ({ page }, use) => {
    await use(new NavigationPage(page));
  },
});

/**
 * Page Object Model for Metric Creation Flow
 */
export class MetricCreationPage {
  constructor(private page: Page) {}

  // Navigation
  async goto() {
    await this.page.goto('/metrics/create');
  }

  // Template Step Elements
  get createCustomButton() {
    return this.page.locator('[data-testid="create-custom-metric"]').or(
      this.page.locator('text=Create Custom').first()
    );
  }

  get useTemplateButton() {
    return this.page.locator('[data-testid="use-template-metric"]').or(
      this.page.locator('text=Use Template').first()
    );
  }

  // Type Step Elements
  getMetricTypeCard(type: string) {
    return this.page.locator(`[data-testid="metric-type-${type}"]`).or(
      this.page.locator(`text=${this.getTypeLabel(type)}`).first()
    );
  }

  private getTypeLabel(type: string): string {
    const labels: Record<string, string> = {
      'COUNTER': 'Counter',
      'SCALE': 'Scale',
      'TIME': 'Time',
      'BOOLEAN': 'Yes/No',
      'TEXT': 'Text',
      'CHECKLIST': 'Checklist'
    };
    return labels[type] || type;
  }

  // Form Elements
  get nameInput() {
    return this.page.locator('input[name="name"]').or(
      this.page.locator('label:has-text("Name") + * input')
    );
  }

  get descriptionTextarea() {
    return this.page.locator('textarea[name="description"]').or(
      this.page.locator('label:has-text("Description") + * textarea')
    );
  }

  get categorySelect() {
    return this.page.locator('select[name="category"]').or(
      this.page.locator('[data-testid="category-select"]')
    );
  }

  getIconButton(icon: string) {
    return this.page.locator(`button:has-text("${icon}")`);
  }

  getColorButton(color: string) {
    return this.page.locator(`button[style*="${color}"]`);
  }

  // Config Elements
  get minInput() {
    return this.page.locator('input[name="config.min"]').or(
      this.page.locator('label:has-text("Minimum") + * input')
    );
  }

  get maxInput() {
    return this.page.locator('input[name="config.max"]').or(
      this.page.locator('label:has-text("Maximum") + * input')
    );
  }

  get stepInput() {
    return this.page.locator('input[name="config.step"]').or(
      this.page.locator('label:has-text("Step") + * input')
    );
  }

  get unitInput() {
    return this.page.locator('input[name="config.unit"]').or(
      this.page.locator('label:has-text("Unit") + * input')
    );
  }

  // Navigation Buttons
  get backButton() {
    return this.page.locator('button:has-text("Back")');
  }

  get nextButton() {
    return this.page.locator('button:has-text("Next")');
  }

  get createMetricButton() {
    return this.page.locator('button:has-text("Create Metric")');
  }

  // Actions
  async createCustomMetric() {
    await this.createCustomButton.click();
  }

  async selectMetricType(type: string) {
    await this.getMetricTypeCard(type).click();
  }

  async fillMetricDetails(details: {
    name: string;
    description?: string;
    category?: string;
    icon?: string;
    color?: string;
  }) {
    await this.nameInput.fill(details.name);
    
    if (details.description) {
      await this.descriptionTextarea.fill(details.description);
    }

    if (details.category) {
      const categoryDropdown = this.page.locator('[role="combobox"]').first();
      await categoryDropdown.click();
      await this.page.locator(`[role="option"]:has-text("${details.category}")`).click();
    }

    if (details.icon) {
      await this.getIconButton(details.icon).click();
    }

    if (details.color) {
      await this.getColorButton(details.color).click();
    }
  }

  async fillScaleConfig(config: {
    min?: number;
    max?: number;
    step?: number;
    unit?: string;
  }) {
    if (config.min !== undefined) {
      await this.minInput.fill(config.min.toString());
    }
    if (config.max !== undefined) {
      await this.maxInput.fill(config.max.toString());
    }
    if (config.step !== undefined) {
      await this.stepInput.fill(config.step.toString());
    }
    if (config.unit) {
      await this.unitInput.fill(config.unit);
    }
  }

  async proceedToNextStep() {
    await this.nextButton.click();
  }

  async createMetric() {
    await this.createMetricButton.click();
  }

  // Full flow methods
  async createCompleteMetric(details: {
    type: string;
    name: string;
    description?: string;
    category?: string;
    icon?: string;
    color?: string;
    config?: any;
  }) {
    await this.goto();
    await this.createCustomMetric();
    await this.selectMetricType(details.type);
    await this.fillMetricDetails(details);
    await this.proceedToNextStep();
    
    if (details.config && details.type === 'SCALE') {
      await this.fillScaleConfig(details.config);
    }
    
    await this.createMetric();
  }
}

/**
 * Page Object Model for Navigation
 */
export class NavigationPage {
  constructor(private page: Page) {}

  // Bottom Navigation
  get dashboardNavButton() {
    return this.page.locator('[data-testid="nav-dashboard"]').or(
      this.page.locator('nav a[href="/dashboard"]')
    );
  }

  get loggingNavButton() {
    return this.page.locator('[data-testid="nav-logging"]').or(
      this.page.locator('nav a[href="/log"]')
    );
  }

  get metricsNavButton() {
    return this.page.locator('[data-testid="nav-metrics"]').or(
      this.page.locator('nav a[href="/metrics"]')
    );
  }

  // Actions
  async goToDashboard() {
    await this.dashboardNavButton.click();
  }

  async goToLogging() {
    await this.loggingNavButton.click();
  }

  async goToMetrics() {
    await this.metricsNavButton.click();
  }

  async waitForNavigation() {
    await this.page.waitForLoadState('networkidle');
  }

  // Validation
  async expectCurrentPath(path: string) {
    await expect(this.page).toHaveURL(new RegExp(path));
  }
}

export { expect };