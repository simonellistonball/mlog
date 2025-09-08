import { makeRequest } from './test-server';
import { userService } from '../../src/services/user';
import { jwtService } from '../../src/services/jwt';
import { CreateUserData } from '../../src/services/user';

export interface TestUser {
  id: string;
  email: string;
  password: string;
  emailVerified: boolean;
  accessToken?: string;
  refreshToken?: string;
}

export interface TestAuthTokens {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

/**
 * Authentication helper functions for tests
 */
export class AuthTestHelper {
  /**
   * Create a test user directly in the database
   */
  static async createTestUser(
    userData: Partial<CreateUserData> = {}
  ): Promise<TestUser> {
    const defaultData: CreateUserData = {
      email: `test-${Date.now()}@example.com`,
      password: 'SamplePassword123!',
      timezone: 'UTC',
      ...userData,
    };

    const user = await userService.createUser(defaultData);

    return {
      id: user.id,
      email: user.email,
      password: defaultData.password,
      emailVerified: user.email_verified,
    };
  }

  /**
   * Create a verified test user (email verified)
   */
  static async createVerifiedTestUser(
    userData: Partial<CreateUserData> = {}
  ): Promise<TestUser> {
    const user = await AuthTestHelper.createTestUser(userData);

    // Verify email manually
    await userService.verifyEmail(user.id);

    return {
      ...user,
      emailVerified: true,
    };
  }

  /**
   * Create a test user and login to get tokens
   */
  static async createAndLoginUser(
    userData: Partial<CreateUserData> = {}
  ): Promise<TestUser> {
    const user = await AuthTestHelper.createVerifiedTestUser(userData);

    const response = await makeRequest('POST', '/api/v1/auth/login', {
      body: {
        email: user.email,
        password: user.password,
      },
    });

    expect(response.statusCode).toBe(200);
    const loginData = response.json();

    return {
      ...user,
      accessToken: loginData.tokens.accessToken,
      refreshToken: loginData.tokens.refreshToken,
    };
  }

  /**
   * Generate authentication headers for requests
   */
  static getAuthHeaders(accessToken: string): Record<string, string> {
    return {
      Authorization: `Bearer ${accessToken}`,
    };
  }

  /**
   * Register a new user via API
   */
  static async registerUser(userData: {
    email: string;
    password: string;
    timezone?: string;
  }) {
    return makeRequest('POST', '/api/v1/auth/register', {
      body: userData,
    });
  }

  /**
   * Login a user via API
   */
  static async loginUser(credentials: {
    email: string;
    password: string;
    deviceId?: string;
  }) {
    return makeRequest('POST', '/api/v1/auth/login', {
      body: credentials,
    });
  }

  /**
   * Get user profile via API
   */
  static async getUserProfile(accessToken: string) {
    return makeRequest('GET', '/api/v1/auth/me', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
    });
  }

  /**
   * Logout user via API
   */
  static async logoutUser(accessToken: string) {
    return makeRequest('POST', '/api/v1/auth/logout', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
    });
  }

  /**
   * Refresh tokens via API
   */
  static async refreshTokens(refreshToken: string) {
    return makeRequest('POST', '/api/v1/auth/refresh', {
      body: { refreshToken },
    });
  }

  /**
   * Verify email via API
   */
  static async verifyEmail(token: string) {
    return makeRequest('POST', '/api/v1/auth/verify-email', {
      body: { token },
    });
  }

  /**
   * Request password reset via API
   */
  static async forgotPassword(email: string) {
    return makeRequest('POST', '/api/v1/auth/forgot-password', {
      body: { email },
    });
  }

  /**
   * Reset password via API
   */
  static async resetPassword(token: string, password: string) {
    return makeRequest('POST', '/api/v1/auth/reset-password', {
      body: { token, password },
    });
  }

  /**
   * Check email availability via API
   */
  static async checkEmailAvailability(email: string) {
    return makeRequest('POST', '/api/v1/auth/check-email', {
      body: { email },
    });
  }

  /**
   * Validate password strength via API
   */
  static async validatePassword(password: string, email?: string) {
    return makeRequest('POST', '/api/v1/auth/validate-password', {
      body: { password, email },
    });
  }

  /**
   * Get user sessions via API
   */
  static async getUserSessions(accessToken: string) {
    return makeRequest('GET', '/api/v1/auth/sessions', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
    });
  }

  /**
   * Revoke a specific session via API
   */
  static async revokeSession(accessToken: string, sessionId: string) {
    return makeRequest('DELETE', `/api/v1/auth/sessions/${sessionId}`, {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
    });
  }

  /**
   * Revoke all sessions except current via API
   */
  static async revokeAllSessions(accessToken: string) {
    return makeRequest('POST', '/api/v1/auth/sessions/revoke-all', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
    });
  }

  /**
   * Mark device as trusted via API
   */
  static async trustDevice(accessToken: string, deviceId: string) {
    return makeRequest('POST', '/api/v1/auth/sessions/trust-device', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
      body: { deviceId },
    });
  }

  /**
   * Get session activity via API
   */
  static async getSessionActivity(
    accessToken: string,
    options?: { limit?: number; offset?: number }
  ) {
    return makeRequest('GET', '/api/v1/auth/sessions/activity', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
      query: options
        ? {
            ...(options.limit && { limit: options.limit.toString() }),
            ...(options.offset && { offset: options.offset.toString() }),
          }
        : undefined,
    });
  }

  /**
   * Get rate limit status via API
   */
  static async getRateLimitStatus(accessToken: string, action?: string) {
    return makeRequest('GET', '/api/v1/auth/rate-limit/status', {
      headers: AuthTestHelper.getAuthHeaders(accessToken),
      query: action ? { action } : undefined,
    });
  }

  /**
   * Create a verification token for testing
   */
  static async createVerificationToken(
    userId: string,
    type: 'email_verification' | 'password_reset' = 'email_verification'
  ) {
    const token = userService.generateVerificationToken(type);
    await userService.storeVerificationToken(userId, token);
    return token.token;
  }

  /**
   * Generate JWT tokens directly for testing
   */
  static async generateTestTokens(
    userId: string,
    email: string
  ): Promise<TestAuthTokens> {
    const tokens = await jwtService.generateTokenPair(
      {
        userId,
        email,
        subscriptionTier: 'FREE',
        deviceId: 'test-device',
      },
      {
        deviceId: 'test-device',
        deviceName: 'Test Device',
        deviceType: 'web',
        ipAddress: '127.0.0.1',
        userAgent: 'Test User Agent',
      }
    );

    return tokens;
  }
}
