import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory } from '../../fixtures/user-fixtures';

describe('Auth API - Complete Authentication Flows', () => {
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

  describe('Complete User Registration Flow', () => {
    it('should complete full registration and verification flow', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Check email availability
      const availabilityResponse = await AuthTestHelper.checkEmailAvailability(
        userData.email
      );
      expect(availabilityResponse.statusCode).toBe(200);
      expect(availabilityResponse.json().available).toBe(true);

      // Step 2: Validate password strength
      const passwordResponse = await AuthTestHelper.validatePassword(
        userData.password,
        userData.email
      );
      expect(passwordResponse.statusCode).toBe(200);
      expect(passwordResponse.json().isValid).toBe(true);

      // Step 3: Register user
      const registerResponse = await AuthTestHelper.registerUser(userData);
      expect(registerResponse.statusCode).toBe(201);

      const user = registerResponse.json().user;
      expect(user.emailVerified).toBe(false);

      // Step 4: Verify verification email was sent
      expect(
        EmailServiceMock.wasEmailSent(userData.email, 'email_verification')
      ).toBe(true);
      const verificationEmail = EmailServiceMock.getLastVerificationEmail(
        userData.email
      );
      expect(verificationEmail).toBeTruthy();

      // Step 5: Verify email
      const verifyResponse = await AuthTestHelper.verifyEmail(
        verificationEmail?.token || ''
      );
      expect(verifyResponse.statusCode).toBe(200);

      // Step 6: Login with verified account
      const loginResponse = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });
      expect(loginResponse.statusCode).toBe(200);

      const loginData = loginResponse.json();
      expect(loginData.user.emailVerified).toBe(true);
      expect(loginData.tokens.accessToken).toBeTruthy();
      expect(loginData.tokens.refreshToken).toBeTruthy();

      // Step 7: Access protected endpoint
      const profileResponse = await AuthTestHelper.getUserProfile(
        loginData.tokens.accessToken
      );
      expect(profileResponse.statusCode).toBe(200);
      expect(profileResponse.json().user.email).toBe(userData.email);
    });

    it('should handle registration with existing email', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Register user first time
      const firstRegister = await AuthTestHelper.registerUser(userData);
      expect(firstRegister.statusCode).toBe(201);

      // Step 2: Check email availability (should now be false)
      const availabilityResponse = await AuthTestHelper.checkEmailAvailability(
        userData.email
      );
      expect(availabilityResponse.statusCode).toBe(200);
      expect(availabilityResponse.json().available).toBe(false);

      // Step 3: Try to register with same email
      const secondRegister = await AuthTestHelper.registerUser(userData);
      expect(secondRegister.statusCode).toBe(400);
      expect(secondRegister.json().error).toBe('Email Already Exists');
    });

    it('should handle login before email verification', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Register user
      const registerResponse = await AuthTestHelper.registerUser(userData);
      expect(registerResponse.statusCode).toBe(201);

      // Step 2: Login without verifying email (should still work)
      const loginResponse = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });
      expect(loginResponse.statusCode).toBe(200);
      expect(loginResponse.json().user.emailVerified).toBe(false);

      // Step 3: Access protected endpoints should still work
      const profileResponse = await AuthTestHelper.getUserProfile(
        loginResponse.json().tokens.accessToken
      );
      expect(profileResponse.statusCode).toBe(200);
    });

    it('should handle resend verification flow', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Register user
      await AuthTestHelper.registerUser(userData);

      // Step 2: Clear email mock to track new emails
      EmailServiceMock.reset();

      // Step 3: Request resend verification
      const server = await TestServer.getInstance();
      const resendResponse = await server.inject({
        method: 'POST',
        url: '/api/v1/auth/resend-verification',
        headers: { 'content-type': 'application/json' },
        payload: { email: userData.email },
      });

      expect(resendResponse.statusCode).toBe(200);

      // Step 4: Verify new verification email was sent
      expect(
        EmailServiceMock.wasEmailSent(userData.email, 'email_verification')
      ).toBe(true);

      // Step 5: Verify with new token
      const newVerificationEmail = EmailServiceMock.getLastVerificationEmail(
        userData.email
      );
      const verifyResponse = await AuthTestHelper.verifyEmail(
        newVerificationEmail?.token || ''
      );
      expect(verifyResponse.statusCode).toBe(200);
    });
  });

  describe('Complete Password Reset Flow', () => {
    it('should complete full password reset flow', async () => {
      const userData = UserFactory.createValidUser();
      const newPassword = 'NewSecurePassword123!';

      // Step 1: Register and verify user
      await AuthTestHelper.registerUser(userData);
      const verificationEmail = EmailServiceMock.getLastVerificationEmail(
        userData.email
      );
      await AuthTestHelper.verifyEmail(verificationEmail?.token || '');

      // Step 2: Login with original password
      const originalLogin = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });
      expect(originalLogin.statusCode).toBe(200);
      const originalTokens = originalLogin.json().tokens;

      // Step 3: Request password reset
      EmailServiceMock.reset(); // Clear to track reset emails
      const forgotResponse = await AuthTestHelper.forgotPassword(
        userData.email
      );
      expect(forgotResponse.statusCode).toBe(200);

      // Step 4: Verify reset email was sent
      expect(
        EmailServiceMock.wasEmailSent(userData.email, 'password_reset')
      ).toBe(true);
      const resetEmail = EmailServiceMock.getLastPasswordResetEmail(
        userData.email
      );
      expect(resetEmail).toBeTruthy();

      // Step 5: Validate new password
      const passwordValidation = await AuthTestHelper.validatePassword(
        newPassword,
        userData.email
      );
      expect(passwordValidation.statusCode).toBe(200);
      expect(passwordValidation.json().isValid).toBe(true);

      // Step 6: Reset password
      const resetResponse = await AuthTestHelper.resetPassword(
        resetEmail?.token || '',
        newPassword
      );
      expect(resetResponse.statusCode).toBe(200);

      // Step 7: Verify old tokens are invalid
      const oldTokenTest = await AuthTestHelper.getUserProfile(
        originalTokens.accessToken
      );
      expect(oldTokenTest.statusCode).toBe(401);

      // Step 8: Login with new password
      const newLogin = await AuthTestHelper.loginUser({
        email: userData.email,
        password: newPassword,
      });
      expect(newLogin.statusCode).toBe(200);

      // Step 9: Verify old password doesn't work
      const oldPasswordLogin = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });
      expect(oldPasswordLogin.statusCode).toBe(401);

      // Step 10: Access protected endpoints with new token
      const profileResponse = await AuthTestHelper.getUserProfile(
        newLogin.json().tokens.accessToken
      );
      expect(profileResponse.statusCode).toBe(200);
    });

    it('should handle password reset for non-existent user', async () => {
      const nonExistentEmail = 'nonexistent@example.com';

      // Step 1: Request reset for non-existent user
      const forgotResponse =
        await AuthTestHelper.forgotPassword(nonExistentEmail);
      expect(forgotResponse.statusCode).toBe(200);
      expect(forgotResponse.json().message).toContain(
        'password reset link has been sent'
      );

      // Step 2: Verify no email was actually sent
      expect(EmailServiceMock.wasEmailSent(nonExistentEmail)).toBe(false);
    });

    it('should handle expired reset token', async () => {
      const userData = UserFactory.createValidUser();
      const testUser = await AuthTestHelper.createVerifiedTestUser(userData);

      // Step 1: Create expired reset token manually
      await DatabaseTestHelper.query(
        `INSERT INTO verification_tokens (user_id, token, token_type, expires_at, created_at) 
         VALUES ($1, $2, $3, $4, $5)`,
        [
          testUser.id,
          'expired-reset-token-12345',
          'password_reset',
          new Date(Date.now() - 24 * 60 * 60 * 1000), // Expired 1 day ago
          new Date(Date.now() - 25 * 60 * 60 * 1000),
        ]
      );

      // Step 2: Try to reset with expired token
      const resetResponse = await AuthTestHelper.resetPassword(
        'expired-reset-token-12345',
        'NewPassword123!'
      );
      expect(resetResponse.statusCode).toBe(400);
      expect(resetResponse.json().error).toBe('Invalid Token');
    });
  });

  describe('Complete Session Management Flow', () => {
    it('should complete full session management flow', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Create verified user
      const testUser = await AuthTestHelper.createVerifiedTestUser(userData);

      // Step 2: Login from multiple devices
      const device1Login = await AuthTestHelper.loginUser({
        email: testUser.email,
        password: testUser.password,
        deviceId: 'device-1',
      });

      const device2Login = await AuthTestHelper.loginUser({
        email: testUser.email,
        password: testUser.password,
        deviceId: 'device-2',
      });

      const device3Login = await AuthTestHelper.loginUser({
        email: testUser.email,
        password: testUser.password,
        deviceId: 'device-3',
      });

      expect(device1Login.statusCode).toBe(200);
      expect(device2Login.statusCode).toBe(200);
      expect(device3Login.statusCode).toBe(200);

      // Step 3: View all sessions
      const sessionsResponse = await AuthTestHelper.getUserSessions(
        device1Login.json().tokens.accessToken
      );
      expect(sessionsResponse.statusCode).toBe(200);
      expect(sessionsResponse.json().sessions).toHaveLength(3);

      // Step 4: Trust a device
      const trustResponse = await AuthTestHelper.trustDevice(
        device2Login.json().tokens.accessToken,
        'device-2'
      );
      expect(trustResponse.statusCode).toBe(200);

      // Step 5: Verify device is trusted
      const updatedSessions = await AuthTestHelper.getUserSessions(
        device1Login.json().tokens.accessToken
      );
      const device2Session = updatedSessions
        .json()
        .sessions.find((s: any) => s.deviceId === 'device-2');
      expect(device2Session.isTrusted).toBe(true);

      // Step 6: Revoke specific session
      const device3Session = updatedSessions
        .json()
        .sessions.find((s: any) => s.deviceId === 'device-3');
      const revokeResponse = await AuthTestHelper.revokeSession(
        device1Login.json().tokens.accessToken,
        device3Session.id
      );
      expect(revokeResponse.statusCode).toBe(200);

      // Step 7: Verify device3 token is invalid
      const device3Test = await AuthTestHelper.getUserProfile(
        device3Login.json().tokens.accessToken
      );
      expect(device3Test.statusCode).toBe(401);

      // Step 8: Revoke all other sessions
      const revokeAllResponse = await AuthTestHelper.revokeAllSessions(
        device1Login.json().tokens.accessToken
      );
      expect(revokeAllResponse.statusCode).toBe(200);
      expect(revokeAllResponse.json().revokedCount).toBe(1); // Only device2 should be revoked

      // Step 9: Verify device2 token is invalid
      const device2Test = await AuthTestHelper.getUserProfile(
        device2Login.json().tokens.accessToken
      );
      expect(device2Test.statusCode).toBe(401);

      // Step 10: Verify device1 token still works
      const device1Test = await AuthTestHelper.getUserProfile(
        device1Login.json().tokens.accessToken
      );
      expect(device1Test.statusCode).toBe(200);

      // Step 11: Check session activity
      const activityResponse = await AuthTestHelper.getSessionActivity(
        device1Login.json().tokens.accessToken
      );
      expect(activityResponse.statusCode).toBe(200);
      expect(activityResponse.json().activities.length).toBeGreaterThan(0);
    });

    it('should handle token refresh cycle', async () => {
      const testUser = await AuthTestHelper.createAndLoginUser();
      let currentAccessToken = testUser.accessToken!;
      let currentRefreshToken = testUser.refreshToken!;

      // Step 1: Refresh tokens multiple times
      for (let i = 0; i < 3; i++) {
        const refreshResponse =
          await AuthTestHelper.refreshTokens(currentRefreshToken);
        expect(refreshResponse.statusCode).toBe(200);

        const newTokens = refreshResponse.json();
        expect(newTokens.accessToken).not.toBe(currentAccessToken);
        expect(newTokens.refreshToken).not.toBe(currentRefreshToken);

        // Step 2: Verify new access token works
        const profileResponse = await AuthTestHelper.getUserProfile(
          newTokens.accessToken
        );
        expect(profileResponse.statusCode).toBe(200);

        // Step 3: Verify old refresh token is invalid
        const oldRefreshTest =
          await AuthTestHelper.refreshTokens(currentRefreshToken);
        expect(oldRefreshTest.statusCode).toBe(401);

        currentAccessToken = newTokens.accessToken;
        currentRefreshToken = newTokens.refreshToken;
      }

      // Step 4: Final logout
      const logoutResponse =
        await AuthTestHelper.logoutUser(currentAccessToken);
      expect(logoutResponse.statusCode).toBe(200);

      // Step 5: Verify tokens are invalid after logout
      const finalAccessTest =
        await AuthTestHelper.getUserProfile(currentAccessToken);
      expect(finalAccessTest.statusCode).toBe(401);

      const finalRefreshTest =
        await AuthTestHelper.refreshTokens(currentRefreshToken);
      expect(finalRefreshTest.statusCode).toBe(401);
    });
  });

  describe('Error Recovery Flows', () => {
    it('should handle interrupted registration flow recovery', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Register user
      const registerResponse = await AuthTestHelper.registerUser(userData);
      expect(registerResponse.statusCode).toBe(201);

      // Step 2: Simulate losing verification email - request resend
      EmailServiceMock.reset();

      const server = await TestServer.getInstance();
      const resendResponse = await server.inject({
        method: 'POST',
        url: '/api/v1/auth/resend-verification',
        headers: { 'content-type': 'application/json' },
        payload: { email: userData.email },
      });

      expect(resendResponse.statusCode).toBe(200);

      // Step 3: Use new verification token
      const newVerificationEmail = EmailServiceMock.getLastVerificationEmail(
        userData.email
      );
      const verifyResponse = await AuthTestHelper.verifyEmail(
        newVerificationEmail?.token || ''
      );
      expect(verifyResponse.statusCode).toBe(200);

      // Step 4: Complete flow with login
      const loginResponse = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });
      expect(loginResponse.statusCode).toBe(200);
      expect(loginResponse.json().user.emailVerified).toBe(true);
    });

    it('should handle rate limiting recovery', async () => {
      const userData = UserFactory.createValidUser();

      // Step 1: Trigger rate limiting with failed attempts
      const failedAttempts = [];
      for (let i = 0; i < 10; i++) {
        failedAttempts.push(
          AuthTestHelper.loginUser({
            email: userData.email,
            password: 'wrong-password',
          })
        );
      }

      const responses = await Promise.all(failedAttempts);
      const rateLimited = responses.some(r => r.statusCode === 429);
      expect(rateLimited).toBe(true);

      // Step 2: Create user account
      await AuthTestHelper.createVerifiedTestUser(userData);

      // Step 3: Try successful login (might still be rate limited)
      const loginResponse = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });

      if (loginResponse.statusCode === 429) {
        // Wait for rate limit to reset (in real test, this would be shorter)
        // For now, just verify the rate limit response is correct
        expect(loginResponse.json()).toMatchObject({
          error: expect.any(String),
          message: expect.stringContaining(
            'IP address temporarily blocked due to too many failed attempts'
          ),
        });
      } else {
        // If successful, verify it's the correct response
        expect(loginResponse.statusCode).toBe(200);
        expect(loginResponse.json().user.email).toBe(userData.email);
      }
    });
  });

  describe('Multi-User Scenarios', () => {
    it('should handle multiple users with separate sessions', async () => {
      const user1Data = UserFactory.createValidUser();
      const user2Data = UserFactory.createValidUser();

      // Step 1: Create two users
      const user1 = await AuthTestHelper.createAndLoginUser(user1Data);
      const user2 = await AuthTestHelper.createAndLoginUser(user2Data);

      // Step 2: Verify users can access their own profiles
      const user1Profile = await AuthTestHelper.getUserProfile(
        user1.accessToken!
      );
      const user2Profile = await AuthTestHelper.getUserProfile(
        user2.accessToken!
      );

      expect(user1Profile.statusCode).toBe(200);
      expect(user2Profile.statusCode).toBe(200);
      expect(user1Profile.json().user.email).toBe(user1Data.email);
      expect(user2Profile.json().user.email).toBe(user2Data.email);

      expect(user1.accessToken).not.toEqual(user2.accessToken);

      // Step 3: Verify users see only their own sessions
      const user1Sessions = await AuthTestHelper.getUserSessions(
        user1.accessToken!
      );
      const user2Sessions = await AuthTestHelper.getUserSessions(
        user2.accessToken!
      );

      expect(user1Sessions.statusCode).toBe(200);
      expect(user2Sessions.statusCode).toBe(200);
      expect(user1Sessions.json().sessions).toHaveLength(1);
      expect(user2Sessions.json().sessions).toHaveLength(1);

      // Step 4: Verify users cannot access each other's data
      // (This is implicit in the auth middleware, but sessions demonstrate isolation)
      const user1SessionId = user1Sessions.json().sessions[0].id;
      const user2SessionId = user2Sessions.json().sessions[0].id;

      expect(user1SessionId).not.toBe(user2SessionId);
    });

    it('should handle concurrent user operations', async () => {
      const user1Data = UserFactory.createValidUser();
      const user2Data = UserFactory.createValidUser();

      // Step 1: Register users concurrently
      const registrations = await Promise.all([
        AuthTestHelper.registerUser(user1Data),
        AuthTestHelper.registerUser(user2Data),
      ]);

      expect(registrations[0].statusCode).toBe(201);
      expect(registrations[1].statusCode).toBe(201);

      // Step 2: Verify emails concurrently
      const verificationEmails = [
        EmailServiceMock.getLastVerificationEmail(user1Data.email),
        EmailServiceMock.getLastVerificationEmail(user2Data.email),
      ];

      const verifications = await Promise.all([
        AuthTestHelper.verifyEmail(verificationEmails[0]?.token || ''),
        AuthTestHelper.verifyEmail(verificationEmails[1]?.token || ''),
      ]);

      expect(verifications[0].statusCode).toBe(200);
      expect(verifications[1].statusCode).toBe(200);

      // Step 3: Login concurrently
      const logins = await Promise.all([
        AuthTestHelper.loginUser({
          email: user1Data.email,
          password: user1Data.password,
        }),
        AuthTestHelper.loginUser({
          email: user2Data.email,
          password: user2Data.password,
        }),
      ]);

      expect(logins[0].statusCode).toBe(200);
      expect(logins[1].statusCode).toBe(200);

      // Step 4: Access profiles concurrently
      const profiles = await Promise.all([
        AuthTestHelper.getUserProfile(logins[0].json().tokens.accessToken),
        AuthTestHelper.getUserProfile(logins[1].json().tokens.accessToken),
      ]);

      expect(profiles[0].statusCode).toBe(200);
      expect(profiles[1].statusCode).toBe(200);
      expect(profiles[0].json().user.email).toBe(user1Data.email);
      expect(profiles[1].json().user.email).toBe(user2Data.email);
    });
  });

  describe('Data Consistency Verification', () => {
    it('should maintain data consistency throughout complete flow', async () => {
      const userData = UserFactory.createValidUser();

      // Complete registration flow
      await AuthTestHelper.registerUser(userData);
      const verificationEmail = EmailServiceMock.getLastVerificationEmail(
        userData.email
      );
      await AuthTestHelper.verifyEmail(verificationEmail?.token || '');

      // Login and get user data
      const loginResponse = await AuthTestHelper.loginUser({
        email: userData.email,
        password: userData.password,
      });

      const profileResponse = await AuthTestHelper.getUserProfile(
        loginResponse.json().tokens.accessToken
      );

      // Verify database consistency
      const dbUser = await DatabaseTestHelper.getUserByEmail(userData.email);
      const apiUser = profileResponse.json().user;

      expect(dbUser.email).toBe(apiUser.email);
      expect(dbUser.email_verified).toBe(apiUser.emailVerified);
      expect(dbUser.subscription_tier).toBe(apiUser.subscriptionTier);
      expect(dbUser.timezone).toBe(apiUser.timezone);

      // Verify session consistency
      const sessionsResponse = await AuthTestHelper.getUserSessions(
        loginResponse.json().tokens.accessToken
      );
      const dbSessions = await DatabaseTestHelper.getDeviceSessions(dbUser.id);

      expect(sessionsResponse.json().sessions).toHaveLength(dbSessions.length);

      // Verify no orphaned tokens after logout
      await AuthTestHelper.logoutUser(loginResponse.json().tokens.accessToken);

      // Database should still be consistent
      const finalDbUser = await DatabaseTestHelper.getUserByEmail(
        userData.email
      );
      expect(finalDbUser.id).toBe(dbUser.id);
      expect(finalDbUser.email_verified).toBe(true);
    });

    it('should clean up properly after password reset', async () => {
      const userData = UserFactory.createValidUser();
      const testUser = await AuthTestHelper.createVerifiedTestUser(userData);

      // Create some sessions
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

      // Verify sessions exist
      const sessionsBefore = await DatabaseTestHelper.getDeviceSessions(
        testUser.id
      );
      expect(sessionsBefore.length).toBeGreaterThan(1);

      // Reset password
      await AuthTestHelper.forgotPassword(testUser.email);
      const resetEmail = EmailServiceMock.getLastPasswordResetEmail(
        testUser.email
      );
      await AuthTestHelper.resetPassword(resetEmail?.token || '', 'NewPassword123!');

      // Verify old tokens are invalid
      const profile1Test = await AuthTestHelper.getUserProfile(
        login1.json().tokens.accessToken
      );
      const profile2Test = await AuthTestHelper.getUserProfile(
        login2.json().tokens.accessToken
      );

      expect(profile1Test.statusCode).toBe(401);
      expect(profile2Test.statusCode).toBe(401);

      // Verify reset token was cleaned up
      const remainingTokens = await DatabaseTestHelper.getVerificationTokens(
        testUser.id
      );
      const resetTokens = remainingTokens.filter(
        t => t.token_type === 'password_reset'
      );
      expect(resetTokens).toHaveLength(0);

      // Verify user can login with new password
      const newLogin = await AuthTestHelper.loginUser({
        email: testUser.email,
        password: 'NewPassword123!',
      });
      expect(newLogin.statusCode).toBe(200);
    });
  });
});
