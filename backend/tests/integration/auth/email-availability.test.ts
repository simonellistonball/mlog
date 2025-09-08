import { TestServer } from '../../helpers/test-server';
import { AuthTestHelper } from '../../helpers/auth-helpers';
import { DatabaseTestHelper } from '../../helpers/database-helpers';
import { EmailServiceMock } from '../../mocks/email-service.mock';
import { UserFactory, EmailTestCases } from '../../fixtures/user-fixtures';

describe('Auth API - Email Availability Check', () => {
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

  describe('POST /api/v1/auth/check-email', () => {
    describe('Happy Path', () => {
      it('should return true for available email', async () => {
        const email = 'available@example.com';

        const response = await AuthTestHelper.checkEmailAvailability(email);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          available: true,
        });
      });

      it('should return false for taken email', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        const response = await AuthTestHelper.checkEmailAvailability(
          testUser.email
        );

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          available: false,
        });
      });

      it('should handle email case insensitivity', async () => {
        const testUser = await AuthTestHelper.createTestUser({
          email: 'Test@Example.com',
        });

        // Check various case combinations
        const testCases = [
          'test@example.com',
          'TEST@EXAMPLE.COM',
          'Test@Example.Com',
          'tEsT@eXaMpLe.CoM',
        ];

        for (const email of testCases) {
          const response = await AuthTestHelper.checkEmailAvailability(email);

          expect(response.statusCode).toBe(200);
          expect(response.json()).toMatchObject({
            available: false,
          });
        }
      });

      it('should handle special characters in email', async () => {
        const emails = [
          'test+tag@example.com',
          'user.name@domain.com',
          'test-email@sub-domain.example.org',
        ];

        for (const email of emails) {
          const response = await AuthTestHelper.checkEmailAvailability(email);

          expect(response.statusCode).toBe(200);
          expect(response.json()).toMatchObject({
            available: true,
          });
        }
      });
    });

    describe('Validation Errors', () => {
      it.each(EmailTestCases.invalid)(
        'should return 400 for invalid email: %s',
        async invalidEmail => {
          const response =
            await AuthTestHelper.checkEmailAvailability(invalidEmail);

          expect(response.statusCode).toBe(400);
          expect(response.json()).toMatchObject({
            error: 'Validation Error',
          });
          expect(response.json().message).toContain(['email']);
        }
      );

      it('should return 400 for empty email', async () => {
        const response = await AuthTestHelper.checkEmailAvailability('');

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should handle emails with special characters correctly', async () => {
        const email = 'test+tag@example.com';

        const response = await AuthTestHelper.checkEmailAvailability(email);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          available: true,
        });
      });

      it('should handle missing email in request body', async () => {
        const server = await TestServer.getInstance();

        const response = await server.inject({
          method: 'POST',
          url: '/api/v1/auth/check-email',
          headers: { 'content-type': 'application/json' },
          payload: {},
        });

        expect(response.statusCode).toBe(400);
        // note this is falling down the json schema validation trap for the email so gets a different response
        expect(response.json().error).toBe('Validation Error');
      });
    });

    describe('Edge Cases', () => {
      it('should handle very long email addresses', async () => {
        const longEmail = 'a'.repeat(250) + '@example.com';

        const response = await AuthTestHelper.checkEmailAvailability(longEmail);

        expect(response.statusCode).toBe(400);
        expect(response.json().error).toBe('Validation Error');
      });

      it('should handle emails with Unicode characters', async () => {
        const unicodeEmail = 'tëst@example.com';

        const response =
          await AuthTestHelper.checkEmailAvailability(unicodeEmail);

        expect(response.statusCode).toBe(200);
        expect(response.json()).toMatchObject({
          available: true,
        });
      });

      it('should handle multiple consecutive calls for same email', async () => {
        const email = 'test@example.com';

        // Make multiple requests concurrently
        const promises = Array(5)
          .fill(null)
          .map(() => AuthTestHelper.checkEmailAvailability(email));

        const responses = await Promise.all(promises);

        // All should succeed with same result
        responses.forEach(response => {
          expect(response.statusCode).toBe(200);
          expect(response.json()).toMatchObject({
            available: true,
          });
        });
      });

      it('should handle email check after user deletion', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        // Verify email is not available
        const response1 = await AuthTestHelper.checkEmailAvailability(
          testUser.email
        );
        expect(response1.json().available).toBe(false);

        // Delete user
        await DatabaseTestHelper.query('DELETE FROM users WHERE id = $1', [
          testUser.id,
        ]);

        // Now email should be available
        const response2 = await AuthTestHelper.checkEmailAvailability(
          testUser.email
        );
        expect(response2.statusCode).toBe(200);
        expect(response2.json().available).toBe(true);
      });
    });

    describe('Performance', () => {
      it('should respond quickly for available emails', async () => {
        const email = 'performance-test@example.com';

        const start = Date.now();
        const response = await AuthTestHelper.checkEmailAvailability(email);
        const end = Date.now();

        expect(response.statusCode).toBe(200);
        expect(end - start).toBeLessThan(1000); // Should respond within 1 second
      });

      it('should respond quickly for taken emails', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        const start = Date.now();
        const response = await AuthTestHelper.checkEmailAvailability(
          testUser.email
        );
        const end = Date.now();

        expect(response.statusCode).toBe(200);
        expect(end - start).toBeLessThan(1000); // Should respond within 1 second
      });

      it('should handle high concurrent load', async () => {
        const emails = Array(20)
          .fill(null)
          .map((_, i) => `test${i}@example.com`);

        const start = Date.now();
        const promises = emails.map(email =>
          AuthTestHelper.checkEmailAvailability(email)
        );

        const responses = await Promise.all(promises);
        const end = Date.now();

        // All should succeed
        responses.forEach(response => {
          expect(response.statusCode).toBe(200);
          expect(response.json().available).toBe(true);
        });

        // Should complete within reasonable time
        expect(end - start).toBeLessThan(5000); // 5 seconds for 20 concurrent requests
      });
    });

    describe('Security', () => {
      it('should not reveal sensitive user information', async () => {
        const testUser = await AuthTestHelper.createTestUser();

        const response = await AuthTestHelper.checkEmailAvailability(
          testUser.email
        );

        expect(response.statusCode).toBe(200);
        const body = response.json();

        // Should only return availability status
        expect(Object.keys(body)).toEqual(['available']);
        expect(body).not.toHaveProperty('user');
        expect(body).not.toHaveProperty('id');
        expect(body).not.toHaveProperty('email');
        expect(body).not.toHaveProperty('createdAt');
      });

      it('should use constant-time lookup to prevent timing attacks', async () => {
        // Create some users
        const users = await Promise.all([
          AuthTestHelper.createTestUser({ email: 'user1@example.com' }),
          AuthTestHelper.createTestUser({ email: 'user2@example.com' }),
          AuthTestHelper.createTestUser({ email: 'user3@example.com' }),
        ]);

        const existingEmails = users.map(u => u.email);
        const nonExistingEmails = [
          'nonexistent1@example.com',
          'nonexistent2@example.com',
          'nonexistent3@example.com',
        ];

        // Time existing email checks
        const existingTimes: number[] = [];
        for (const email of existingEmails) {
          const start = Date.now();
          await AuthTestHelper.checkEmailAvailability(email);
          const end = Date.now();
          existingTimes.push(end - start);
        }

        // Time non-existing email checks
        const nonExistingTimes: number[] = [];
        for (const email of nonExistingEmails) {
          const start = Date.now();
          await AuthTestHelper.checkEmailAvailability(email);
          const end = Date.now();
          nonExistingTimes.push(end - start);
        }

        // Calculate average times
        const avgExistingTime =
          existingTimes.reduce((a, b) => a + b, 0) / existingTimes.length;
        const avgNonExistingTime =
          nonExistingTimes.reduce((a, b) => a + b, 0) / nonExistingTimes.length;

        // Times should be relatively similar (within 100ms variance)
        const timeDifference = Math.abs(avgExistingTime - avgNonExistingTime);
        expect(timeDifference).toBeLessThan(100);
      });

      it('should handle injection attempts in email parameter', async () => {
        const maliciousInputs = [
          "'; DROP TABLE users; --",
          '<script>alert("xss")</script>',
          '../../etc/passwd',
          '%2E%2E%2F%2E%2E%2Fetc%2Fpasswd',
        ];

        for (const input of maliciousInputs) {
          const response = await AuthTestHelper.checkEmailAvailability(input);

          // Should either return 400 for invalid email or 200 with available: true
          expect([200, 400]).toContain(response.statusCode);

          if (response.statusCode === 200) {
            expect(response.json()).toMatchObject({
              available: true,
            });
          } else {
            expect(response.json().error).toBe('Validation Error');
          }
        }
      });
    });

    describe('Database Consistency', () => {
      it('should reflect real-time database state', async () => {
        const email = 'realtime@example.com';

        // Initially available
        const response1 = await AuthTestHelper.checkEmailAvailability(email);
        expect(response1.json().available).toBe(true);

        // Create user with this email
        await AuthTestHelper.createTestUser({ email });

        // Should now be unavailable
        const response2 = await AuthTestHelper.checkEmailAvailability(email);
        expect(response2.json().available).toBe(false);
      });

      it('should handle database transaction isolation', async () => {
        const email = 'transaction@example.com';

        // Start a transaction but don't commit
        await DatabaseTestHelper.beginTransaction();

        try {
          // Insert user in transaction
          await DatabaseTestHelper.query(
            'INSERT INTO users (email, password_hash, subscription_tier, timezone) VALUES ($1, $2, $3, $4)',
            [email, 'hash', 'FREE', 'UTC']
          );

          // Email should still be available to other connections
          const response = await AuthTestHelper.checkEmailAvailability(email);
          expect(response.json().available).toBe(true);

          // Commit the transaction
          await DatabaseTestHelper.commitTransaction();

          // Now email should be unavailable
          const response2 = await AuthTestHelper.checkEmailAvailability(email);
          expect(response2.json().available).toBe(false);
        } catch (error) {
          await DatabaseTestHelper.rollbackTransaction();
          throw error;
        }
      });
    });
  });
});
