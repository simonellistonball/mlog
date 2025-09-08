import bcrypt from 'bcryptjs';
import crypto from 'crypto';
import { db } from './database';
import { UserCache, Cache } from '../utils/cache';
import { User } from '@mlog/shared';
import { UserCreateInput, UserUpdateInput } from '../utils/schema-validation';
import { passwordSecurity } from '../utils/password';
import { emailService } from './email';

export interface CreateUserData {
  email: string;
  password: string;
  timezone?: string;
  subscriptionTier?: 'FREE' | 'PRO' | 'TEAM';
  preferences?: Record<string, unknown>;
}

export interface UserWithoutPassword {
  id: string;
  email: string;
  email_verified: boolean;
  created_at: Date;
  updated_at: Date;
  subscription_tier: string;
  timezone: string;
  preferences: Record<string, unknown>;
  last_login_at?: Date;
  login_count: number;
}

export interface VerificationToken {
  token: string;
  expiresAt: Date;
  type: 'email_verification' | 'password_reset';
}

export class UserService {
  /**
   * Create a new user account
   */
  async createUser(userData: CreateUserData): Promise<UserWithoutPassword> {
    const {
      email,
      password,
      timezone = 'UTC',
      subscriptionTier = 'FREE',
      preferences = {},
    } = userData;

    const normalizedEmail = email.toLowerCase().trim();

    // Check if user already exists
    const existingUser = await this.findUserByEmail(email);
    if (existingUser) {
      throw new Error('User with this email already exists');
    }

    // Validate password strength
    const passwordValidation = passwordSecurity.validatePasswordStrength(
      password,
      { email }
    );
    if (!passwordValidation.isValid) {
      throw new Error(
        `Password requirements not met: ${passwordValidation.feedback.join(', ')}`
      );
    }

    // Hash password using secure utility
    const passwordHash = await passwordSecurity.hashPassword(password);

    // Create user
    const result = await db.query<UserWithoutPassword>(
      `INSERT INTO users (email, password_hash, timezone, subscription_tier, preferences)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, email, email_verified, created_at, updated_at, subscription_tier, timezone, preferences, last_login_at, login_count`,
      [
        normalizedEmail,
        passwordHash,
        timezone,
        subscriptionTier,
        JSON.stringify(preferences),
      ]
    );

    const user = result.rows[0];

    // Cache user data
    await UserCache.set(user.id, user);
    await UserCache.setByEmail(email, user.id);

    // Send verification email for new users with unverified emails
    if (!user.email_verified && user.email) {
      try {
        // Generate verification token
        const verificationToken =
          this.generateVerificationToken('email_verification');
        await this.storeVerificationToken(user.id, verificationToken);

        // Send verification email
        const emailSent = await emailService.sendEmailVerification(
          user.email,
          verificationToken.token
        );

        if (!emailSent) {
          console.warn(`Failed to send verification email to ${user.email}`);
        }
      } catch (error) {
        console.error(
          'Error sending verification email during user creation:',
          error
        );
        // Don't fail user creation if email sending fails
      }
    }

    return user;
  }

  /**
   * Find user by ID
   */
  async findUserById(userId: string): Promise<UserWithoutPassword | null> {
    // Try cache first
    const cached = await UserCache.get(userId);
    if (cached) {
      return cached as UserWithoutPassword;
    }

    const result = await db.query<UserWithoutPassword>(
      `SELECT id, email, email_verified, created_at, updated_at, subscription_tier, timezone, preferences, last_login_at, login_count
       FROM users 
       WHERE id = $1 AND deleted_at IS NULL`,
      [userId]
    );

    const user = result.rows[0] || null;

    if (user) {
      await UserCache.set(userId, user);
    }

    return user;
  }

  /**
   * Find user by email
   */
  async findUserByEmail(email: string): Promise<UserWithoutPassword | null> {
    const normalizedEmail = email.toLowerCase().trim();

    // Try cache first
    const cachedUserId = await UserCache.getByEmail(normalizedEmail);
    if (cachedUserId) {
      return this.findUserById(cachedUserId);
    }

    const result = await db.query<UserWithoutPassword>(
      `SELECT id, email, email_verified, created_at, updated_at, subscription_tier, timezone, preferences, last_login_at, login_count
       FROM users 
       WHERE email = $1 AND deleted_at IS NULL`,
      [normalizedEmail]
    );

    const user = result.rows[0] || null;

    if (user) {
      await UserCache.set(user.id, user);
      await UserCache.setByEmail(normalizedEmail, user.id);
    }

    return user;
  }

  /**
   * Verify user password
   */
  async verifyPassword(
    email: string,
    password: string
  ): Promise<UserWithoutPassword | null> {
    const result = await db.query<
      { id: string; password_hash: string } & UserWithoutPassword
    >(
      `SELECT id, email, password_hash, email_verified, created_at, updated_at, subscription_tier, timezone, preferences, last_login_at, login_count
       FROM users 
       WHERE email = $1 AND deleted_at IS NULL`,
      [email.toLowerCase().trim()]
    );

    const user = result.rows[0];
    if (!user) {
      return null;
    }

    const isValid = await passwordSecurity.verifyPassword(
      password,
      user.password_hash
    );
    if (!isValid) {
      return null;
    }

    // Return user without password hash
    const { password_hash, ...userWithoutPassword } = user;
    return userWithoutPassword;
  }

