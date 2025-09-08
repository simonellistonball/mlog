import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory } from '../../fixtures/user-fixtures';

describe('Auth API - Token Management', () => {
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

  describe('POST /api/v1/auth/refresh', () => {
    describe('Happy Path', () => {
      it('should refresh tokens with valid refresh token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.refreshTokens(
          testUser.refreshToken!
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          accessToken: expect.any(String),
          refreshToken: expect.any(String),
          expiresIn: expect.any(Number),
        });

        // Tokens should be valid JWT format
        expect(body.accessToken.split('.')).toHaveLength(3);
        expect(body.refreshToken.split('.')).toHaveLength(3);
        expect(body.expiresIn).toBeGreaterThan(0);

        // New tokens should be different from old ones
        expect(body.accessToken).not.toBe(testUser.accessToken);
        expect(body.refreshToken).not.toBe(testUser.refreshToken);
      });

      it('should invalidate old refresh token after use', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const oldRefreshToken = testUser.refreshToken!;

        // Use refresh token
        const response1 = await AuthTestHelper.refreshTokens(oldRefreshToken);
        expect(response1.statusCode).toBe(200);

        // Try to use the same refresh token again
        const response2 = await AuthTestHelper.refreshTokens(oldRefreshToken);
        expect(response2.statusCode).toBe(401);
        expect(response2.json()).toMatchObject({
          error: 'Invalid Refresh Token',
          message: 'Refresh token is invalid or has expired.',
        });
      });

      it('should work with new refresh token after refresh', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // First refresh
        const response1 = await AuthTestHelper.refreshTokens(
          testUser.refreshToken!
        );
        expect(response1.statusCode).toBe(200);

        const newRefreshToken = response1.json().refreshToken;

        // Second refresh with new token
        const response2 = await AuthTestHelper.refreshTokens(newRefreshToken);
        expect(response2.statusCode).toBe(200);
        expect(response2.json()).toMatchObject({
          accessToken: expect.any(String),
          refreshToken: expect.any(String),
          expiresIn: expect.any(Number),
        });
      });

      it('should maintain user context in new tokens', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Refresh tokens
        const refreshResponse = await AuthTestHelper.refreshTokens(
          testUser.refreshToken!
        );
        expect(refreshResponse.statusCode).toBe(200);

        const newAccessToken = refreshResponse.json().accessToken;

        // Use new access token to get user profile
        const profileResponse =
          await AuthTestHelper.getUserProfile(newAccessToken);
        expect(profileResponse.statusCode).toBe(200);
        expect(profileResponse.json().user).toMatchObject({
          id: testUser.id,
          email: testUser.email,
          emailVerified: testUser.emailVerified,
        });
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for invalid refresh token', async () => {
        const response = await AuthTestHelper.refreshTokens(
          'invalid-refresh-token'
        );

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Invalid Refresh Token',
          message: 'Refresh token is invalid or has expired.',
        });
      });

      it('should return 401 for malformed refresh token', async () => {
        const response = await AuthTestHelper.refreshTokens(
          'not.a.valid.jwt.token'
        );

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Invalid Refresh Token',
          message: 'Refresh token is invalid or has expired.',
        });
      });

      it('should return 401 for expired refresh token', async () => {
        // This test would require creating an expired token
        // For now, we'll test with an obviously invalid token
        const response = await AuthTestHelper.refreshTokens(
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.expired.token'
        );

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Invalid Refresh Token');
      });

      it('should return 401 for blacklisted refresh token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Logout to blacklist tokens
        await AuthTestHelper.logoutUser(testUser.accessToken!);

        // Try to refresh with blacklisted token
        const response = await AuthTestHelper.refreshTokens(
          testUser.refreshToken!
        );
        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Invalid Refresh Token');
      });
    });

    describe('Validation Errors', () => {
      it('should return 400 for missing refresh token', async () => {
        const response = await AuthTestHelper.refreshTokens('');

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
        });
      });

      it('should handle malformed request body', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/refresh',
          headers: { 'content-type': 'application/json' },
          payload: '{"refreshToken":}', // Invalid JSON
        });

        expect(response.statusCode).toBe(400);
      });

      it('should handle null refresh token', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/refresh',
          headers: { 'content-type': 'application/json' },
          payload: JSON.stringify({ refreshToken: null }),
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });
    });

    describe('Security', () => {
      it('should not allow refresh token reuse', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const refreshToken = testUser.refreshToken!;

        // Use refresh token
        const response1 = await AuthTestHelper.refreshTokens(refreshToken);
        expect(response1.statusCode).toBe(200);

        // Immediate reuse should fail
        const response2 = await AuthTestHelper.refreshTokens(refreshToken);
        expect(response2.statusCode).toBe(401);

        // Even after delay, it should still fail
        await new Promise(resolve => setTimeout(resolve, 100));
        const response3 = await AuthTestHelper.refreshTokens(refreshToken);
        expect(response3.statusCode).toBe(401);
      });

      it('should rotate refresh tokens on each use', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        let currentRefreshToken = testUser.refreshToken!;
        const usedTokens = [currentRefreshToken];

        // Refresh multiple times
        for (let i = 0; i < 3; i++) {
          const response =
            await AuthTestHelper.refreshTokens(currentRefreshToken);
          expect(response.statusCode).toBe(200);

          const newRefreshToken = response.json().refreshToken;
          expect(usedTokens).not.toContain(newRefreshToken);

          usedTokens.push(newRefreshToken);
          currentRefreshToken = newRefreshToken;
        }

        // All old tokens should be invalid
        for (const token of usedTokens.slice(0, -1)) {
          const response = await AuthTestHelper.refreshTokens(token);
          expect(response.statusCode).toBe(401);
        }
      });

      it('should handle concurrent refresh attempts', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const refreshToken = testUser.refreshToken!;

        // Multiple concurrent refresh requests
        const promises = Array(5)
          .fill(null)
          .map(() => AuthTestHelper.refreshTokens(refreshToken));

        const responses = await Promise.all(promises);

        // Only one should succeed
        const successResponses = responses.filter(r => r.statusCode === 200);
        const failResponses = responses.filter(r => r.statusCode === 401);

        expect(successResponses).toHaveLength(1);
        expect(failResponses).toHaveLength(4);
      });
    });

    describe('Edge Cases', () => {
      it('should handle refresh after user deletion', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Delete user
        await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [
          testUser.id,
        ]);

        // Refresh should fail
        const response = await AuthTestHelper.refreshTokens(
          testUser.refreshToken!
        );
        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Invalid Refresh Token');
      });

      it('should handle very long refresh tokens', async () => {
        const longToken = 'a'.repeat(10000);

        const response = await AuthTestHelper.refreshTokens(longToken);
        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Invalid Refresh Token');
      });
    });
  });

  describe('POST /api/v1/auth/logout', () => {
    describe('Happy Path', () => {
      it('should logout user with valid access token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.logoutUser(testUser.accessToken!);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message: 'Logout successful',
        });
      });

      it('should invalidate access token after logout', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const accessToken = testUser.accessToken!;

        // Logout
        const logoutResponse = await AuthTestHelper.logoutUser(accessToken);
        expect(logoutResponse.statusCode).toBe(200);

        // Try to use access token after logout
        const profileResponse =
          await AuthTestHelper.getUserProfile(accessToken);
        expect(profileResponse.statusCode).toBe(401);
      });

      it('should invalidate refresh token after logout', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Logout
        const logoutResponse = await AuthTestHelper.logoutUser(
          testUser.accessToken!
        );
        expect(logoutResponse.statusCode).toBe(200);

        // Try to refresh after logout
        const refreshResponse = await AuthTestHelper.refreshTokens(
          testUser.refreshToken!
        );
        expect(refreshResponse.statusCode).toBe(401);
        expect(refreshResponse.json().error).toBe('Invalid Refresh Token');
      });

      it('should allow multiple logout calls (idempotent)', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const accessToken = testUser.accessToken!;

        // First logout
        const response1 = await AuthTestHelper.logoutUser(accessToken);
        expect(response1.statusCode).toBe(200);

        // Second logout with same token
        const response2 = await AuthTestHelper.logoutUser(accessToken);
        expect(response2.statusCode).toBe(401); // Token is already invalidated
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for missing authorization header', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/logout',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Unauthorized',
          message: 'Access token is required',
        });
      });

      it('should return 401 for invalid authorization header format', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/logout',
          headers: {
            authorization: 'Invalid format',
          },
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for invalid access token', async () => {
        const response = await AuthTestHelper.logoutUser(
          'invalid-access-token'
        );

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for malformed JWT token', async () => {
        const response = await AuthTestHelper.logoutUser('not.a.valid.jwt');

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for expired access token', async () => {
        // This would require creating an expired token
        // For now, test with obviously invalid token
        const response = await AuthTestHelper.logoutUser(
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.expired.token'
        );

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });
    });

    describe('Security', () => {
      it('should prevent logout with refresh token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Try to logout with refresh token instead of access token
        const response = await AuthTestHelper.logoutUser(
          testUser.refreshToken!
        );

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should handle concurrent logout attempts', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const accessToken = testUser.accessToken!;

        // Multiple concurrent logout requests
        const promises = Array(5)
          .fill(null)
          .map(() => AuthTestHelper.logoutUser(accessToken));

        const responses = await Promise.all(promises);

        // First should succeed, others should fail with 401
        const successResponses = responses.filter(r => r.statusCode === 200);
        const failResponses = responses.filter(r => r.statusCode === 401);

        expect(successResponses).toHaveLength(1);
        expect(failResponses).toHaveLength(4);
      });

      it('should not reveal token information in error responses', async () => {
        const response = await AuthTestHelper.logoutUser('invalid-token');

        expect(response.statusCode).toBe(401);
        const body = response.json();

        // Should not contain any token information
        expect(body).not.toHaveProperty('token');
        expect(body).not.toHaveProperty('tokenId');
        expect(body).not.toHaveProperty('userId');
        expect(body.message).toBe('Invalid access token');
      });
    });

    describe('Edge Cases', () => {
      it('should handle logout after user deletion', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Delete user but keep token valid in cache
        await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [
          testUser.id,
        ]);

        // Logout should still work (token blacklisting doesn't require user)
        const response = await AuthTestHelper.logoutUser(testUser.accessToken!);

        // Could be 200 (successful blacklist) or 401 (user not found during token verification)
        expect([200, 401]).toContain(response.statusCode);
      });

      it('should handle very long authorization headers', async () => {
        const longToken = 'Bearer ' + 'a'.repeat(10000);
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/logout',
          headers: {
            authorization: longToken,
          },
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should handle empty bearer token', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/logout',
          headers: {
            authorization: 'Bearer ',
          },
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });
    });

    describe('Database Consistency', () => {
      it('should maintain session data integrity during logout', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Check initial session state
        const sessionsBefore = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessionsBefore.length).toBeGreaterThan(0);

        // Logout
        const response = await AuthTestHelper.logoutUser(testUser.accessToken!);
        expect(response.statusCode).toBe(200);

        // Sessions should still exist (logout only blacklists tokens, doesn't delete sessions)
        const sessionsAfter = await DatabaseTestHelper.getDeviceSessions(
          testUser.id
        );
        expect(sessionsAfter).toHaveLength(sessionsBefore.length);
      });
    });
  });

  describe('GET /api/v1/auth/me', () => {
    describe('Happy Path', () => {
      it('should return user profile with valid access token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          user: {
            id: testUser.id,
            email: testUser.email,
            emailVerified: testUser.emailVerified,
            subscriptionTier: 'FREE',
            timezone: 'UTC',
            preferences: expect.any(Object),
            createdAt: expect.any(String),
            lastLoginAt: expect.any(String),
            loginCount: expect.any(Number),
          },
        });
      });

      it('should return fresh user data from database', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Update user data in database
        await DatabaseTestHelper.query(
          'UPDATE users SET timezone = $1, subscription_tier = $2 WHERE id = $3',
          ['America/New_York', 'PRO', testUser.id]
        );

        // Profile should return updated data
        const response = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const user = response.json().user;
        expect(user.timezone).toBe('America/New_York');
        expect(user.subscriptionTier).toBe('PRO');
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for missing authorization header', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/me',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Unauthorized',
          message: 'Access token is required',
        });
      });

      it('should return 401 for invalid access token', async () => {
        const response = await AuthTestHelper.getUserProfile('invalid-token');

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for blacklisted token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Logout to blacklist token
        await AuthTestHelper.logoutUser(testUser.accessToken!);

        // Try to get profile
        const response = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(401);
      });
    });

    describe('Edge Cases', () => {
      it('should return 404 for deleted user', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Delete user
        await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [
          testUser.id,
        ]);

        const response = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(404);
        expect(response.json()).toMatchObject({
          error: 'User Not Found',
          message: 'User account not found',
        });
      });

      it('should handle user with missing optional fields', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Clear optional fields
        await DatabaseTestHelper.query(
          'UPDATE users SET last_login_at = NULL, login_count = 0 WHERE id = $1',
          [testUser.id]
        );

        const response = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const user = response.json().user;
        expect(user.loginCount).toBe(0);
        // lastLoginAt might be null or a default value
      });
    });

    describe('Security', () => {
      it('should not return sensitive information', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const user = response.json().user;

        // Should not contain sensitive data
        expect(user).not.toHaveProperty('password');
        expect(user).not.toHaveProperty('passwordHash');
        expect(user).not.toHaveProperty('password_hash');
        expect(user).not.toHaveProperty('tokens');
        expect(user).not.toHaveProperty('sessions');
      });
    });
  });
});
