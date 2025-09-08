---
title: "JWT access/refresh token system"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-28"
created_date: "2025-07-27"
priority: "high"
tags: ["authentication", "jwt", "tokens"]
---

# JWT access/refresh token system

## Description
Implement JWT-based authentication with access and refresh token system for secure API access.

## Acceptance Criteria
- [x] Setup JWT token generation and validation
- [x] Implement access token (short-lived)
- [x] Implement refresh token (long-lived)
- [x] Create token refresh endpoint
- [x] Setup token blacklisting for logout
- [x] Add JWT middleware for route protection

## Notes
Access tokens should be short-lived (15 minutes) with refresh tokens lasting longer (7 days). Include proper token validation and blacklisting for security.

## Related Tasks
- User authentication
- Session management
- Device session management