---
title: "Guest Data Models Implementation"
owner:
  name: "Development Team"
  email: "dev@mlog.com"
assignee:
  name: "iOS Developer"
  email: "ios-dev@mlog.com"
planned_date: "2024-01-12"
created_date: "2024-01-05"
priority: "high"
tags: ["ios", "models", "codable", "guest-mode"]
---

# Guest Data Models Implementation

## Description
Create the core data models for guest mode functionality including sessions, metrics, and entries. Implement proper value serialization, validation, and type safety to support all guest mode features.

## Acceptance Criteria
- [x] Implement GuestSession model with expiration logic and Codable conformance
- [x] Create GuestMetric model with MetricType enum (numeric, scale, boolean, text, duration, photo)
- [x] Implement GuestEntry model with flexible value serialization
- [x] Create metric configuration structs (ScaleConfiguration, NumericConfiguration, BooleanConfiguration)
- [x] Add comprehensive validation logic for all models
- [x] Implement proper JSON serialization/deserialization for complex values
- [x] Add computed properties for common operations (expiration dates, default values)
- [x] Create model extensions for database mapping
- [x] Implement Equatable and Hashable conformance where appropriate
- [x] Add unit tests covering all models, validation, and edge cases

## Notes
- Use Codable for easy JSON serialization
- GuestSession should track creation date and calculate expiration (30 days)
- MetricType enum drives UI behavior and validation rules
- Value serialization must handle all Swift types safely
- Validation should prevent invalid data from being stored
- Models should be immutable where possible for thread safety

## Related Tasks
- Depends on: ios-003-architecture.md, ios-004-database.md
- Enables: ios-006-guest-repository.md, ios-010-metrics.md