  /**
   * Update user information
   */
  async updateUser(
    userId: string,
    updates: UserUpdateInput
  ): Promise<UserWithoutPassword> {
    const fields: string[] = [];
    const values: unknown[] = [];
    let paramIndex = 1;

    // Build dynamic update query
    for (const [key, value] of Object.entries(updates)) {
      if (value !== undefined) {
        const dbColumn = this.camelToSnake(key);
        fields.push(`${dbColumn} = $${paramIndex++}`);
        values.push(typeof value === 'object' ? JSON.stringify(value) : value);
      }
    }

    if (fields.length === 0) {
      throw new Error('No fields to update');
    }

    fields.push(`updated_at = NOW()`);
    values.push(userId);

    const result = await db.query<UserWithoutPassword>(
      `UPDATE users 
       SET ${fields.join(', ')}
       WHERE id = $${paramIndex} AND deleted_at IS NULL
       RETURNING id, email, email_verified, created_at, updated_at, subscription_tier, timezone, preferences, last_login_at, login_count`,
      values
    );

    const user = result.rows[0];
    if (!user) {
      throw new Error('User not found');
    }

    // Update cache
    await UserCache.set(userId, user);
    await UserCache.setByEmail(user.email, userId);

    return user;
  }

  /**
   * Mark email as verified
   */
  async verifyEmail(userId: string): Promise<void> {
    await db.query(
      `UPDATE users SET email_verified = true, updated_at = NOW() WHERE id = $1`,
      [userId]
    );

    // Clear cache to force refresh
    await UserCache.delete(userId);
  }

  /**
   * Update last login
   */
  async updateLastLogin(userId: string): Promise<void> {
    await db.query(
      `UPDATE users 
       SET last_login_at = NOW(), login_count = login_count + 1, updated_at = NOW()
       WHERE id = $1`,
      [userId]
    );

    // Clear cache to force refresh
    await UserCache.delete(userId);
  }

  /**
   * Generate verification token
   */
  generateVerificationToken(
    type: 'email_verification' | 'password_reset' = 'email_verification'
  ): VerificationToken {
    const token = crypto.randomBytes(32).toString('hex');
    // Password reset tokens expire in 1 hour, email verification in 24 hours
    const expiryHours = type === 'password_reset' ? 1 : 24;
    const expiresAt = new Date(Date.now() + expiryHours * 60 * 60 * 1000);

    return {
      token,
      expiresAt,
      type,
    };
  }

  /**
   * Generate password reset token
   */
  generatePasswordResetToken(): VerificationToken {
    const token = crypto.randomBytes(32).toString('hex');
    const expiresAt = new Date(Date.now() + 60 * 60 * 1000); // 1 hour

    return {
      token,
      expiresAt,
      type: 'password_reset',
    };
  }

  /**
   * Store verification token
   */
  async storeVerificationToken(
    userId: string,
    token: VerificationToken
  ): Promise<void> {
    // Store in database
    await db.query(
      `INSERT INTO verification_tokens (user_id, token, token_type, expires_at)
       VALUES ($1, $2, $3, $4)`,
      [userId, token.token, token.type, token.expiresAt]
    );

    // Also store in Redis for faster lookup during verification
    const key = `auth:token:${token.type}:${token.token}`;
    const data = {
      userId,
      expiresAt: token.expiresAt,
      type: token.type,
    };

    const ttlSeconds = Math.floor(
      (token.expiresAt.getTime() - Date.now()) / 1000
    );
    await Cache.set(key, data, ttlSeconds);
  }

  /**
   * Verify and consume verification token
   */
  async verifyToken(
    token: string,
    type: 'email_verification' | 'password_reset'
  ): Promise<string | null> {
    const key = `auth:token:${type}:${token}`;
    const data = await Cache.get<{
      userId: string;
      expiresAt: string;
      type: string;
    }>(key);

    if (!data || data.type !== type) {
      return null;
    }

    const expiresAt = new Date(data.expiresAt);
    if (expiresAt < new Date()) {
      await Cache.delete(key);
      return null;
    }

    // Consume token (delete it from both cache and database)
    await Cache.delete(key);

    // Also delete from database
    await db.query(
      `DELETE FROM verification_tokens WHERE token = $1 AND token_type = $2`,
      [token, type]
    );

    return data.userId;
  }

  /**
   * Delete verification token
   */
  async deleteVerificationToken(token: string): Promise<void> {
    const key = `auth:token:${token}`;
    await Cache.delete(key);
  }

  /**
   * Update password
   */
  async updatePassword(
    userId: string,
    newPassword: string,
    currentUser?: { email: string }
  ): Promise<void> {
    // Validate new password strength
    const passwordValidation = passwordSecurity.validatePasswordStrength(
      newPassword,
      currentUser ? { email: currentUser.email } : undefined
    );
    if (!passwordValidation.isValid) {
      throw new Error(
        `Password requirements not met: ${passwordValidation.feedback.join(', ')}`
      );
    }

    // TODO: Check password history to prevent reuse
    // const previousHashes = await this.getPasswordHistory(userId);
    // const isReused = await passwordSecurity.isPasswordReused(newPassword, previousHashes);
    // if (isReused) {
    //   throw new Error('Cannot reuse a previous password');
    // }

    // Hash new password
    const passwordHash = await passwordSecurity.hashPassword(newPassword);

    await db.query(
      `UPDATE users SET password_hash = $1, updated_at = NOW() WHERE id = $2`,
      [passwordHash, userId]
    );

    // Clear cache
    await UserCache.delete(userId);
  }

  /**
   * Delete user account (soft delete)
   */
  async deleteUser(userId: string): Promise<void> {
    await db.query(
      `UPDATE users SET deleted_at = NOW(), updated_at = NOW() WHERE id = $1`,
      [userId]
    );

    // Clear cache
    await UserCache.delete(userId);
  }

  /**
   * Convert camelCase to snake_case
   */
  private camelToSnake(str: string): string {
    return str.replace(/[A-Z]/g, letter => `_${letter.toLowerCase()}`);
  }
}

// Global user service instance
export const userService = new UserService();
