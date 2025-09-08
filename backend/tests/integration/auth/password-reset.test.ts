import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory, PasswordTestCases } from '../../fixtures/user-fixtures';

describe('Auth API - Password Reset', () => {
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

  describe('POST /api/v1/auth/forgot-password', () => {
    describe('Happy Path', () => {
      it('should send password reset email for existing user', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.forgotPassword(testUser.email);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message:
            'If an account with that email exists, a password reset link has been sent.',
        });

        // Verify reset email was sent
        expect(
          EmailServiceMock.wasEmailSent(testUser.email, 'password_reset')
        ).toBe(true);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );
        expect(sentEmail).toBeTruthy();
        expect(sentEmail!.token).toBeTruthy();
      });

      it('should create password reset token in database', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.forgotPassword(testUser.email);
        expect(response.statusCode).toBe(200);

        // Verify token was created in database
        const tokens = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        const resetTokens = tokens.filter(
          t => t.token_type === 'password_reset'
        );
        expect(resetTokens).toHaveLength(1);
        expect(resetTokens[0]).toMatchObject({
          user_id: testUser.id,
          token_type: 'password_reset',
          expires_at: expect.any(Date),
        });
      });

      it('should not reveal if user exists (security)', async () => {
        // Request reset for non-existent user
        const response = await AuthTestHelper.forgotPassword(
          'nonexistent@example.com'
        );

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message:
            'If an account with that email exists, a password reset link has been sent.',
        });

        // No email should be sent
        expect(EmailServiceMock.wasEmailSent('nonexistent@example.com')).toBe(
          false
        );
      });

      it('should handle multiple reset requests for same user', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Send multiple reset requests
        const response1 = await AuthTestHelper.forgotPassword(testUser.email);
        const response2 = await AuthTestHelper.forgotPassword(testUser.email);

        expect(response1.statusCode).toBe(200);
        expect(response2.statusCode).toBe(200);

        // Should have multiple reset tokens
        const tokens = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        const resetTokens = tokens.filter(
          t => t.token_type === 'password_reset'
        );
        expect(resetTokens.length).toBeGreaterThanOrEqual(1);

        // Multiple emails should be sent
        expect(
          EmailServiceMock.getEmailCountToAddress(testUser.email)
        ).toBeGreaterThanOrEqual(2);
      });

      it('should handle email sending failure gracefully', async () => {
        EmailServiceMock.simulateFailure(true);
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        const response = await AuthTestHelper.forgotPassword(testUser.email);

        expect(response.statusCode).toBe(200);
        expect(response.json().message).toContain(
          'password reset link has been sent'
        );

        // Token should still be created even if email fails
        const tokens = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        const resetTokens = tokens.filter(
          t => t.token_type === 'password_reset'
        );
        expect(resetTokens).toHaveLength(1);
      });
    });

    describe('Validation Errors', () => {
      it('should return 400 for missing email', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/forgot-password',
          headers: { 'content-type': 'application/json' },
          payload: {},
        });

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('email'),
        });
      });

      it('should return 400 for invalid email format', async () => {
        const response = await AuthTestHelper.forgotPassword('invalid-email');

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('email'),
        });
      });

      it('should handle malformed request body', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/forgot-password',
          headers: { 'content-type': 'application/json' },
          payload: '{"email":}', // Invalid JSON
        });

        expect(response.statusCode).toBe(400);
      });
    });

    describe('Rate Limiting', () => {
      it('should apply rate limiting to password reset requests', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Send many reset requests quickly
        const promises = Array(10)
          .fill(null)
          .map(() => AuthTestHelper.forgotPassword(testUser.email));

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

      it('should rate limit by IP address', async () => {
        const user1 = await AuthTestHelper.createVerifiedTestUser();
        const user2 = await AuthTestHelper.createVerifiedTestUser();

        // Multiple requests for different users from same IP
        const requests = [];
        for (let i = 0; i < 8; i++) {
          requests.push(
            AuthTestHelper.forgotPassword(
              i % 2 === 0 ? user1.email : user2.email
            )
          );
        }

        const responses = await Promise.all(requests);
        const rateLimited = responses.some(r => r.statusCode === 429);
        expect(rateLimited).toBe(true);
      });
    });

    describe('Security', () => {
      it('should use constant response time regardless of user existence', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const existingEmails = [testUser.email];
        const nonExistingEmails = [
          'nonexistent1@example.com',
          'nonexistent2@example.com',
        ];

        // Time existing user requests
        const existingTimes: number[] = [];
        for (const email of existingEmails) {
          const start = Date.now();
          await AuthTestHelper.forgotPassword(email);
          const end = Date.now();
          existingTimes.push(end - start);
        }

        // Time non-existing user requests
        const nonExistingTimes: number[] = [];
        for (const email of nonExistingEmails) {
          const start = Date.now();
          await AuthTestHelper.forgotPassword(email);
          const end = Date.now();
          nonExistingTimes.push(end - start);
        }

        // Average times should be similar
        const avgExistingTime =
          existingTimes.reduce((a, b) => a + b, 0) / existingTimes.length;
        const avgNonExistingTime =
          nonExistingTimes.reduce((a, b) => a + b, 0) / nonExistingTimes.length;

        const timeDifference = Math.abs(avgExistingTime - avgNonExistingTime);
        expect(timeDifference).toBeLessThan(100); // Allow 100ms variance
      });
    });
  });

  describe('POST /api/v1/auth/reset-password', () => {
    describe('Happy Path', () => {
      it('should reset password with valid token', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Request password reset
        await AuthTestHelper.forgotPassword(testUser.email);

        // Get reset token from email
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );
        expect(sentEmail).toBeTruthy();

        const newPassword = 'NewSecurePassword123!';
        const response = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          newPassword
        );

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message:
            'Password reset successful. Please log in with your new password.',
        });

        // Verify user can login with new password
        const loginResponse = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: newPassword,
        });
        expect(loginResponse.statusCode).toBe(200);
      });

      it('should invalidate old password after reset', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const oldPassword = testUser.password;

        // Reset password
        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );

        const newPassword = 'NewSecurePassword123!';
        const resetResponse = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          newPassword
        );
        expect(resetResponse.statusCode).toBe(200);

        // Old password should not work
        const loginResponse = await AuthTestHelper.loginUser({
          email: testUser.email,
          password: oldPassword,
        });
        expect(loginResponse.statusCode).toBe(401);
      });

      it('should delete reset token after successful use', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );

        // Check token exists before reset
        const tokensBefore = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        const resetTokensBefore = tokensBefore.filter(
          t => t.token_type === 'password_reset'
        );
        expect(resetTokensBefore.length).toBeGreaterThan(0);

        const response = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          'NewPassword123!'
        );
        expect(response.statusCode).toBe(200);

        // Token should be deleted after use
        const tokensAfter = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        const resetTokensAfter = tokensAfter.filter(
          t => t.token_type === 'password_reset'
        );
        expect(resetTokensAfter).toHaveLength(0);
      });

      it('should revoke all user tokens after password reset', async () => {
        const testUser = await AuthTestHelper.createAndLoginUser();
        const oldAccessToken = testUser.accessToken!;

        // Reset password
        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );

        const response = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          'NewPassword123!'
        );
        expect(response.statusCode).toBe(200);

        // Old access token should no longer work
        const profileResponse =
          await AuthTestHelper.getUserProfile(oldAccessToken);
        expect(profileResponse.statusCode).toBe(401);
      });
    });

    describe('Validation Errors', () => {
      it('should return 400 for missing token', async () => {
        const response = await AuthTestHelper.resetPassword(
          '',
          'NewPassword123!'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('token'),
        });
      });

      it('should return 400 for missing password', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/reset-password',
          headers: { 'content-type': 'application/json' },
          payload: { token: 'some-token' },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('password'),
        });
      });

      it.each(PasswordTestCases.invalid)(
        'should return 400 for invalid password: %s',
        async invalidPassword => {
          const response = await AuthTestHelper.resetPassword(
            'valid-token-format',
            invalidPassword
          );

          expect(response.statusCode).toBe(400);
          expect(response.json().error).toBe('Validation Error');
        }
      );

      it('should return 400 for weak password', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );

        const response = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          'weak'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Weak Password',
          message: expect.stringContaining('Password requirements not met'),
        });
      });

      it('should reject password similar to email', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser({
          email: 'user@example.com',
        });

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );

        const response = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          'user@example.com'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Weak Password');
      });
    });

    describe('Token Errors', () => {
      it('should return 400 for invalid token', async () => {
        const response = await AuthTestHelper.resetPassword(
          'invalid-token',
          'NewPassword123!'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired reset token.',
        });
      });

      it('should return 400 for expired token', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create expired token manually
        await DatabaseTestHelper.query(
          `INSERT INTO verification_tokens (user_id, token, token_type, expires_at, created_at) 
           VALUES ($1, $2, $3, $4, $5)`,
          [
            testUser.id,
            'expired-reset-token',
            'password_reset',
            new Date(Date.now() - 24 * 60 * 60 * 1000), // Expired 1 day ago
            new Date(Date.now() - 25 * 60 * 60 * 1000),
          ]
        );

        const response = await AuthTestHelper.resetPassword(
          'expired-reset-token',
          'NewPassword123!'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired reset token.',
        });
      });

      it('should return 400 for wrong token type', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Create email verification token instead of reset token
        const emailToken = await AuthTestHelper.createVerificationToken(
          testUser.id,
          'email_verification'
        );

        const response = await AuthTestHelper.resetPassword(
          emailToken,
          'NewPassword123!'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired reset token.',
        });
      });

      it('should prevent token reuse', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );
        const token = sentEmail!.token;

        // First reset should succeed
        const response1 = await AuthTestHelper.resetPassword(
          token,
          'NewPassword123!'
        );
        expect(response1.statusCode).toBe(200);

        // Second reset with same token should fail
        const response2 = await AuthTestHelper.resetPassword(
          token,
          'AnotherPassword123!'
        );
        expect(response2.statusCode).toBe(400);
        expect(response2.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired reset token.',
        });
      });
    });

    describe('Edge Cases', () => {
      it('should handle reset for deleted user', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );

        // Delete user
        await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [
          testUser.id,
        ]);

        const response = await AuthTestHelper.resetPassword(
          sentEmail!.token,
          'NewPassword123!'
        );

        expect(response.statusCode).toBe(404);
        expect(response.json()).toMatchObject({
          error: 'User Not Found',
          message: 'User account not found.',
        });
      });

      it('should handle concurrent reset attempts', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );
        const token = sentEmail!.token;

        // Multiple concurrent reset requests
        const promises = Array(5)
          .fill(null)
          .map((_, i) =>
            AuthTestHelper.resetPassword(token, `NewPassword${i}123!`)
          );

        const responses = await Promise.all(promises);

        // Only one should succeed
        const successResponses = responses.filter(r => r.statusCode === 200);
        const failResponses = responses.filter(r => r.statusCode === 400);

        expect(successResponses).toHaveLength(1);
        expect(failResponses).toHaveLength(4);
      });

      it('should handle very long tokens and passwords', async () => {
        const longToken = 'a'.repeat(1000);
        const longPassword = 'A1!' + 'a'.repeat(200);

        const response = await AuthTestHelper.resetPassword(
          longToken,
          longPassword
        );

        expect(response.statusCode).toBe(400);
        // Could be invalid token or password too long
        expect(['Invalid Token', 'Validation Error']).toContain(
          response.json().error
        );
      });
    });

    describe('Security', () => {
      it('should not reveal user information for invalid tokens', async () => {
        const response = await AuthTestHelper.resetPassword(
          'invalid-token-123',
          'NewPassword123!'
        );

        expect(response.statusCode).toBe(400);
        const body = response.json();

        // Should not reveal user details
        expect(body).not.toHaveProperty('user');
        expect(body.message).toBe('Invalid or expired reset token.');
      });

      it('should use constant time comparison for tokens', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        await AuthTestHelper.forgotPassword(testUser.email);
        const sentEmail = EmailServiceMock.getLastPasswordResetEmail(
          testUser.email
        );
        const validToken = sentEmail!.token;

        const invalidTokens = [
          'invalid-token-1',
          'invalid-token-2',
          'x'.repeat(validToken.length),
          'a'.repeat(validToken.length - 1),
        ];

        const times: number[] = [];

        for (const token of invalidTokens) {
          const start = Date.now();
          await AuthTestHelper.resetPassword(token, 'NewPassword123!');
          const end = Date.now();
          times.push(end - start);
        }

        // Times should be relatively similar
        const maxTime = Math.max(...times);
        const minTime = Math.min(...times);
        const timeDifference = maxTime - minTime;

        expect(timeDifference).toBeLessThan(100); // Allow 100ms variance
      });
    });
  });

  describe('POST /api/v1/auth/validate-password', () => {
    describe('Happy Path', () => {
      it('should validate strong password', async () => {
        const response = await AuthTestHelper.validatePassword(
          'VerySecureP@ssw0rd2024!'
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          score: expect.any(Number),
          feedback: expect.any(Array),
          isValid: true,
          crackTime: {
            score: expect.any(Number),
            description: expect.any(String),
          },
        });

        expect(body.score).toBeGreaterThan(2);
        expect(body.feedback).toHaveLength(0);
      });

      it('should validate weak password', async () => {
        const response = await AuthTestHelper.validatePassword('weak');

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body).toMatchObject({
          score: expect.any(Number),
          feedback: expect.any(Array),
          isValid: false,
          crackTime: expect.any(Object),
        });

        expect(body.score).toBeLessThan(3);
        expect(body.feedback.length).toBeGreaterThan(0);
      });

      it('should check password against email context', async () => {
        const email = 'user@example.com';
        const response = await AuthTestHelper.validatePassword(
          'user123',
          email
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body.isValid).toBe(false);
        expect(body.feedback.some((f: string) => f.includes('email'))).toBe(
          true
        );
      });

      it('should provide crack time estimation', async () => {
        const response = await AuthTestHelper.validatePassword(
          'ComplexP@ssw0rd123!'
        );

        expect(response.statusCode).toBe(200);

        const body = response.json();
        expect(body.crackTime).toMatchObject({
          score: expect.any(Number),
          description: expect.any(String),
        });

        expect(body.crackTime.score).toBeGreaterThanOrEqual(0);
        expect(body.crackTime.score).toBeLessThanOrEqual(6);
      });
    });

    describe('Validation', () => {
      it('should return 400 for missing password', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/validate-password',
          headers: { 'content-type': 'application/json' },
          payload: {},
        });

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('password'),
        });
      });

      it('should handle invalid email format gracefully', async () => {
        const response = await AuthTestHelper.validatePassword(
          'TestPassword123!',
          'invalid-email'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should work without email context', async () => {
        const response =
          await AuthTestHelper.validatePassword('TestPassword123!');

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          score: expect.any(Number),
          isValid: expect.any(Boolean),
          feedback: expect.any(Array),
          crackTime: expect.any(Object),
        });
      });
    });

    describe('Edge Cases', () => {
      it('should handle very long passwords', async () => {
        const longPassword = 'A1!' + 'a'.repeat(500);

        const response = await AuthTestHelper.validatePassword(longPassword);

        expect(response.statusCode).toBe(200);
        const body = response.json();
        expect(body.isValid).toBe(false); // Too long should be invalid
        expect(body.feedback.some((f: string) => f.includes('long'))).toBe(
          true
        );
      });

      it('should handle empty password', async () => {
        const response = await AuthTestHelper.validatePassword('');

        expect(response.statusCode).toBe(200);
        const body = response.json();
        expect(body.isValid).toBe(false);
        expect(body.score).toBe(0);
      });

      it('should handle special characters and Unicode', async () => {
        const response =
          await AuthTestHelper.validatePassword('Spëcîål_Ch@rs123!');

        expect(response.statusCode).toBe(200);
        expect(response.json().isValid).toBe(true);
      });
    });
  });
});
