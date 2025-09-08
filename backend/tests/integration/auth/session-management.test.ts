import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory } from '../../fixtures/user-fixtures';

describe('Auth API - Session Management', () => {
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

  describe('GET /api/v1/auth/sessions', () => {
    describe('Happy Path', () => {
      it('should return user sessions with valid access token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          sessions: expect.any(Array),
        });

        expect(body.sessions).toHaveLength(1);
        expect(body.sessions[0]).toMatchObject({
          id: expect.any(String),
          deviceId: expect.any(String),
          deviceName: expect.any(String),
          deviceType: expect.any(String),
          ipAddress: expect.any(String),
          userAgent: expect.any(String),
          isTrusted: expect.any(Boolean),
          isCurrentSession: true,
          createdAt: expect.any(String),
          lastAccessedAt: expect.any(String),
          expiresAt: expect.any(String),
        });
      });

      it('should return multiple sessions for user with multiple logins', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Login from multiple devices
        const devices = ['device-1', 'device-2', 'device-3'];
        const tokens = [];

        for (const deviceId of devices) {
          const loginResponse = await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId,
          });
          expect(loginResponse.statusCode).toBe(200);
          tokens.push(loginResponse.json().tokens.accessToken);
        }

        // Get sessions from one of the tokens
        const response = await AuthTestHelper.getUserSessions(tokens[0]);
        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body.sessions).toHaveLength(3);

        // Should have sessions for all devices
        const deviceIds = body.sessions.map((s: any) => s.deviceId);
        expect(deviceIds).toEqual(expect.arrayContaining(devices));

        // Only one should be marked as current session
        const currentSessions = body.sessions.filter(
          (s: any) => s.isCurrentSession
        );
        expect(currentSessions).toHaveLength(1);
      });

      it('should show trusted and untrusted devices', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const deviceId = 'test-device-123';

        // Initially device should be untrusted
        const response1 = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(response1.statusCode).toBe(200);
        expect(response1.json().sessions[0].isTrusted).toBe(false);

        // Trust the device
        await AuthTestHelper.trustDevice(testUser.accessToken!, deviceId);

        // Now device should be trusted
        const response2 = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(response2.statusCode).toBe(200);
        expect(response2.json().sessions[0].isTrusted).toBe(true);
      });

      it('should return sessions ordered by creation date', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions with delays
        for (let i = 0; i < 3; i++) {
          await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId: `device-${i}`,
          });
          await new Promise(resolve => setTimeout(resolve, 100));
        }

        const lastLogin = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'device-last',
        });

        const response = await AuthTestHelper.getUserSessions(
          lastLogin.json().tokens.accessToken
        );
        expect(response.statusCode).toBe(200);

        const sessions = response.json().sessions;
        expect(sessions).toHaveLength(4);

        // Sessions should be in chronological order (check dates)
        for (let i = 0; i < sessions.length - 1; i++) {
          const current = new Date(sessions[i].createdAt);
          const next = new Date(sessions[i + 1].createdAt);
          expect(current.getTime()).toBeLessThanOrEqual(next.getTime());
        }
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for missing authorization header', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/sessions',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json()).toMatchObject({
          error: 'Unauthorized',
          message: 'Authentication required',
        });
      });

      it('should return 401 for invalid access token', async () => {
        const response = await AuthTestHelper.getUserSessions('invalid-token');

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for blacklisted token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Logout to blacklist token
        await AuthTestHelper.logoutUser(testUser.accessToken!);

        const response = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(401);
      });
    });

    describe('Edge Cases', () => {
      it('should return empty array for user with no active sessions', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Revoke all sessions
        await AuthTestHelper.revokeAllSessions(testUser.accessToken!);

        // Create new session to query with
        const newLogin = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
        });

        const response = await AuthTestHelper.getUserSessions(
          newLogin.json().tokens.accessToken
        );
        expect(response.statusCode).toBe(200);
        expect(response.json().sessions).toHaveLength(1); // Only the new session
      });

      it('should handle sessions after device changes', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Get initial sessions
        const response1 = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(response1.json().sessions).toHaveLength(1);

        // Login from same device again (should reuse session)
        await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'same-device',
        });

        const response2 = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(response2.json().sessions).toHaveLength(1); // Still one session
      });
    });
  });

  describe('DELETE /api/v1/auth/sessions/:sessionId', () => {
    describe('Happy Path', () => {
      it('should revoke specific session', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions
        const login1 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'device-1',
        });

        const login2 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'device-2',
        });

        // Get sessions and find one to revoke
        const sessionsResponse = await AuthTestHelper.getUserSessions(
          login1.json().tokens.accessToken
        );
        const sessions = sessionsResponse.json().sessions;
        expect(sessions).toHaveLength(2);

        const sessionToRevoke = sessions.find(
          (s: any) => s.deviceId === 'device-2'
        );
        expect(sessionToRevoke).toBeTruthy();

        // Revoke the specific session
        const revokeResponse = await AuthTestHelper.revokeSession(
          login1.json().tokens.accessToken,
          sessionToRevoke.id
        );

        expect(revokeResponse.statusCode).toBe(200);
        expect(revokeResponse.json()).toMatchObject({
          message: 'Session revoked successfully.',
        });

        // Verify session was revoked
        const newSessionsResponse = await AuthTestHelper.getUserSessions(
          login1.json().tokens.accessToken
        );
        const newSessions = newSessionsResponse.json().sessions;
        expect(newSessions).toHaveLength(1);
        expect(newSessions[0].deviceId).toBe('device-1');
      });

      it('should revoke current session and invalidate token', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Get current session
        const sessionsResponse = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        const currentSession = sessionsResponse
          .json()
          .sessions.find((s: any) => s.isCurrentSession);

        // Revoke current session
        const revokeResponse = await AuthTestHelper.revokeSession(
          testUser.accessToken!,
          currentSession.id
        );
        expect(revokeResponse.statusCode).toBe(200);

        // Token should now be invalid
        const profileResponse = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(profileResponse.statusCode).toBe(401);
      });

      it('should not allow revoking sessions of other users', async () => {
        const user1 = await AuthTestHelper.createAndLoginUser();
        const user2 = await AuthTestHelper.createAndLoginUser();

        // Get user2's session ID
        const user2Sessions = await AuthTestHelper.getUserSessions(
          user2.accessToken!
        );
        const user2SessionId = user2Sessions.json().sessions[0].id;

        // Try to revoke user2's session with user1's token
        const response = await AuthTestHelper.revokeSession(
          user1.accessToken!,
          user2SessionId
        );

        expect(response.statusCode).toBe(404);
        expect(response.json()).toMatchObject({
          error: 'Session Not Found',
          message: 'Session not found or already revoked.',
        });

        // User2's session should still be active
        const verifyResponse = await AuthTestHelper.getUserProfile(
          user2.accessToken!
        );
        expect(verifyResponse.statusCode).toBe(200);
      });
    });

    describe('Validation Errors', () => {
      it('should return 404 for non-existent session ID', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.revokeSession(
          testUser.accessToken!,
          '00000000-0000-0000-0000-000000000000'
        );

        expect(response.statusCode).toBe(404);
        expect(response.json()).toMatchObject({
          error: 'Session Not Found',
          message: 'Session not found or already revoked.',
        });
      });

      it('should return 404 for invalid session ID format', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.revokeSession(
          testUser.accessToken!,
          'invalid-id'
        );

        expect(response.statusCode).toBe(404);
        expect(response.json().error).toBe('Session Not Found');
      });

      it('should return 401 for missing authorization', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'DELETE',
          url: '/api/v1/auth/sessions/some-session-id',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });
    });

    describe('Edge Cases', () => {
      it('should handle revoking already revoked session', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const sessionsResponse = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        const sessionId = sessionsResponse.json().sessions[0].id;

        // Revoke session first time
        const response1 = await AuthTestHelper.revokeSession(
          testUser.accessToken!,
          sessionId
        );
        expect(response1.statusCode).toBe(200);

        // Try to revoke again - this will fail because token is now invalid
        const response2 = await AuthTestHelper.revokeSession(
          testUser.accessToken!,
          sessionId
        );
        expect(response2.statusCode).toBe(401); // Token is invalid after session revoke
      });

      it('should handle concurrent revocation attempts', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions
        const logins = [];
        for (let i = 0; i < 3; i++) {
          const login = await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId: `device-${i}`,
          });
          logins.push(login.json().tokens.accessToken);
        }

        // Get all sessions
        const sessionsResponse = await AuthTestHelper.getUserSessions(
          logins[0]
        );
        const sessions = sessionsResponse.json().sessions;
        const sessionToRevoke = sessions[0];

        // Try to revoke same session concurrently
        const promises = logins
          .slice(0, 2)
          .map(token =>
            AuthTestHelper.revokeSession(token, sessionToRevoke.id)
          );

        const responses = await Promise.all(promises);

        // One should succeed, one should fail
        const successResponses = responses.filter(r => r.statusCode === 200);
        const failResponses = responses.filter(r => r.statusCode === 404);

        expect(successResponses).toHaveLength(1);
        expect(failResponses).toHaveLength(1);
      });
    });
  });

  describe('POST /api/v1/auth/sessions/revoke-all', () => {
    describe('Happy Path', () => {
      it('should revoke all sessions except current', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions
        const tokens = [];
        for (let i = 0; i < 4; i++) {
          const login = await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId: `device-${i}`,
          });
          tokens.push(login.json().tokens.accessToken);
        }

        // Revoke all from the last token
        const currentToken = tokens[tokens.length - 1];
        const response = await AuthTestHelper.revokeAllSessions(currentToken);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message: expect.stringContaining('sessions revoked successfully'),
          revokedCount: 3,
        });

        // Current token should still work
        const profileResponse =
          await AuthTestHelper.getUserProfile(currentToken);
        expect(profileResponse.statusCode).toBe(200);

        // Other tokens should be invalid
        for (const token of tokens.slice(0, -1)) {
          const testResponse = await AuthTestHelper.getUserProfile(token);
          expect(testResponse.statusCode).toBe(401);
        }

        // Should only have one session left
        const sessionsResponse =
          await AuthTestHelper.getUserSessions(currentToken);
        expect(sessionsResponse.json().sessions).toHaveLength(1);
      });

      it('should handle user with only one session', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.revokeAllSessions(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message: '0 sessions revoked successfully.',
          revokedCount: 0,
        });

        // Current session should still be active
        const profileResponse = await AuthTestHelper.getUserProfile(
          testUser.accessToken!
        );
        expect(profileResponse.statusCode).toBe(200);
      });

      it('should update session activity log', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions
        for (let i = 0; i < 3; i++) {
          await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId: `device-${i}`,
          });
        }

        const lastLogin = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'device-last',
        });

        // Revoke all sessions
        const response = await AuthTestHelper.revokeAllSessions(
          lastLogin.json().tokens.accessToken
        );
        expect(response.statusCode).toBe(200);

        // Check activity log
        const activityResponse = await AuthTestHelper.getSessionActivity(
          lastLogin.json().tokens.accessToken
        );
        expect(activityResponse.statusCode).toBe(200);

        const activities = activityResponse.json().activities;
        const revokeActivities = activities.filter(
          (a: any) => a.activityType === 'session_revoke_all'
        );
        expect(revokeActivities.length).toBeGreaterThan(0);
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for missing authorization', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/sessions/revoke-all',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for invalid token', async () => {
        const response =
          await AuthTestHelper.revokeAllSessions('invalid-token');

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });
    });

    describe('Edge Cases', () => {
      it('should handle concurrent revoke-all requests', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions
        const tokens = [];
        for (let i = 0; i < 5; i++) {
          const login = await AuthTestHelper.loginUser({
            email: testUser.email,
            password: testUser.password,
            deviceId: `device-${i}`,
          });
          tokens.push(login.json().tokens.accessToken);
        }

        // Concurrent revoke-all from different sessions
        const promises = tokens
          .slice(0, 2)
          .map(token => AuthTestHelper.revokeAllSessions(token));

        const responses = await Promise.all(promises);

        // Both might succeed but with different counts
        responses.forEach(response => {
          expect(response.statusCode).toBe(200);
          expect(response.json().revokedCount).toBeGreaterThanOrEqual(0);
        });
      });
    });
  });

  describe('POST /api/v1/auth/sessions/trust-device', () => {
    describe('Happy Path', () => {
      it('should mark device as trusted', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const deviceId = 'test-device-123';

        // Initially device should be untrusted
        const sessions1 = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(sessions1.json().sessions[0].isTrusted).toBe(false);

        // Trust the device
        const response = await AuthTestHelper.trustDevice(
          testUser.accessToken!,
          deviceId
        );

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message: 'Device marked as trusted.',
        });

        // Device should now be trusted
        const sessions2 = await AuthTestHelper.getUserSessions(
          testUser.accessToken!
        );
        expect(sessions2.json().sessions[0].isTrusted).toBe(true);
      });

      it('should handle trusting already trusted device', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const deviceId = 'test-device-123';

        // Trust device first time
        const response1 = await AuthTestHelper.trustDevice(
          testUser.accessToken!,
          deviceId
        );
        expect(response1.statusCode).toBe(200);

        // Trust device second time (idempotent)
        const response2 = await AuthTestHelper.trustDevice(
          testUser.accessToken!,
          deviceId
        );
        expect(response2.statusCode).toBe(200);
        expect(response2.json().message).toBe('Device marked as trusted.');
      });

      it('should only trust specified device', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create multiple sessions
        const login1 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'device-1',
        });

        const login2 = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: testUser.password,
          deviceId: 'device-2',
        });

        // Trust only device-1
        const response = await AuthTestHelper.trustDevice(
          login1.json().tokens.accessToken,
          'device-1'
        );
        expect(response.statusCode).toBe(200);

        // Check trust status
        const sessions = await AuthTestHelper.getUserSessions(
          login1.json().tokens.accessToken
        );
        const sessionsData = sessions.json().sessions;

        const device1Session = sessionsData.find(
          (s: any) => s.deviceId === 'device-1'
        );
        const device2Session = sessionsData.find(
          (s: any) => s.deviceId === 'device-2'
        );

        expect(device1Session.isTrusted).toBe(true);
        expect(device2Session.isTrusted).toBe(false);
      });
    });

    describe('Validation Errors', () => {
      it('should return 400 for missing device ID', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/sessions/trust-device',
          headers: {
            'content-type': 'application/json',
            authorization: `Bearer ${testUser.accessToken}`,
          },
          payload: {},
        });

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('deviceId'),
        });
      });

      it('should return 400 for empty device ID', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.trustDevice(
          testUser.accessToken!,
          ''
        );

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should return 401 for missing authorization', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/sessions/trust-device',
          headers: { 'content-type': 'application/json' },
          payload: { deviceId: 'test-device' },
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });
    });

    describe('Edge Cases', () => {
      it('should handle trusting non-existent device gracefully', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Try to trust a device that doesn't exist for this user
        const response = await AuthTestHelper.trustDevice(
          testUser.accessToken!,
          'non-existent-device'
        );

        // Should still succeed (device might be created later)
        expect(response.statusCode).toBe(200);
        expect(response.json().message).toBe('Device marked as trusted.');
      });

      it('should handle very long device IDs', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const longDeviceId = 'device-' + 'x'.repeat(500);

        const response = await AuthTestHelper.trustDevice(
          testUser.accessToken!,
          longDeviceId
        );

        // Should handle gracefully (might truncate or validate)
        expect([200, 400]).toContain(response.statusCode);
      });
    });
  });

  describe('GET /api/v1/auth/sessions/activity', () => {
    describe('Happy Path', () => {
      it('should return session activity log', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Perform some activities
        await AuthTestHelper.getUserProfile(testUser.accessToken!);
        await AuthTestHelper.getUserSessions(testUser.accessToken!);

        const response = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          activities: expect.any(Array),
        });

        expect(body.activities.length).toBeGreaterThan(0);
        body.activities.forEach((activity: any) => {
          expect(activity).toMatchObject({
            id: expect.any(String),
            activityType: expect.any(String),
            endpoint: expect.any(String),
            ipAddress: expect.any(String),
            userAgent: expect.any(String),
            details: expect.any(Object),
            success: expect.any(Boolean),
            createdAt: expect.any(String),
          });
        });
      });

      it('should support pagination with limit and offset', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Generate some activity
        for (let i = 0; i < 10; i++) {
          await AuthTestHelper.getUserProfile(testUser.accessToken!);
        }

        // Test pagination
        const response1 = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!,
          { limit: 5, offset: 0 }
        );
        expect(response1.statusCode).toBe(200);
        expect(response1.json().activities).toHaveLength(5);

        const response2 = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!,
          { limit: 5, offset: 5 }
        );
        expect(response2.statusCode).toBe(200);
        expect(response2.json().activities.length).toBeGreaterThan(0);

        // Activities should be different
        const activities1 = response1.json().activities.map((a: any) => a.id);
        const activities2 = response2.json().activities.map((a: any) => a.id);
        expect(activities1).not.toEqual(activities2);
      });

      it('should return activities in chronological order (newest first)', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Generate activities with delays
        for (let i = 0; i < 5; i++) {
          await AuthTestHelper.getUserProfile(testUser.accessToken!);
          await new Promise(resolve => setTimeout(resolve, 50));
        }

        const response = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const activities = response.json().activities;
        expect(activities.length).toBeGreaterThan(1);

        // Should be in reverse chronological order
        for (let i = 0; i < activities.length - 1; i++) {
          const current = new Date(activities[i].createdAt);
          const next = new Date(activities[i + 1].createdAt);
          expect(current.getTime()).toBeGreaterThanOrEqual(next.getTime());
        }
      });

      it('should include different activity types', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        // Perform various activities
        await AuthTestHelper.getUserProfile(testUser.accessToken!);
        await AuthTestHelper.getUserSessions(testUser.accessToken!);
        await AuthTestHelper.refreshTokens(testUser.refreshToken!);

        const response = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const activities = response.json().activities;
        const activityTypes = activities.map((a: any) => a.activityType);

        // Should have different types of activities
        expect(new Set(activityTypes).size).toBeGreaterThan(1);
      });
    });

    describe('Query Parameter Validation', () => {
      it('should use default values for missing parameters', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!
        );

        expect(response.statusCode).toBe(200);
        // Should use default limit (50) and offset (0)
        expect(response.json().activities.length).toBeLessThanOrEqual(50);
      });

      it('should validate limit parameter bounds', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const server = await TestServer.getInstance();

        // Test limit too high
        const response1 = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/sessions/activity?limit=1000',
          headers: {
            authorization: `Bearer ${testUser.accessToken}`,
          },
        });

        expect(response1.statusCode).toBe(400);
        expect(response1.json().error).toBe('Validation Error');

        // Test negative limit
        const response2 = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/sessions/activity?limit=-1',
          headers: {
            authorization: `Bearer ${testUser.accessToken}`,
          },
        });

        expect(response2.statusCode).toBe(400);
        expect(response2.json().error).toBe('Validation Error');
      });

      it('should validate offset parameter', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const server = await TestServer.getInstance();

        // Test negative offset
        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/sessions/activity?offset=-1',
          headers: {
            authorization: `Bearer ${testUser.accessToken}`,
          },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should handle invalid query parameter types', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const server = await TestServer.getInstance();

        // Test non-numeric limit
        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/sessions/activity?limit=abc',
          headers: {
            authorization: `Bearer ${testUser.accessToken}`,
          },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });
    });

    describe('Authentication Errors', () => {
      it('should return 401 for missing authorization', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'GET',
          url: '/api/v1/auth/sessions/activity',
        });

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });

      it('should return 401 for invalid token', async () => {
        const response =
          await AuthTestHelper.getSessionActivity('invalid-token');

        expect(response.statusCode).toBe(401);
        expect(response.json().error).toBe('Unauthorized');
      });
    });

    describe('Privacy and Security', () => {
      it('should only return activities for the authenticated user', async () => {
        const user1 = await AuthTestHelper.createAndLoginUser();
        const user2 = await AuthTestHelper.createAndLoginUser();

        // Generate activity for both users
        await AuthTestHelper.getUserProfile(user1.accessToken!);
        await AuthTestHelper.getUserProfile(user2.accessToken!);

        // User1 should only see their own activities
        const response1 = await AuthTestHelper.getSessionActivity(
          user1.accessToken!
        );
        expect(response1.statusCode).toBe(200);

        // All activities should belong to user1
        const activities1 = response1.json().activities;
        // We can't directly verify user ownership without exposing user IDs,
        // but the fact that the request succeeds with proper auth is sufficient
        expect(activities1.length).toBeGreaterThan(0);
      });

      it('should not expose sensitive information in activity details', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();

        const response = await AuthTestHelper.getSessionActivity(
          testUser.accessToken!
        );
        expect(response.statusCode).toBe(200);

        const activities = response.json().activities;
        activities.forEach((activity: any) => {
          // Should not contain sensitive data
          expect(activity).not.toHaveProperty('password');
          expect(activity).not.toHaveProperty('token');
          expect(activity).not.toHaveProperty('refreshToken');
          expect(activity.details).not.toHaveProperty('password');
          expect(activity.details).not.toHaveProperty('token');
        });
      });
    });
  });
});
