---
title: "Metrics Integration Tests Implementation"
owner:
  name: "Engineering Team"
  email: "engineering@mlog.app"
assignee:
  name: "Test Engineer"
  email: "test-engineer@mlog.app"
planned_date: "2025-07-28"
created_date: "2025-07-28"
priority: "high"
tags: ["integration-tests", "metrics", "api", "backend"]
---

# Metrics Integration Tests Implementation

## Description
Implement comprehensive integration tests for the metrics API endpoints following the existing patterns from the auth integration tests. Tests should cover all CRUD operations, validation, edge cases, performance considerations, security aspects, and multi-tenant isolation.

## Acceptance Criteria
- [ ] Happy Path test suite implemented covering all successful scenarios
- [ ] Validation Errors test suite covering all input validation scenarios
- [ ] Edge Cases test suite handling boundary conditions and unusual inputs
- [ ] Performance test suite validating response times and rate limiting
- [ ] Security test suite ensuring proper authorization and data isolation
- [ ] Multi-tenant isolation test suite verifying user data separation
- [ ] Synchronization test suite for conflict resolution scenarios
- [ ] All tests follow existing patterns from auth tests
- [ ] Helper functions and fixtures created for reusability
- [ ] Tests achieve 100% coverage of metrics API endpoints

## Test Suites to Implement

### 1. Happy Path Suite (`happy-path.test.ts`)
- Create a new metric with valid data
- Retrieve user's metrics list
- Get specific metric by ID
- Update metric properties
- Delete a metric (soft delete)
- Create metric from template
- Reorder metrics (sort_order)

### 2. Validation Errors Suite (`validation-errors.test.ts`)
- Invalid metric types
- Missing required fields
- Invalid configuration for each metric type
- Invalid color format
- Name length validation
- Invalid category values
- Config validation for NUMBER, SCALE, CHOICE, etc.

### 3. Edge Cases Suite (`edge-cases.test.ts`)
- Maximum metrics limit (FREE vs PRO tiers)
- Concurrent metric creation
- Large batch operations
- Unicode and special characters in names
- Very large configuration objects
- Timezone considerations
- Null vs undefined handling

### 4. Performance Suite (`performance.test.ts`)
- Response time validation
- Rate limiting per endpoint
- Bulk operations performance
- Query optimization validation
- Caching effectiveness
- Pagination performance

### 5. Security Suite (`security.test.ts`)
- Authorization checks (can't access other users' metrics)
- SQL injection prevention
- XSS prevention in metric names/descriptions
- CSRF protection
- Token validation
- Expired token handling

### 6. Multi-tenant Isolation Suite (`multi-tenant.test.ts`)
- Users can only see their own metrics
- Metrics IDs don't leak across users
- Template metrics properly isolated
- Deleted metrics remain isolated
- Search doesn't cross tenant boundaries

### 7. Synchronization Suite (`sync.test.ts`)
- Conflict resolution for concurrent updates
- Sync version tracking
- Delta sync functionality
- Offline changes reconciliation
- Device-specific sync states

## Helper Functions to Create

### `MetricsTestHelper`
- `createMetric(user, metricData)`
- `getMetrics(user, options)`
- `updateMetric(user, metricId, updates)`
- `deleteMetric(user, metricId)`
- `bulkCreateMetrics(user, metricsArray)`
- `validateMetricResponse(metric)`

### `MetricFactory`
- `createValidNumberMetric()`
- `createValidScaleMetric()`
- `createValidBooleanMetric()`
- `createValidTextMetric()`
- `createValidChoiceMetric()`
- `createValidDurationMetric()`
- `createInvalidMetric(type)`
- `createMetricBatch(count, type)`

## Test Data Fixtures

### Valid Metric Configurations
```typescript
export const MetricConfigs = {
  NUMBER: {
    min: 0,
    max: 100,
    unit: 'kg',
    precision: 2
  },
  SCALE: {
    min: 1,
    max: 10,
    step: 1,
    labels: { min: 'Poor', mx: 'Excellent' } 
  },
  CHOICE: {
    options: ['Option A', 'Option B', 'Option C'],
    multiSelect: false
  },
  TEXT: {
    maxLength: 500,
    multiline: true
  },
  DURATION: {
    format: 'HH:mm:ss',
    maxDuration: 86400
  }
};
```

## Notes
- All tests should use transaction rollback for database cleanup
- Mock external services where appropriate
- Use realistic test data that matches production scenarios
- Ensure tests are deterministic and can run in parallel
- Follow AAA pattern: Arrange, Act, Assert
- Include negative test cases for all validations
- Test both JSON and form-data content types where applicable

## Related Tasks
- Backend metrics service implementation
- API documentation update
- Performance benchmarking setup