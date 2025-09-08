# PWA E2E Test Suite

This comprehensive end-to-end test suite validates all guest mode user journeys and functionality of the PWA application using Playwright.

## Test Structure

### Core Test Files

- **`guest-metric-creation.spec.ts`** - Tests metric creation workflow
- **`guest-entry-logging.spec.ts`** - Tests entry logging functionality  
- **`guest-data-persistence.spec.ts`** - Tests data persistence across sessions
- **`navigation-ui.spec.ts`** - Tests navigation and UI components
- **`edge-cases-error-handling.spec.ts`** - Tests error handling and edge cases
- **`test-suite.spec.ts`** - Critical path smoke tests

### Supporting Files

- **`fixtures/base.ts`** - Custom Playwright fixtures and page object models
- **`utils/test-helpers.ts`** - Utility functions for test operations

## Test Coverage

### 1. Guest Metric Creation Flow
- Navigation to metric creation page
- Template vs custom metric selection
- All metric types (Counter, Scale, Boolean, Text, Time, Checklist)
- Form validation and error handling
- Metric configuration for different types
- Back navigation through creation steps
- Multiple metric creation

### 2. Guest Entry Logging Flow
- Navigation to logging page
- Quick action logging for all metric types
- Manual entry with custom values
- Entry validation and error handling
- Multiple entries for same/different metrics
- Entry timestamps and notes
- Different data type handling

### 3. Guest Data Persistence
- Data persistence across page reloads
- Data persistence across browser sessions
- Complex nested data structure persistence
- Data persistence during navigation
- Large dataset handling
- Cross-tab data consistency
- Data clearing functionality

### 4. Navigation and UI Testing
- Page navigation and routing
- Bottom navigation functionality
- Responsive design (mobile, tablet, desktop)
- Dynamic viewport changes
- Loading states and performance
- UI component rendering
- Interactive element behavior
- Visual consistency
- Basic accessibility compliance

### 5. Edge Cases and Error Handling
- Extreme input values and lengths
- Special characters and formatting
- Rapid user interactions
- Data storage edge cases (quota, corruption)
- Network failure scenarios
- Memory pressure handling
- Browser compatibility issues
- Data validation edge cases

## Running the Tests

### Prerequisites
- Node.js installed
- PWA application running on `http://localhost:3002`

### Setup
```bash
# Install dependencies (if not already done)
npm install

# Install Playwright browsers
npx playwright install
```

### Running Tests

```bash
# Run all E2E tests
npm run test:e2e

# Run tests with UI mode
npm run test:e2e:ui

# Run tests in headed mode (visible browser)
npm run test:e2e:headed

# Run tests with debugging
npm run test:e2e:debug

# Run specific test file
npx playwright test guest-metric-creation.spec.ts

# Run tests with specific browser
npx playwright test --project=chromium

# Run critical path tests only
npx playwright test test-suite.spec.ts
```

### Parallel Execution
```bash
# Run tests in parallel (default)
npx playwright test

# Run tests serially 
npx playwright test --workers=1

# Run specific number of workers
npx playwright test --workers=4
```

## Test Configuration

The tests are configured via `playwright.config.ts` with:

- **Base URL**: `http://localhost:3002`
- **Browsers**: Chromium, Firefox, WebKit
- **Mobile Testing**: Pixel 5, iPhone 12
- **Timeouts**: 10s actions, 30s navigation
- **Retries**: 2 on CI, 0 locally
- **Screenshots**: On failure only
- **Videos**: On failure only
- **Traces**: On retry

## Page Object Models

### MetricCreationPage
Handles the metric creation workflow:
```typescript
// Navigate and create a metric
await metricCreationPage.goto();
await metricCreationPage.createCustomMetric();
await metricCreationPage.selectMetricType('COUNTER');
await metricCreationPage.fillMetricDetails({
  name: 'Test Metric',
  category: 'Health'
});
await metricCreationPage.createMetric();
```

### NavigationPage
Handles app navigation:
```typescript
// Navigate between pages
await navigationPage.goToMetrics();
await navigationPage.goToLogging();
await navigationPage.expectCurrentPath('/metrics');
```

