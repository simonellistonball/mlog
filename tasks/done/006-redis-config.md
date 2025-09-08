---
title: "Configure Redis for caching and sessions"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-27"
created_date: "2025-07-27"
priority: "high"
tags: ["backend", "redis", "caching"]
---

# Configure Redis for caching and sessions

## Description
Setup Redis for session management, caching, and rate limiting with proper connection handling and health checks.

## Acceptance Criteria
- [x] Setup Redis connection with ioredis
- [x] Configure session storage
- [x] Setup caching utilities
- [x] Create Redis health check
- [x] Configure connection retry logic
- [x] Setup Redis key naming conventions

## Notes
Redis should be configured for both session storage and general caching. Include proper key expiration and cleanup strategies.

## Related Tasks
- Authentication system
- Rate limiting implementation
- Fastify server setup