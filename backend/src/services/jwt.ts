import jwt, { SignOptions } from 'jsonwebtoken';
import crypto from 'crypto';
import { config } from '../config';
import { Cache } from '../utils/cache';
import { deviceSessionService, DeviceInfo } from './device-session';

export interface TokenPayload {
  userId: string;
  email: string;
  subscriptionTier: string;
  deviceId?: string;
  tokenId: string; // Unique token identifier for blacklisting
}

export interface AccessTokenPayload extends TokenPayload {
  type: 'access';
}

export interface RefreshTokenPayload extends TokenPayload {
  type: 'refresh';
}

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
  refreshExpiresIn: number;
}

export interface DecodedToken {
  payload: TokenPayload;
  isValid: boolean;
  isExpired: boolean;
  error?: string;
}

export class JWTService {
  private accessTokenSecret: string;
  private refreshTokenSecret: string;
  private accessTokenExpiry: string;
  private refreshTokenExpiry: string;

  constructor() {
    this.accessTokenSecret = config.JWT_SECRET;
    this.refreshTokenSecret = config.JWT_REFRESH_SECRET || config.JWT_SECRET;
    this.accessTokenExpiry = config.JWT_EXPIRES_IN;
    this.refreshTokenExpiry = config.JWT_REFRESH_EXPIRES_IN;
  }

  /**
   * Generate access and refresh token pair
   */
  async generateTokenPair(
    payload: {
      userId: string;
      email: string;
      subscriptionTier: string;
      deviceId?: string;
    },
    deviceInfo?: DeviceInfo
  ): Promise<TokenPair> {
    const tokenId = this.generateTokenId();

    // Create access token payload
    const accessPayload: AccessTokenPayload = {
      ...payload,
      type: 'access',
      tokenId,
    };

    // Create refresh token payload
    const refreshPayload: RefreshTokenPayload = {
      ...payload,
      type: 'refresh',
      tokenId,
    };

    // Generate tokens
    const accessToken = jwt.sign(accessPayload, this.accessTokenSecret, {
      expiresIn: this.accessTokenExpiry as string,
      issuer: 'mlog',
      audience: 'mlog-api',
    } as SignOptions);

    const refreshToken = jwt.sign(refreshPayload, this.refreshTokenSecret, {
      expiresIn: this.refreshTokenExpiry as string,
      issuer: 'mlog',
      audience: 'mlog-api',
    } as SignOptions);

    // Store refresh token in cache for validation
    await this.storeRefreshToken(tokenId, payload.userId, payload.deviceId);

    const expiresIn = this.parseExpiry(this.accessTokenExpiry);
    const refreshExpiresIn = this.parseExpiry(this.refreshTokenExpiry);

    // Create device session if device info provided
    if (deviceInfo) {
      const expiresAt = new Date(Date.now() + refreshExpiresIn * 1000);
      const refreshTokenHash = crypto
        .createHash('sha256')
        .update(refreshToken)
        .digest('hex');

      await deviceSessionService.createSession(
        payload.userId,
        tokenId,
        deviceInfo,
        expiresAt,
        refreshTokenHash
      );
    }

    return {
      accessToken,
      refreshToken,
      expiresIn,
      refreshExpiresIn,
    };
  }

  /**
   * Verify and decode access token
   */
  async verifyAccessToken(token: string): Promise<DecodedToken> {
    try {
      const decoded = jwt.verify(token, this.accessTokenSecret, {
        issuer: 'mlog',
        audience: 'mlog-api',
      }) as AccessTokenPayload;

      if (decoded.type !== 'access') {
        return {
          payload: decoded,
          isValid: false,
          isExpired: false,
          error: 'Invalid token type',
        };
      }

      // Check if token is blacklisted
      const isBlacklisted = await this.isTokenBlacklisted(decoded.tokenId);
      if (isBlacklisted) {
        return {
          payload: decoded,
          isValid: false,
          isExpired: false,
          error: 'Token has been revoked',
        };
      }

      return {
        payload: decoded,
        isValid: true,
        isExpired: false,
      };
    } catch (error) {
      if (error instanceof jwt.TokenExpiredError) {
        try {
          const decoded = jwt.decode(token) as AccessTokenPayload;
          return {
            payload: decoded,
            isValid: false,
            isExpired: true,
            error: 'Token expired',
          };
        } catch {
          return {
            payload: {} as TokenPayload,
            isValid: false,
            isExpired: true,
            error: 'Token expired and malformed',
          };
        }
      }

      return {
        payload: {} as TokenPayload,
        isValid: false,
        isExpired: false,
        error: error instanceof Error ? error.message : 'Invalid token',
      };
    }
  }

