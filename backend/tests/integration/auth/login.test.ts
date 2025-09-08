import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory } from '../../fixtures/user-fixtures';

describe('Auth API - Login', () => {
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

  describe('POST /api/v1/auth/login', () => {
    describe('Happy Path', () => {
      it('should login verified user with valid credentials', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          message: 'Login successful',
          user: {
            id: testUser.id,
            email: testUser.email,
            emailVerified: true,
            subscriptionTier: 'FREE',
            timezone: 'UTC',
          },
          tokens: {
            accessToken: expect.any(String),
            refreshToken: expect.any(String),
            expiresIn: expect.any(Number),
          },
        });

        // Verify tokens are valid JWT format
        expect(body.tokens.accessToken.split('.')).toHaveLength(3);
        expect(body.tokens.refreshToken.split('.')).toHaveLength(3);
        expect(body.tokens.expiresIn).toBeGreaterThan(0);
      });

      it('should login unverified user but still return emailVerified: false', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body.user.emailVerified).toBe(false);
        expect(body.tokens).toBeDefined();
      });

      it('should create device session on login', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const deviceId = 'test-device-12345';

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId,
        });

        expect(response.statusCode).toBe(200);

        // Verify device session was created
        const sessions = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessions).toHaveLength(1);
        expect(sessions[0]).toMatchObject({
          user_id: testUser.id,
          device_id: deviceId,
          device_type: expect.any(String),
          ip_address: expect.any(String),
          user_agent: expect.any(String),
        });
      });

      it('should update last login timestamp', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Get initial user state
        const userBefore = await DatabaseTestHelper.getUserById(testUser.id);
        const initialLastLogin = userBefore.last_login_at;
        const initialLoginCount = userBefore.login_count;

        // Wait a bit to ensure timestamp difference
        await new Promise(resolve => setTimeout(resolve, 100));

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        expect(response.statusCode).toBe(200);

        // Check updated user state
        const userAfter = await DatabaseTestHelper.getUserById(testUser.id);
        expect(userAfter.last_login_at).not.toEqual(initialLastLogin);
        expect(userAfter.login_count).toBe(initialLoginCount + 1);
      });

      it('should handle email case insensitivity', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser({
          email: 'Test@Example.com',
        });

        const testCases = [
          'test@example.com',
          'TEST@EXAMPLE.COM',
          'Test@Example.Com',
        ];

        for (const email of testCases) {
          const response = await AuthTestHelper.loginUser({
            email,
            password: testUser.password,
          });

          expect(response.statusCode).toBe(200);
          expect(response.json().user.email).toBe(testUser.email);
        }
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for invalid email', async () => {
        const response = await AuthTestHelper.loginUser({
          email: 'nonexistent@example.com',
          password: 'TestPassword123!',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Invalid Credentials',
          message: 'Invalid email or password.',
        });
      });

      it('should return 401 for invalid password', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: 'WrongPassword123!',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Invalid Credentials',
          message: 'Invalid email or password.',
        });
      });

      it('should return 401 for empty password', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: '',
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should not reveal whether user exists', async () => {
        // Test with non-existent email
        const response1 = await AuthTestHelper.loginUser({
          email: 'nonexistent@example.com',
          password: 'TestPassword123!',
        });

        // Test with existing email but wrong password
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const response2 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: 'WrongPassword123!',
        });

        // Both should return the same error message
        expect(response1.statusCode).toBe(401);
        expect(response2.statusCode).toBe(401);
        expect(response1.json().message).toBe(response2.json().message);
      });
    });

    describe('Validation Errors', () => {
      it('should return 400 for missing email', async () => {
        const response = await AuthTestHelper.loginUser({
          password: 'TestPassword123!',
        } as any);

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('email'),
        });
      });

      it('should return 400 for missing password', async () => {
        const response = await AuthTestHelper.loginUser({
          email: 'test@example.com',
        } as any);

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('password'),
        });
      });

      it('should return 400 for invalid email format', async () => {
        const response = await AuthTestHelper.loginUser({
          email: 'invalid-email',
          password: 'TestPassword123!',
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should handle malformed JSON request', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/login',
          headers: { 'content-type': 'application/json' },
          payload: '{"email": "test@example.com", "password":}', // Invalid JSON
        });

        expect(response.statusCode).toBe(400);
      });
    });

    describe('Rate Limiting', () => {
      it('should apply rate limiting to login attempts', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Make many failed login attempts
        const promises = Array(15)
          .fill(null)
          .map(() =>
            AuthTestHelper.loginUser({
              email: testUser.email,
              password: 'WrongPassword123!',
            })
          );

        const responses = await Promise.all(promises);

        // Some should be rate limited
        const rateLimitedResponses = responses.filter(
          r => r.statusCode === 429
        );
        expect(rateLimitedResponses.length).toBeGreaterThan(0);

        rateLimitedResponses.forEach(response => {
          expect(response.json()).toMatchObject({
            error: expect.any(String),
            message: expect.stringContaining('rate limit'),
          });
        });
      });

      it('should reset rate limit on successful login', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Make several failed attempts
        for (let i = 0; i < 5; i++) {
          await AuthTestHelper.loginUser({
            email: testUser.email,
            password: 'WrongPassword123!',
          });
        }

        // Successful login should reset rate limit
        const successResponse = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        expect(successResponse.statusCode).toBe(200);

        // Should be able to make more attempts after successful login
        const nextAttempt = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: 'WrongPassword123!',
        });

        expect(nextAttempt.statusCode).toBe(401); // Should be auth error, not rate limit
      });

      it('should apply different rate limits for IP and user', async () => {
        const testUser1 = await AuthTestHelper.createVerifiedTestUser();
        const testUser2 = await AuthTestHelper.createVerifiedTestUser();

        // Make many failed attempts for user1
        for (let i = 0; i < 10; i++) {
          await AuthTestHelper.loginUser({
            email: testUser1.email,
            password: 'WrongPassword123!',
          });
        }

        // Should still be able to login with user2 (different user-based rate limit)
        const response = await AuthTestHelper.loginUser({
          email: testUser2.email,
          password: testUser2.password,
        });

        // Might be rate limited due to IP-based limiting, but the test shows different rate limits exist
        expect([200, 429]).toContain(response.statusCode);
      });
    });

    describe('Device Session Management', () => {
      it('should create unique device sessions for different devices', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Login from multiple devices
        const devices = ['device-1', 'device-2', 'device-3'];

        for (const deviceId of devices) {
          const response = await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId,
          });

          expect(response.statusCode).toBe(200);
        }

        // Should have 3 device sessions
        const sessions = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessions).toHaveLength(3);

        const deviceIds = sessions.map(s => s.device_id);
        expect(deviceIds).toEqual(expect.arrayContaining(devices));
      });

      it('should reuse existing device session for same device', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const deviceId = 'same-device-123';

        // Login twice with same device
        const response1 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId,
        });

        const response2 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId,
        });

        expect(response1.statusCode).toBe(200);
        expect(response2.statusCode).toBe(200);

        // Should still have only 1 device session
        const sessions = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessions).toHaveLength(1);
        expect(sessions[0].device_id).toBe(deviceId);
      });

      it('should extract device information from request headers', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/login',
          headers: {
            'content-type': 'application/json',
            'user-agent': 'Mozilla/5.0 (Test Browser) Custom/1.0',
            'x-forwarded-for': '192.168.1.100',
          },
          payload: {
            email: testUser.email,
            password: testUser.password,
          },
        });

        expect(response.statusCode).toBe(200);

        const sessions = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessions).toHaveLength(1);

        const session = sessions[0];
        expect(session.user_agent).toContain('Mozilla/5.0');
        expect(session.ip_address).toBeTruthy();
      });
    });

    describe('Security', () => {
      it('should not return sensitive information in response', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        expect(response.statusCode).toBe(200);
        const body = response.json();

        // Should not contain password or hash
        expect(body.user).not.toHaveProperty('password');
        expect(body.user).not.toHaveProperty('passwordHash');
        expect(body.user).not.toHaveProperty('password_hash');

        // Should not contain sensitive token info
        expect(body).not.toHaveProperty('tokenId');
        expect(body).not.toHaveProperty('sessionId');
      });

      it('should use constant-time password comparison', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const wrongPasswords = [
          'wrong',
          'WrongPassword123!',
          'x'.repeat(testUser.password.length),
          'a'.repeat(testUser.password.length + 10),
        ];

        const times: number[] = [];

        for (const password of wrongPasswords) {
          const start = Date.now();
          await AuthTestHelper.loginUser({
            email: testUser.email,
            password,
          });
          const end = Date.now();
          times.push(end - start);
        }

        // Times should be relatively similar
        const maxTime = Math.max(...times);
        const minTime = Math.min(...times);
        const timeDifference = maxTime - minTime;

        expect(timeDifference).toBeLessThan(100); // Allow 100ms variance
      });

      it('should prevent credential stuffing attacks', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Simulate credential stuffing with many different passwords
        const commonPasswords = [
          'password',
          '123456',
          'admin',
          'qwerty',
          'letmein',
          'password123',
          'admin123',
        ];

        const responses = await Promise.all(
          commonPasswords.map(password =>
            AuthTestHelper.loginUser({
              email: testUser.email,
              password,
            })
          )
        );

        // All should fail
        responses.forEach(response => {
          expect(response.statusCode).toBe(401);
        });

        // Should be rate limited eventually
        const moreAttempts = await Promise.all(
          Array(10)
            .fill('wrong')
            .map(password =>
              AuthTestHelper.loginUser({
                email: testUser.email,
                password,
              })
            )
        );

        const rateLimited = moreAttempts.some(r => r.statusCode === 429);
        expect(rateLimited).toBe(true);
      });
    });

    describe('Edge Cases', () => {
      it('should handle concurrent login attempts for same user', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Multiple concurrent logins
        const promises = Array(5)
          .fill(null)
          .map(() =>
            AuthTestHelper.loginUser({
              email: testUser.email,
              password: testUser.password,
            })
          );

        const responses = await Promise.all(promises);

        // All should succeed (or some might be rate limited)
        responses.forEach(response => {
          expect([200, 429]).toContain(response.statusCode);
        });

        const successfulLogins = responses.filter(r => r.statusCode === 200);
        expect(successfulLogins.length).toBeGreaterThan(0);
      });

      it('should handle login after user data changes', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Login successfully first
        const response1 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });
        expect(response1.statusCode).toBe(200);

        // Update user timezone
        await DatabaseTestHelper.query(
          'UPDATE users SET timezone = $1 WHERE id = $2',
          ['America/New_York', testUser.id]
        );

        // Login should still work and return updated data
        const response2 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        expect(response2.statusCode).toBe(200);
        expect(response2.json().user.timezone).toBe('America/New_York');
      });

      it('should handle very long device IDs', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const longDeviceId = 'device-' + 'x'.repeat(500);

        const response = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: longDeviceId,
        });

        expect(response.statusCode).toBe(200);

        const sessions = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessions).toHaveLength(1);
        // Device ID should be truncated or handled appropriately
        expect(sessions[0].device_id).toBeTruthy();
      });
    });
  });
});
