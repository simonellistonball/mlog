---
title: "Rate limiting for authentication endpoints"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-28"
created_date: "2025-07-27"
priority: "medium"
tags: ["security", "rate-limiting", "authentication"]
---

# Rate limiting for authentication endpoints

## Description
Implement rate limiting for authentication endpoints to prevent brute force attacks and abuse.

## Acceptance Criteria
- [x] Setup Redis-based rate limiting
- [x] Configure limits for login attempts
- [x] Configure limits for registration
- [x] Configure limits for password reset
- [x] Implement progressive delays
- [x] Add IP-based and user-based limiting

## Notes
Rate limiting should be configurable and include both IP-based and user-based limits. Consider implementing progressive delays for repeated failures.

## Related Tasks
- Redis configuration
- Account lockout system
- Security monitoring