  /**
   * Verify and decode refresh token
   */
  async verifyRefreshToken(token: string): Promise<DecodedToken> {
    try {
      const decoded = jwt.verify(token, this.refreshTokenSecret, {
        issuer: 'mlog',
        audience: 'mlog-api',
      }) as RefreshTokenPayload;

      if (decoded.type !== 'refresh') {
        return {
          payload: decoded,
          isValid: false,
          isExpired: false,
          error: 'Invalid token type',
        };
      }

      // Check if token is blacklisted
      const isBlacklisted = await this.isTokenBlacklisted(decoded.tokenId);
      if (isBlacklisted) {
        return {
          payload: decoded,
          isValid: false,
          isExpired: false,
          error: 'Refresh token has been revoked',
        };
      }

      // Check if refresh token exists in our store
      const isStored = await this.isRefreshTokenStored(decoded.tokenId);
      if (!isStored) {
        return {
          payload: decoded,
          isValid: false,
          isExpired: false,
          error: 'Refresh token not found or has been revoked',
        };
      }

      return {
        payload: decoded,
        isValid: true,
        isExpired: false,
      };
    } catch (error) {
      if (error instanceof jwt.TokenExpiredError) {
        try {
          const decoded = jwt.decode(token) as RefreshTokenPayload;
          // Remove expired refresh token from store
          if (decoded.tokenId) {
            await this.revokeRefreshToken(decoded.tokenId);
          }
          return {
            payload: decoded,
            isValid: false,
            isExpired: true,
            error: 'Refresh token expired',
          };
        } catch {
          return {
            payload: {} as TokenPayload,
            isValid: false,
            isExpired: true,
            error: 'Refresh token expired and malformed',
          };
        }
      }

      return {
        payload: {} as TokenPayload,
        isValid: false,
        isExpired: false,
        error: error instanceof Error ? error.message : 'Invalid refresh token',
      };
    }
  }

  /**
   * Refresh access token using refresh token
   */
  async refreshAccessToken(refreshToken: string): Promise<TokenPair | null> {
    const refreshResult = await this.verifyRefreshToken(refreshToken);

    if (!refreshResult.isValid) {
      return null;
    }

    const { userId, email, subscriptionTier, deviceId } = refreshResult.payload;

    // Revoke old refresh token
    await this.revokeRefreshToken(refreshResult.payload.tokenId);

    // Generate new token pair
    return this.generateTokenPair({
      userId,
      email,
      subscriptionTier,
      deviceId,
    });
  }

  /**
   * Blacklist a token (for logout)
   */
  async blacklistToken(tokenId: string): Promise<void> {
    const key = `auth:blacklist:${tokenId}`;
    // Store blacklist entry with TTL matching max token expiry
    const maxExpiry = Math.max(
      this.parseExpiry(this.accessTokenExpiry),
      this.parseExpiry(this.refreshTokenExpiry)
    );
    await Cache.set(key, true, maxExpiry);

    // Also revoke the refresh token from cache
    await this.revokeRefreshToken(tokenId);

    // Also revoke the device session
    await deviceSessionService.revokeSessionByTokenId(tokenId);
  }

  /**
   * Check if token is blacklisted
   */
  async isTokenBlacklisted(tokenId: string): Promise<boolean> {
    const key = `auth:blacklist:${tokenId}`;
    return Cache.exists(key);
  }

  /**
   * Store refresh token information
   */
  private async storeRefreshToken(
    tokenId: string,
    userId: string,
    deviceId?: string
  ): Promise<void> {
    const key = `auth:refresh:${tokenId}`;
    const data = {
      userId,
      deviceId,
      createdAt: new Date(),
    };

    const ttl = this.parseExpiry(this.refreshTokenExpiry);
    await Cache.set(key, data, ttl);
  }

  /**
   * Check if refresh token is stored
   */
  private async isRefreshTokenStored(tokenId: string): Promise<boolean> {
    const key = `auth:refresh:${tokenId}`;
    return Cache.exists(key);
  }

  /**
   * Revoke refresh token
   */
  async revokeRefreshToken(tokenId: string): Promise<void> {
    const key = `auth:refresh:${tokenId}`;
    await Cache.delete(key);
  }

  /**
   * Revoke all tokens for a user (logout from all devices)
   */
  async revokeAllUserTokens(userId: string): Promise<void> {
    // Use device session service to revoke all sessions
    await deviceSessionService.revokeAllUserSessions(userId);
  }

  /**
   * Revoke all tokens for a specific device
   */
  async revokeDeviceTokens(userId: string, deviceId: string): Promise<void> {
    // Use device session service to revoke device sessions
    await deviceSessionService.revokeDeviceSessions(userId, deviceId);
  }

  /**
   * Generate unique token identifier
   */
  private generateTokenId(): string {
    return crypto.randomBytes(16).toString('hex');
  }

  /**
   * Parse expiry string to seconds
   */
  private parseExpiry(expiry: string): number {
    const match = expiry.match(/^(\d+)([smhd])$/);
    if (!match) {
      throw new Error(`Invalid expiry format: ${expiry}`);
    }

    const value = parseInt(match[1], 10);
    const unit = match[2];

    switch (unit) {
      case 's':
        return value;
      case 'm':
        return value * 60;
      case 'h':
        return value * 60 * 60;
      case 'd':
        return value * 60 * 60 * 24;
      default:
        throw new Error(`Invalid expiry unit: ${unit}`);
    }
  }

  /**
   * Get token information for debugging/admin
   */
  async getTokenInfo(token: string): Promise<{
    type: 'access' | 'refresh';
    payload: any;
    isValid: boolean;
    expiresAt: Date;
  } | null> {
    try {
      const decoded = jwt.decode(token, { complete: true });
      if (!decoded || typeof decoded === 'string') {
        return null;
      }

      const payload = decoded.payload as TokenPayload;
      const expiresAt = new Date((decoded.payload as any).exp * 1000);

      return {
        type: (payload as any).type as 'access' | 'refresh',
        payload,
        isValid: expiresAt > new Date(),
        expiresAt,
      };
    } catch {
      return null;
    }
  }
}

// Global JWT service instance
export const jwtService = new JWTService();
