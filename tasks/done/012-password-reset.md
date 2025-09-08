---
title: "Password reset functionality"
owner:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
assignee:
  name: "Simon Elliston Ball"
  email: "simon.elliston.ball@anthropic.com"
planned_date: "2025-07-28"
created_date: "2025-07-27"
priority: "medium"
tags: ["authentication", "password", "reset"]
---

# Password reset functionality

## Description
Implement secure password reset flow with email-based token verification and rate limiting.

## Acceptance Criteria
- [x] Create password reset request endpoint
- [x] Generate secure reset tokens
- [x] Send reset email with secure link
- [x] Implement token validation and expiration
- [x] Create password update endpoint
- [x] Add rate limiting for reset requests

## Notes
Reset tokens should be single-use and expire within 1 hour. Include proper validation to prevent token reuse and brute force attacks.

## Related Tasks
- Email service integration
- Token management
- Password security implementation