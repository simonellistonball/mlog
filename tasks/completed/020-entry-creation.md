---
title: "Single entry creation with validation"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-30"
created_date: "2025-07-27"
priority: "high"
tags: ["logging", "entries", "validation"]
---

# Single entry creation with validation

## Description
Implement entry creation API with comprehensive validation, type checking, and proper error handling.

## Acceptance Criteria
- [x] Create entry creation endpoint
- [x] Implement value validation by metric type
- [x] Add timestamp validation (including retroactive)
- [x] Validate metric ownership
- [x] Implement proper error responses
- [x] Add entry deduplication logic

## Notes
Entry creation is the core functionality of the app. Validation should be thorough and provide clear feedback for invalid inputs.

## Related Tasks
- Metric type validation
- Batch entry operations
- Entry retrieval system