---
title: "Metric type validation (NUMBER, SCALE, BOOLEAN, TEXT, etc.)"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-29"
created_date: "2025-07-27"
priority: "high"
tags: ["metrics", "validation", "types"]
---

# Metric type validation (NUMBER, SCALE, BOOLEAN, TEXT, etc.)

## Description
Implement comprehensive metric type system with validation for different data types and their configurations.

## Acceptance Criteria
- [x] Define metric type enum (NUMBER, SCALE, BOOLEAN, TEXT, DURATION, CHOICE)
- [x] Create validation schemas for each type
- [x] Implement type-specific configuration validation
- [x] Add unit and range validation for numbers
- [x] Implement choice option validation
- [x] Create type conversion utilities

## Notes
Each metric type should have specific validation rules and configuration options. For example, SCALE metrics need min/max values, CHOICE metrics need option lists.

## Related Tasks
- JSON schema validation
- Metrics CRUD operations
- Entry value validation