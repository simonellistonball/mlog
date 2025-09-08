---
title: "Design core database schema"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-27"
created_date: "2025-07-27"
priority: "high"
tags: ["database", "schema", "design"]
---

# Design core database schema

## Description
Create the core database schema including users, metrics, entries, and sync_state tables with proper indexes and constraints.

## Acceptance Criteria
- [x] Create users table with authentication fields
- [x] Create metrics table with type validation
- [x] Create entries table with JSONB value storage
- [x] Create sync_state table for multi-device sync
- [x] Add performance indexes
- [x] Setup foreign key constraints
- [x] Add check constraints for data validation

## Notes
Schema should be optimized for the expected query patterns. Include proper indexing strategy from the MVP plan.

## Related Tasks
- Migration framework setup
- Database seeding
- PostgreSQL setup