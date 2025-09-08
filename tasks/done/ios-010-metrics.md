---
title: "Metric Creation and Management System"
owner:
  name: "Development Team"
  email: "dev@mlog.com"
assignee:
  name: "iOS Developer"
  email: "ios-dev@mlog.com"
planned_date: "2024-01-19"
created_date: "2024-01-05"
priority: "high"
tags: ["ios", "metrics", "guest-mode", "templates"]
---

# Metric Creation and Management System

## Description
Implement the system for creating and managing metrics in guest mode. Create default metric templates and provide the foundation for metric customization that will be expanded in later phases.

## Acceptance Criteria
- [x] Create default metric templates (Mood, Energy, Water, Sleep Quality, Exercise)
- [x] Implement metric template creation system with proper validation
- [x] Add metric icon selection interface using SF Symbols
- [x] Create color picker for metric customization
- [x] Implement metric type configuration (scale ranges, units, etc.)
- [x] Add metric validation logic for all types (numeric, scale, boolean, text, duration)
- [x] Create metric management interface for viewing and basic editing
- [x] Implement metric deletion with confirmation (guest mode limit: 5 metrics)
- [x] Add proper error handling for invalid metric configurations
- [x] Create unit tests for all metric creation and validation logic

## Notes
- Guest mode limited to 5 metrics maximum (upgrade incentive)
- Default metrics should cover common use cases
- Icon and color selection enhances personalization
- Validation prevents invalid configurations that could break logging
- Metric templates will be expanded with community templates later
- All metric operations should be reversible where possible

## Related Tasks
- Depends on: ios-005-guest-models.md, ios-006-guest-repository.md, ios-009-onboarding.md
- Enables: ios-011-logging.md