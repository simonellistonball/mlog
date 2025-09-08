---
title: "Create GitHub Actions workflows"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-27"
created_date: "2025-07-27"
priority: "medium"
tags: ["foundation", "ci-cd", "automation"]
---

# Create GitHub Actions workflows

## Description
Setup CI/CD pipelines for automated testing, linting, type checking, and deployment preparation.

## Acceptance Criteria
- [ ] Create workflow for pull request validation
- [ ] Setup automated testing on push/PR
- [ ] Configure linting and type checking
- [ ] Setup dependency security scanning
- [ ] Create deployment preparation workflow
- [ ] Configure environment-specific deployments

## Notes
Workflows should be fast and provide clear feedback. Include caching for dependencies and test results.

## Related Tasks
- Monorepo structure setup
- Testing framework setup