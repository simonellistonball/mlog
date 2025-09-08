---
title: "Setup PostgreSQL with connection pooling"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-27"
created_date: "2025-07-27"
priority: "high"
tags: ["backend", "database", "postgresql"]
---

# Setup PostgreSQL with connection pooling

## Description
Configure PostgreSQL database connection with connection pooling, proper error handling, and health checks.

## Acceptance Criteria
- [x] Setup PostgreSQL connection with pg library
- [x] Configure connection pooling
- [x] Create database health check endpoint
- [x] Setup proper error handling for DB operations
- [x] Configure database connection retry logic
- [x] Create database utility functions

## Notes
Connection pool should be optimized for expected load. Include proper connection cleanup and monitoring.

## Related Tasks
- Database schema design
- Migration framework setup
- Fastify server setup