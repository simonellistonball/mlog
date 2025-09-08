---
title: "Create/read/update/delete metrics"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-29"
created_date: "2025-07-27"
priority: "high"
tags: ["metrics", "crud", "api"]
---

# Create/read/update/delete metrics

## Description
Implement CRUD operations for metrics with proper validation, user ownership, and type safety.

## Acceptance Criteria
- [x] Create metrics endpoint with validation
- [x] Read metrics with user filtering
- [x] Update metrics with ownership checks
- [x] Delete metrics with cascade handling
- [x] Implement metric type validation
- [x] Add pagination for metric lists

## Notes
Metrics are user-specific and should include proper ownership validation. Consider soft deletes to preserve historical data integrity.

## Related Tasks
- Metric type validation
- Input validation framework
- Database schema implementation