## Custom Fixtures

### Data Fixtures
- `cleanStorage` - Clears localStorage before each test
- `validateGuestData` - Validates localStorage structure
- `createGuestMetric` - Creates test metrics
- `createGuestEntry` - Creates test entries
- `getGuestData` - Retrieves current guest data

### Usage Example
```typescript
test('should create and persist metric', async ({ 
  page, 
  cleanStorage, 
  createGuestMetric, 
  validateGuestData 
}) => {
  // cleanStorage automatically clears data
  
  const metric = await createGuestMetric({
    name: 'Test Metric',
    type: 'COUNTER'
  });
  
  await page.reload();
  
  const guestData = await validateGuestData({ 
    metrics: [{}] 
  });
  
  expect(guestData.metrics[0].name).toBe('Test Metric');
});
```

## Test Helpers

The `TestHelpers` class provides utilities:

```typescript
const helpers = new TestHelpers(page);

// Wait for PWA to be ready
await helpers.waitForPWAReady();

// Clear all storage
await helpers.clearAllStorage();

// Create mock data
await helpers.createMockGuestData({
  metricsCount: 5,
  entriesCount: 10
});

// Take debug screenshots
await helpers.takeDebugScreenshot('error-state');

// Validate data persistence
await helpers.refreshAndVerifyPersistence();
```

## CI/CD Integration

Tests are configured for continuous integration:

- **Retries**: Automatic retry on failure (CI only)
- **Parallel Execution**: Multiple workers on CI
- **Artifacts**: Screenshots, videos, traces on failure
- **Reports**: HTML and JUnit format

## Debugging Tests

### Debug Mode
```bash
npm run test:e2e:debug
```

### Headed Mode
```bash
npm run test:e2e:headed
```

### Step Through Tests
```typescript
test('debug test', async ({ page }) => {
  await page.pause(); // Pauses execution for debugging
});
```

### Screenshots and Videos
Failed tests automatically capture:
- Screenshots of final state
- Video recordings of test execution
- Playwright traces for detailed debugging

## Best Practices

### Test Organization
- Group related tests in `describe` blocks
- Use descriptive test names
- Keep tests independent and isolated
- Clean up test data appropriately

### Selectors
- Use data-testid attributes when possible
- Fallback to semantic selectors (text, role)
- Avoid brittle CSS selectors
- Use page object models for reusable elements

### Assertions
- Use specific, meaningful assertions
- Test user-visible behavior, not implementation
- Include timeout-aware waiting
- Validate both positive and negative cases

### Data Management
- Use fixtures for test data creation
- Validate data persistence explicitly
- Test with realistic data volumes
- Handle data cleanup between tests

## Troubleshooting

### Common Issues

**Tests timing out**
- Check if PWA server is running on port 3002
- Increase timeout in specific tests if needed
- Verify network connectivity

**Flaky tests**
- Add proper waits for async operations
- Use `waitForLoadState('networkidle')`
- Avoid hard-coded timeouts

**Data persistence issues**
- Ensure localStorage is properly cleared
- Check for race conditions in data operations
- Validate data format and structure

**UI interaction issues**
- Wait for elements to be visible/enabled
- Use proper selectors that don't change
- Handle dynamic content loading

### Getting Help

1. Check test output for specific error messages
2. Review screenshots/videos of failed tests
3. Use debug mode to step through tests
4. Check PWA application logs for errors
5. Verify test environment matches expected setup

## Extending the Test Suite

### Adding New Tests
1. Create new spec file or add to existing
2. Use established patterns and fixtures
3. Follow naming conventions
4. Add appropriate test coverage

### Creating Custom Fixtures
```typescript
export const test = base.extend<{
  customFixture: string;
}>({
  customFixture: async ({}, use) => {
    // Setup logic
    await use('fixture value');
    // Cleanup logic
  }
});
```

### Adding Page Objects
```typescript
export class NewPageObject {
  constructor(private page: Page) {}
  
  get importantButton() {
    return this.page.locator('[data-testid="important-button"]');
  }
  
  async performAction() {
    await this.importantButton.click();
  }
}
```