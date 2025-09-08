---
title: "Setup Docker development environment"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-27"
created_date: "2025-07-27"
priority: "high"
tags: ["foundation", "docker", "development"]
---

# Setup Docker development environment

## Description
Create Docker configuration for local development including PostgreSQL, Redis, and the backend application with hot reloading.

## Acceptance Criteria
- [x] Create Dockerfile for backend application
- [x] Create docker-compose.yml for development stack
- [x] Configure PostgreSQL container with persistent volumes
- [x] Configure Redis container for caching and sessions
- [x] Setup hot reloading for development
- [x] Create development scripts for easy startup

## Notes
Development environment should support hot reloading and easy database resets for testing. Include health checks for all services.

## Related Tasks
- Monorepo structure setup
- Backend foundation setup