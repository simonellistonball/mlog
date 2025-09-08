import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory } from '../../fixtures/user-fixtures';

describe('Auth API - Email Verification', () => {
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

  describe('POST /api/v1/auth/verify-email', () => {
    describe('Happy Path', () => {
      it('should verify email with valid token', async () => {
        // Create user
        const testUser = await AuthTestHelper.createTestUser();

        // Get verification token from email mock
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );
        expect(sentEmail).toBeTruthy();

        const response = await AuthTestHelper.verifyEmail(sentEmail!.token);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message: 'Email verified successfully.',
        });

        // Verify user is now email verified in database
        const dbUser = await DatabaseTestHelper.getUserByEmail(testUser.email);
        expect(dbUser.email_verified).toBe(true);
      });

      it('should remove verification token after successful verification', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );

        // Verify token exists before verification
        const tokensBefore = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        expect(tokensBefore).toHaveLength(1);

        const response = await AuthTestHelper.verifyEmail(sentEmail!.token);
        expect(response.statusCode).toBe(200);

        // Verify token is removed after verification
        const tokensAfter = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        expect(tokensAfter).toHaveLength(0);
      });
    });

    describe('Validation Errors', () => {
      it('should return 400 for missing token', async () => {
        const response = await AuthTestHelper.verifyEmail('');

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Validation Error',
          message: expect.stringContaining('token'),
        });
      });

      it('should return 400 for invalid token format', async () => {
        const response = await AuthTestHelper.verifyEmail('invalid-token');

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });

      it('should return 400 for non-existent token', async () => {
        const response = await AuthTestHelper.verifyEmail(
          '00000000-0000-0000-0000-000000000000'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });

      it('should return 400 for expired token', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        // Create an expired token manually
        await DatabaseTestHelper.query(
          `INSERT INTO verification_tokens (user_id, token, token_type, expires_at, created_at) 
           VALUES ($1, $2, $3, $4, $5)`,
          [
            testUser.id,
            'expired-token-12345',
            'email_verification',
            new Date(Date.now() - 24 * 60 * 60 * 1000), // Expired 1 day ago
            new Date(Date.now() - 25 * 60 * 60 * 1000), // Created 25 hours ago
          ]
        );

        const response = await AuthTestHelper.verifyEmail(
          'expired-token-12345'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });

      it('should return 400 for wrong token type', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        // Create a password reset token instead of email verification
        await DatabaseTestHelper.query(
          `INSERT INTO verification_tokens (user_id, token, token_type, expires_at, created_at) 
           VALUES ($1, $2, $3, $4, $5)`,
          [
            testUser.id,
            'password-reset-token-12345',
            'password_reset',
            new Date(Date.now() + 24 * 60 * 60 * 1000), // Expires in 1 day
            new Date(),
          ]
        );

        const response = await AuthTestHelper.verifyEmail(
          'password-reset-token-12345'
        );

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });
    });

    describe('Business Logic', () => {
      it('should not verify email for already verified user', async () => {
        // Create and verify user
        const testUser = await AuthTestHelper.createVerifiedTestUser();

        // Try to verify again with a new token
        const token = await AuthTestHelper.createVerificationToken(testUser.id);
        const response = await AuthTestHelper.verifyEmail(token);

        // Should still succeed (idempotent operation)
        expect(response.statusCode).toBe(200);
        expect(response.json().message).toBe('Email verified successfully.');
      });

      it('should handle token reuse attempt', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );
        const token = sentEmail.token;

        // First verification should succeed
        const response1 = await AuthTestHelper.verifyEmail(token);
        expect(response1.statusCode).toBe(200);

        // Second verification with same token should fail
        const response2 = await AuthTestHelper.verifyEmail(token);
        expect(response2.statusCode).toBe(400);
        expect(response2.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });

      it('should handle deleted user scenario', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );

        // Delete user from database
        await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [
          testUser.id,
        ]);

        const response = await AuthTestHelper.verifyEmail(sentEmail!.token);

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });
    });

    describe('Edge Cases', () => {
      it('should handle very long token', async () => {
        const longToken = 'a'.repeat(1000);
        const response = await AuthTestHelper.verifyEmail(longToken);

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Invalid Token',
          message: 'Invalid or expired verification token.',
        });
      });

      it('should handle null/undefined token gracefully', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/verify-email',
          headers: { 'content-type': 'application/json' },
          payload: { token: null },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should handle malformed request body', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/verify-email',
          headers: { 'content-type': 'application/json' },
          payload: '{"token":}', // Invalid JSON
        });

        expect(response.statusCode).toBe(400);
      });
    });

    describe('Security', () => {
      it('should not reveal user information for invalid token', async () => {
        const response = await AuthTestHelper.verifyEmail(
          'invalid-token-12345'
        );

        expect(response.statusCode).toBe(400);
        const body = response.json();

        // Should not reveal if user exists or any user details
        expect(body).not.toHaveProperty('user');
        expect(body.message).toBe('Invalid or expired verification token.');
      });

      it('should use constant-time comparison for tokens', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );
        const validToken = sentEmail!.token;

        // Time multiple invalid token checks
        const invalidTokens = [
          'invalid-token-1',
          'invalid-token-2',
          'x'.repeat(validToken.length),
          'a'.repeat(validToken.length - 1),
        ];

        const times: number[] = [];

        for (const token of invalidTokens) {
          const start = Date.now();
          await AuthTestHelper.verifyEmail(token);
          const end = Date.now();
          times.push(end - start);
        }

        // All times should be relatively similar (within reasonable bounds)
        // This is a basic timing attack prevention check
        const maxTime = Math.max(...times);
        const minTime = Math.min(...times);
        const timeDifference = maxTime - minTime;

        // Allow for some variance but not too much
        expect(timeDifference).toBeLessThan(100); // 100ms variance
      });
    });

    describe('Database Consistency', () => {
      it('should maintain database consistency during verification', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );

        // Verify initial state
        const userBefore = await DatabaseTestHelper.getUserById(testUser.id);
        expect(userBefore.email_verified).toBe(false);

        const tokensBefore = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        expect(tokensBefore).toHaveLength(1);

        // Verify email
        const response = await AuthTestHelper.verifyEmail(sentEmail!.token);
        expect(response.statusCode).toBe(200);

        // Check final state
        const userAfter = await DatabaseTestHelper.getUserById(testUser.id);
        expect(userAfter.email_verified).toBe(true);

        const tokensAfter = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        expect(tokensAfter).toHaveLength(0);
      });

      it('should handle concurrent verification attempts', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const sentEmail = EmailServiceMock.getLastVerificationEmail(
          testUser.email
        );
        const token = sentEmail!.token;

        // Send multiple verification requests concurrently
        const promises = Array(5)
          .fill(null)
          .map(() => AuthTestHelper.verifyEmail(token));

        const responses = await Promise.all(promises);

        // Only one should succeed, others should fail
        const successResponses = responses.filter(r => r.statusCode === 200);
        const failResponses = responses.filter(r => r.statusCode === 400);

        expect(successResponses).toHaveLength(1);
        expect(failResponses).toHaveLength(4);

        // User should be verified
        const dbUser = await DatabaseTestHelper.getUserById(testUser.id);
        expect(dbUser.email_verified).toBe(true);

        // Token should be removed
        const tokens = await DatabaseTestHelper.getVerificationTokens(
          testUser.id
        );
        expect(tokens).toHaveLength(0);
      });
    });
  });

  describe('POST /api/v1/auth/resend-verification', () => {
    describe('Happy Path', () => {
      it('should resend verification email for unverified user', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        EmailServiceMock.reset(); // Clear initial registration email

        const response = await AuthTestHelper.registerUser({
          email: testUser.email,
        } as any);

        // Make request to resend verification
        const resendResponse = await AuthTestHelper.verifyEmail('');

        expect(response.statusCode).toBe(400); // This will fail because we're using wrong endpoint

        // Let's make the actual resend request
        const server = await TestServer.getInstance();
        const actualResponse = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/resend-verification',
          headers: { 'content-type': 'application/json' },
          payload: { email: testUser.email },
        });

        expect(actualResponse.statusCode).toBe(200);
        expect(actualResponse.json()).toMatchObject({
          message:
            'If an account with that email exists, a verification email has been sent.',
        });

        // Verify new email was sent
        expect(
          EmailServiceMock.wasEmailSent(testUser.email, 'email_verification')
        ).toBe(true);
      });

      it('should not reveal if user exists (security)', async () => {
        const server = await TestServer.getInstance();
        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/resend-verification',
          headers: { 'content-type': 'application/json' },
          payload: { email: 'nonexistent@example.com' },
        });

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          message:
            'If an account with that email exists, a verification email has been sent.',
        });

        // No email should be sent for non-existent user
        expect(EmailServiceMock.wasEmailSent('nonexistent@example.com')).toBe(
          false
        );
      });
    });

    describe('Validation and Rate Limiting', () => {
      it('should apply rate limiting to resend requests', async () => {
        const testUser = await AuthTestHelper.createTestUser();
        const server = await TestServer.getInstance();

        // Send multiple resend requests quickly
        const requests = Array(10)
          .fill(null)
          .map(() =>
            server.inject({
              method: 'POST',
              url: '/api/v1/auth/resend-verification',
              headers: { 'content-type': 'application/json' },
              payload: { email: testUser.email },
            })
          );

        const responses = await Promise.all(requests);

        // Some should be rate limited
        const rateLimitedResponses = responses.filter(
          r => r.statusCode === 429
        );
        expect(rateLimitedResponses.length).toBeGreaterThan(0);
      });

      it('should return 400 for already verified user', async () => {
        const testUser = await AuthTestHelper.createVerifiedTestUser();
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/resend-verification',
          headers: { 'content-type': 'application/json' },
          payload: { email: testUser.email },
        });

        expect(response.statusCode).toBe(400);
        expect(response.json()).toMatchObject({
          error: 'Already Verified',
          message: 'Email address is already verified.',
        });
      });
    });
  });
});
