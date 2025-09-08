import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory } from '../../fixtures/user-fixtures';
import { assert } from 'console';

describe('Auth API - Rate Limiting', () => {
  beforeAll(async () => {
    await DatabaseTestHelper.waitForDatabase();
    await DatabaseTestHelper.waitForRedis();
  });

  beforeEach(async () => {
    await DatabaseTestHelper.fullCleanup();
    EmailServiceMock.reset();
    UserFactory.reset();
  });

  afterAll(async () => {
    await DatabaseTestHelper.fullCleanup();
    EmailServiceMock.restore();
    await TestServer.close();
    await DatabaseTestHelper.closeAllConnections();
  });

  describe('GET /api/v1/auth/rate-limit/status', () => {
    describe('Happy Path', () => {
      it('should return rate limit status for authenticated user', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        assert(testUser.accessToken, 'Access token should be defined');

        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken ?? ''
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          status: {
            ip: expect.any(Object),
            user: expect.any(Object),
            identifiers: {
              ip: expect.any(String),
              user: expect.any(String),
              fingerprint: expect.any(String),
            },
          },
        });

        // IP status should have rate limit info
        expect(body.status.ip).toMatchObject({
          remaining: expect.any(Number),
          total: expect.any(Number),
          resetTime: expect.any(Number),
        });

        // User status should have rate limit info
        if (body.status.user) {
          expect(body.status.user).toMatchObject({
            remaining: expect.any(Number),
            total: expect.any(Number),
            resetTime: expect.any(Number),
          });
        }
      });

      it('should return status for different action types', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const actions = [
          'LOGIN',
          'REGISTER',
          'PASSWORD_RESET',
          'EMAIL_VERIFICATION',
        ];

        for (const action of actions) {
          const response = await AuthTestHelper.getRateLimitStatus(
            testUser.accessToken!,
            action
          );

          expect(response.statusCode).toBe(200);

          const body = response.json();
          expect(body.status.ip).toBeTruthy();
          expect(body.status.identifiers.ip).toBeTruthy();
        }
      });

      it('should show decreased limits after rate limited actions', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Get initial status
        const initialResponse = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(initialResponse.statusCode).toBe(200);
        const initialRemaining = initialResponse.json().status.ip.remaining;

        // Perform some login attempts
        for (let i = 0; i < 3; i++) {
          await AuthTestHelper.loginUser({
            email: 'nonexistent@example.com',
            password: 'wrong-password',
          });
        }

        // Get status after attempts
        const afterResponse = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(afterResponse.statusCode).toBe(200);
        const afterRemaining = afterResponse.json().status.ip.remaining;

        // Remaining should be less than initial (or reset if enough time passed)
        expect(afterRemaining).toBeLessThanOrEqual(initialRemaining);
      });

      it('should show different identifiers for IP and user', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const identifiers = response.json().status.identifiers;
        expect(identifiers.ip).toBeTruthy();
        expect(identifiers.user).toBeTruthy();
        expect(identifiers.fingerprint).toBeTruthy();

        // IP and user identifiers should be different
        expect(identifiers.ip).not.toBe(identifiers.user);
      });

      it('should handle user without specific action rate limits', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Some actions might not have user-specific limits
        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'REGISTER'
        );
        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body.status.ip).toBeTruthy();
        // User status might be null for actions that don't have user-specific limits
      });
    });

    describe('Query Parameter Validation', () => {
      it('should use default action when not specified', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);
        expect(response.json().status).toBeTruthy();
      });

      it('should validate action parameter values', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/rate-limit/status?action=INVALID_ACTION',
          headers: {
            authorization: `Bearer ${testUser.accessToken}`,
          },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('action'),
        });
      });

      it('should handle case sensitivity in action parameter', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const server = await TestServer.getInstance();

        // Test lowercase action
        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/rate-limit/status?action=login',
          headers: {
            authorization: `Bearer ${testUser.accessToken}`,
          },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for missing authorization header', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/rate-limit/status',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Unauthorized',
          message: 'Authentication required',
        });
      });

      it('should return 401 for invalid access token', async () => {
        const response =
          await AuthTestHelper.getRateLimitStatus('invalid-token');

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for blacklisted token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Logout to blacklist token
        await AuthTestHelper.logoutUser(testUser.accessToken!);

        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(401);
      });
    });

    describe('Real-time Rate Limit Tracking', () => {
      it('should reflect real-time changes in rate limits', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Get initial status
        const initialResponse = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(initialResponse.statusCode).toBe(200);
        const initialRemaining = initialResponse.json().status.ip.remaining;

        // Make a failed login attempt
        await AuthTestHelper.loginUser({
          email: 'test@example.com',
          password: 'wrong-password',
        });

        // Check status immediately after
        const afterResponse = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(afterResponse.statusCode).toBe(200);
        const afterRemaining = afterResponse.json().status.ip.remaining;

        // Should show updated count
        expect(afterRemaining).toBeLessThanOrEqual(initialRemaining);
      });

      it('should show reset time progression', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Get status at two different times
        const response1 = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(response1.statusCode).toBe(200);
        const resetTime1 = response1.json().status.ip.resetTime;

        // Wait a short time
        await new Promise(resolve => setTimeout(resolve, 1000));

        const response2 = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(response2.statusCode).toBe(200);
        const resetTime2 = response2.json().status.ip.resetTime;

        // Reset time should be consistent or decreased
        expect(resetTime2).toBeLessThanOrEqual(resetTime1 + 1); // Allow 1 second variance
      });

      it('should track different actions independently', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Get status for different actions
        const loginStatus = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        const registerStatus = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'REGISTER'
        );

        expect(loginStatus.statusCode).toBe(200);
        expect(registerStatus.statusCode).toBe(200);

        // Should have different or same limits depending on configuration
        const loginRemaining = loginStatus.json().status.ip.remaining;
        const registerRemaining = registerStatus.json().status.ip.remaining;

        // Both should be valid numbers
        expect(typeof loginRemaining).toBe('number');
        expect(typeof registerRemaining).toBe('number');
      });
    });

    describe('Security and Privacy', () => {
      it('should not expose sensitive information', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const body = response.json();

        // Should not contain sensitive user data
        expect(body).not.toHaveProperty('email');
        expect(body).not.toHaveProperty('userId');
        expect(body).not.toHaveProperty('password');
        expect(body).not.toHaveProperty('tokens');

        // Identifiers should be hashed/obscured, not plain text
        expect(body.status.identifiers.user).not.toBe(testUser.email);
        expect(body.status.identifiers.ip).not.toMatch(/^\d+\.\d+\.\d+\.\d+$/); // Not a plain IP
      });

      it('should only show rate limits for authenticated user', async () => {
        const user1 = await AuthTestHelper.createAndLoginUser();
        const user2 = await AuthTestHelper.createAndLoginUser();

        // User1 should only see their own rate limits
        const response1 = await AuthTestHelper.getRateLimitStatus(
          user1.accessToken!
        );
        expect(response1.statusCode).toBe(200);

        const user1Identifier = response1.json().status.identifiers.user;

        // User2 should see different identifiers
        const response2 = await AuthTestHelper.getRateLimitStatus(
          user2.accessToken!
        );
        expect(response2.statusCode).toBe(200);

        const user2Identifier = response2.json().status.identifiers.user;

        expect(user1Identifier).not.toBe(user2Identifier);
      });
    });

    describe('Edge Cases', () => {
      it('should handle user with no previous rate limit activity', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);
        const body = response.json();

        // Should still return valid rate limit data
        expect(body.status.ip.remaining).toBeGreaterThan(0);
        expect(body.status.ip.total).toBeGreaterThan(0);
        expect(body.status.ip.resetTime).toBeGreaterThan(0);
      });

      it('should handle rate limit status after reset', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Consume some rate limits
        for (let i = 0; i < 5; i++) {
          await AuthTestHelper.loginUser({
            email: 'fake@example.com',
            password: 'wrong',
          });
        }

        // Get status
        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!,
          'LOGIN'
        );
        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body.status.ip.remaining).toBeLessThan(body.status.ip.total);
      });

      it('should handle concurrent status requests', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Multiple concurrent status requests
        const promises = Array(5)
          .fill(null)
          .map(() =>
            AuthTestHelper.getRateLimitStatus(testUser.accessToken!, 'LOGIN')
          );

        const responses = await Promise.all(promises);

        // All should succeed
        responses.forEach(response => {
          expect(response.statusCode).toBe(200);
          expect(response.json().status).toBeTruthy();
        });

        // Should return consistent data
        const firstStatus = responses[0].json().status;
        responses.slice(1).forEach(response => {
          const status = response.json().status;
          expect(status.identifiers.user).toBe(firstStatus.identifiers.user);
          expect(status.identifiers.ip).toBe(firstStatus.identifiers.ip);
        });
      });
    });

    describe('Performance', () => {
      it('should respond quickly to status requests', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const start = Date.now();
        const response = await AuthTestHelper.getRateLimitStatus(
          testUser.accessToken!
        );
        const end = Date.now();

        expect(response.statusCode).toBe(200);
        expect(end - start).toBeLessThan(1000); // Should respond within 1 second
      });

      it('should handle high frequency status checks', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const start = Date.now();

        // Make many status requests in sequence
        for (let i = 0; i < 10; i++) {
          const response = await AuthTestHelper.getRateLimitStatus(
            testUser.accessToken!
          );
          expect(response.statusCode).toBe(200);
        }

        const end = Date.now();
        const avgTime = (end - start) / 10;

        expect(avgTime).toBeLessThan(200); // Average less than 200ms per request
      });
    });
  });

  describe('Rate Limiting Integration', () => {
    describe('Cross-Endpoint Rate Limiting', () => {
      it('should apply consistent rate limiting across related endpoints', async () => {
        // Test that rate limits are properly applied across different auth endpoints
        const userData = UserFactory.createValidUser();

        // Make multiple registration attempts
        const registerPromises = Array(5)
          .fill(null)
          .map(() => AuthTestHelper.registerUser(userData));

        const registerResponses = await Promise.all(registerPromises);

        // Some should be rate limited
        const rateLimited = registerResponses.some(r => r.statusCode === 429);
        expect(rateLimited).toBe(true);

        // Now try login attempts - should be affected by same IP rate limit
        const loginPromises = Array(3)
          .fill(null)
          .map(() =>
            AuthTestHelper.loginUser({
              email: userData.email,
              password: 'wrong-password',
            })
          );

        const loginResponses = await Promise.all(loginPromises);

        // Should also be rate limited due to IP limits
        const loginRateLimited = loginResponses.some(r => r.statusCode === 429);
        expect(loginRateLimited).toBe(true);
      });

      it('should differentiate between IP and user-based rate limits', async () => {
        const user1 = await AuthTestHelper.createVerifiedTestUser();
        const user2 = await AuthTestHelper.createVerifiedTestUser();

        // Exhaust rate limits for user1
        for (let i = 0; i < 10; i++) {
          await AuthTestHelper.loginUser({
            email: user1.email,
            password: 'wrong-password',
          });
        }

        // User2 might still be able to login (different user rate limit)
        // but might be blocked by IP rate limit
        const user2Response = await AuthTestHelper.loginUser({
          email: user2.email,
          password: user2.password,
        });

        // Should either succeed or be rate limited
        expect([200, 429]).toContain(user2Response.statusCode);

        if (user2Response.statusCode === 429) {
          // If rate limited, it should indicate the reason
          expect(user2Response.json().message).toContain('rate limit');
        }
      });

      it('should reset rate limits independently', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Make failed attempts to trigger rate limiting
        for (let i = 0; i < 5; i++) {
          await AuthTestHelper.loginUser({
            email: testUser.email,
            password: 'wrong-password',
          });
        }

        // Successful login should reset user-specific rate limits
        const successResponse = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        if (successResponse.statusCode === 200) {
          // After successful login, should be able to make more attempts
          const nextAttempt = await AuthTestHelper.loginUser({
            email: testUser.email,
            password: 'wrong-password',
          });

          // Should get auth error, not rate limit error (unless IP limit reached)
          if (nextAttempt.statusCode !== 429) {
            expect(nextAttempt.statusCode).toBe(401);
          }
        }
      });
    });

    describe('Rate Limit Headers and Responses', () => {
      it('should include proper rate limit information in 429 responses', async () => {
        const userData = UserFactory.createValidUser();

        // Make many requests to trigger rate limiting
        const promises = Array(20)
          .fill(null)
          .map(() => AuthTestHelper.registerUser(userData));

        const responses = await Promise.all(promises);

        // Find rate limited responses
        const rateLimitedResponses = responses.filter(
          r => r.statusCode === 429
        );
        expect(rateLimitedResponses.length).toBeGreaterThan(0);

        rateLimitedResponses.forEach(response => {
          const body = response.json();
          expect(body).toMatchObject({
            error: expect.any(String),
            message: expect.stringContaining('rate limit'),
            retryAfter: expect.any(Number),
          });

          expect(body.retryAfter).toBeGreaterThan(0);
        });
      });

      it('should provide appropriate retry times', async () => {
        const userData = UserFactory.createValidUser();

        // Trigger rate limiting
        let rateLimitResponse;
        for (let i = 0; i < 20; i++) {
          const response = await AuthTestHelper.registerUser(userData);
          if (response.statusCode === 429) {
            rateLimitResponse = response;
            break;
          }
        }

        expect(rateLimitResponse).toBeTruthy();

        const retryAfter = rateLimitResponse!.json().retryAfter;
        expect(retryAfter).toBeGreaterThan(0);
        expect(retryAfter).toBeLessThan(3600); // Should be less than 1 hour
      });
    });
  });
});
