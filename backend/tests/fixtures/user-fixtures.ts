import { CreateUserData } from '../../src/services/user';

/**
 * User test data fixtures
 */
export const UserFixtures = {
  /**
   * Valid user registration data
   */
  validUser: {
    email: 'test@example.com',
    password: 'SecurePassword123!',
    timezone: 'UTC',
  } as CreateUserData,

  /**
   * Another valid user for multi-user tests
   */
  validUser2: {
    email: 'test2@example.com',
    password: 'AnotherSecure123!',
    timezone: 'America/New_York',
  } as CreateUserData,

  /**
   * Valid user with minimal data
   */
  minimalUser: {
    email: 'minimal@example.com',
    password: 'MinimalPass123!',
  } as CreateUserData,

  /**
   * Invalid user data - missing email
   */
  invalidUserMissingEmail: {
    password: 'SecurePassword123!',
    timezone: 'UTC',
  },

  /**
   * Invalid user data - invalid email
   */
  invalidUserBadEmail: {
    email: 'not-an-email',
    password: 'SecurePassword123!',
    timezone: 'UTC',
  },

  /**
   * Invalid user data - weak password
   */
  invalidUserWeakPassword: {
    email: 'weak@example.com',
    password: '123',
    timezone: 'UTC',
  },

  /**
   * Invalid user data - password too long
   */
  invalidUserLongPassword: {
    email: 'long@example.com',
    password: 'a'.repeat(101),
    timezone: 'UTC',
  },

  /**
   * Invalid user data - empty password
   */
  invalidUserEmptyPassword: {
    email: 'empty@example.com',
    password: '',
    timezone: 'UTC',
  },

  /**
   * Valid login credentials
   */
  validLogin: {
    email: 'test@example.com',
    password: 'SecurePassword123!',
  },

  /**
   * Invalid login credentials - wrong password
   */
  invalidLoginWrongPassword: {
    email: 'test@example.com',
    password: 'WrongPassword123!',
  },

  /**
   * Invalid login credentials - non-existent user
   */
  invalidLoginNonExistentUser: {
    email: 'nonexistent@example.com',
    password: 'SecurePassword123!',
  },

  /**
   * Password reset data
   */
  passwordReset: {
    email: 'test@example.com',
    newPassword: 'NewSecurePassword123!',
  },

  /**
   * Email verification data
   */
  emailVerification: {
    email: 'test@example.com',
  },

  /**
   * Device session data
   */
  deviceInfo: {
    deviceId: 'test-device-id-12345',
    deviceName: 'Test Browser',
    deviceType: 'browser',
    userAgent: 'Mozilla/5.0 (Test Browser)',
  },

  /**
   * Different timezone users for testing
   */
  timezoneUsers: [
    {
      email: 'utc@example.com',
      password: 'SecurePassword123!',
      timezone: 'UTC',
    },
    {
      email: 'pst@example.com',
      password: 'SecurePassword123!',
      timezone: 'America/Los_Angeles',
    },
    {
      email: 'jst@example.com',
      password: 'SecurePassword123!',
      timezone: 'Asia/Tokyo',
    },
  ] as CreateUserData[],
};

/**
 * Factory function to create unique user data
 */
export class UserFactory {
  private static counter = 0;

  /**
   * Create a unique valid user
   */
  static createValidUser(
    overrides: Partial<CreateUserData> = {}
  ): CreateUserData {
    UserFactory.counter++;
    return {
      email: `test-${UserFactory.counter}-${Date.now()}@example.com`,
      password: 'TestPassword123!',
      timezone: 'UTC',
      ...overrides,
    };
  }

  /**
   * Create multiple unique valid users
   */
  static createMultipleUsers(
    count: number,
    overrides: Partial<CreateUserData> = {}
  ): CreateUserData[] {
    return Array.from({ length: count }, () =>
      UserFactory.createValidUser(overrides)
    );
  }

  /**
   * Create a user with a specific email domain
   */
  static createUserWithDomain(
    domain: string,
    overrides: Partial<CreateUserData> = {}
  ): CreateUserData {
    UserFactory.counter++;
    return {
      email: `test-${UserFactory.counter}@${domain}`,
      password: 'TestPassword123!',
      timezone: 'UTC',
      ...overrides,
    };
  }

  /**
   * Create a user with weak password for validation testing
   */
  static createUserWithWeakPassword(
    overrides: Partial<CreateUserData> = {}
  ): CreateUserData {
    UserFactory.counter++;
    return {
      email: `weak-${UserFactory.counter}@example.com`,
      password: 'password123',
      timezone: 'UTC',
      ...overrides,
    };
  }

  /**
   * Create a user with strong password
   */
  static createUserWithStrongPassword(
    overrides: Partial<CreateUserData> = {}
  ): CreateUserData {
    UserFactory.counter++;
    return {
      email: `strong-${UserFactory.counter}@example.com`,
      password: 'VerySecureP@ssw0rd!2024',
      timezone: 'UTC',
      ...overrides,
    };
  }

  /**
   * Reset counter for isolated tests
   */
  static reset(): void {
    UserFactory.counter = 0;
  }
}

/**
 * Password test cases
 */
export const PasswordTestCases = {
  valid: [
    'SecurePassword123!',
    'MyStr0ng_P@ssw0rd',
    'ComplexPass123#',
    'AnotherGood_Pass1!',
  ],
  invalid: [
    'weak', // Too short
    'password', // No uppercase, numbers, or symbols
    'PASSWORD', // No lowercase, numbers, or symbols
    '12345678', // No letters or symbols
    'Password', // No numbers or symbols
    'Password123', // No symbols
    'a'.repeat(101), // Too long
    '', // Empty
    'Pass123!', // Too short
  ],
  edge: [
    'A1!aaaaa', // Minimum valid length
    'A'.repeat(99) + '1!', // Maximum valid length
    'Test@123', // Exactly 8 characters
    'Tëst123!', // Unicode characters
  ],
};

/**
 * Email test cases
 */
export const EmailTestCases = {
  valid: [
    'test@example.com',
    'user.name@domain.co.uk',
    'test+tag@example.com',
    'user123@test-domain.com',
    'admin@subdomain.example.org',
  ],
  invalid: [
    'not-an-email',
    '@example.com',
    'test@',
    'test email@example.com',
    'test@.com',
    'test@example.',
    'test@',
    '',
    'a'.repeat(250) + '@example.com', // Too long
  ],
  edge: [
    'a@b.co', // Minimum valid email
    'x'.repeat(60) + '@' + 'x'.repeat(60) + '.com', // Long but valid
  ],
};
