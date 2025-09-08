import { FastifyRequest } from 'fastify';
import crypto from 'crypto';
import { db as databaseService } from './database';
import { Cache } from '../utils/cache';

export interface DeviceInfo {
  deviceId: string;
  deviceName?: string;
  deviceType?: 'mobile' | 'desktop' | 'tablet' | 'web' | 'unknown';
  deviceFingerprint?: string;
  userAgent?: string;
  ipAddress?: string;
  locationData?: Record<string, any>;
}

export interface DeviceSession {
  id: string;
  userId: string;
  deviceId: string;
  tokenId: string;
  refreshTokenHash?: string;
  deviceName?: string;
  deviceType?: string;
  deviceFingerprint?: string;
  ipAddress?: string;
  userAgent?: string;
  locationData?: Record<string, any>;
  createdAt: Date;
  lastAccessedAt: Date;
  expiresAt: Date;
  revokedAt?: Date;
  isActive: boolean;
  isTrusted: boolean;
  loginMethod: string;
}

export interface SessionActivity {
  id: string;
  sessionId: string;
  userId: string;
  activityType: 'login' | 'logout' | 'refresh' | 'access' | 'revoke';
  endpoint: string;
  ipAddress: string;
  userAgent: string;
  details: Record<string, any>;
  success: boolean;
  errorMessage?: string;
  createdAt: Date;
}

export class DeviceSessionService {
  /**
   * Extract device information from request
   */
  extractDeviceInfo(request: FastifyRequest, deviceId?: string): DeviceInfo {
    const userAgent = request.headers['user-agent'] || '';
    const ipAddress = request.ip;

    // Generate device ID if not provided
    const finalDeviceId =
      deviceId || this.generateDeviceId(userAgent, ipAddress);

    // Determine device type from user agent
    const deviceType = this.detectDeviceType(userAgent);

    // Generate device fingerprint
    const deviceFingerprint = this.generateDeviceFingerprint(
      userAgent,
      request.headers
    );

    return {
      deviceId: finalDeviceId,
      deviceType,
      deviceFingerprint,
      userAgent,
      ipAddress,
      locationData: {}, // TODO: Implement GeoIP lookup
    };
  }

  /**
   * Create a new device session
   */
  async createSession(
    userId: string,
    tokenId: string,
    deviceInfo: DeviceInfo,
    expiresAt: Date,
    refreshTokenHash?: string,
    loginMethod: string = 'password'
  ): Promise<DeviceSession> {
    const query = `
      INSERT INTO device_sessions (
        user_id, device_id, token_id, refresh_token_hash,
        device_name, device_type, device_fingerprint,
        ip_address, user_agent, location_data,
        expires_at, login_method
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
      RETURNING *
    `;

    const result = await databaseService.query(query, [
      userId,
      deviceInfo.deviceId,
      tokenId,
      refreshTokenHash,
      deviceInfo.deviceName,
      deviceInfo.deviceType,
      deviceInfo.deviceFingerprint,
      deviceInfo.ipAddress,
      deviceInfo.userAgent,
      JSON.stringify(deviceInfo.locationData || {}),
      expiresAt,
      loginMethod,
    ]);

    const session = this.mapDatabaseRowToSession(result.rows[0]);

    // Log session creation
    await this.logActivity(
      session.id,
      userId,
      'login',
      {
        deviceId: deviceInfo.deviceId,
        deviceType: deviceInfo.deviceType,
        loginMethod,
      },
      deviceInfo.ipAddress,
      deviceInfo.userAgent
    );

    return session;
  }

  /**
   * Get session by token ID
   */
  async getSessionByTokenId(tokenId: string): Promise<DeviceSession | null> {
    const query = `
      SELECT * FROM device_sessions
      WHERE token_id = $1 AND is_active = true AND expires_at > NOW()
    `;

    const result = await databaseService.query(query, [tokenId]);
    return result.rows.length > 0
      ? this.mapDatabaseRowToSession(result.rows[0])
      : null;
  }

  /**
   * Get all active sessions for a user
   */
  async getUserSessions(userId: string): Promise<DeviceSession[]> {
    const query = `
      SELECT * FROM device_sessions
      WHERE user_id = $1 AND is_active = true AND expires_at > NOW()
      ORDER BY last_accessed_at DESC
    `;

    const result = await databaseService.query(query, [userId]);
    return result.rows.map(row => this.mapDatabaseRowToSession(row));
  }

  /**
   * Update session last accessed time
   */
  async updateLastAccessed(tokenId: string): Promise<void> {
    const query = `
      UPDATE device_sessions
      SET last_accessed_at = NOW()
      WHERE token_id = $1 AND is_active = true
    `;

    await databaseService.query(query, [tokenId]);
  }

  /**
   * Revoke a specific session
   */
  async revokeSession(sessionId: string, userId: string): Promise<boolean> {
    const query = `
      UPDATE device_sessions
      SET is_active = false, revoked_at = NOW()
      WHERE id = $1 AND user_id = $2 AND is_active = true
      RETURNING id, token_id
    `;

    const result = await databaseService.query(query, [sessionId, userId]);

    if (result.rows.length > 0) {
      const { token_id } = result.rows[0];

      // Log session revocation
      await this.logActivity(sessionId, userId, 'revoke', {
        reason: 'user_revoked',
      });

      // Blacklist the token
      await this.blacklistToken(token_id);

      return true;
    }

    return false;
  }

  /**
   * Revoke session by token ID
   */
  async revokeSessionByTokenId(tokenId: string): Promise<void> {
    const query = `
      UPDATE device_sessions
      SET is_active = false, revoked_at = NOW()
      WHERE token_id = $1 AND is_active = true
      RETURNING id, user_id
    `;

    const result = await databaseService.query(query, [tokenId]);

    if (result.rows.length > 0) {
      const { id, user_id } = result.rows[0];

      // Log session revocation
      await this.logActivity(id, user_id, 'logout', {
        reason: 'logout',
      });
    }

    // Blacklist the token
    await this.blacklistToken(tokenId);
  }

  /**
   * Revoke all sessions for a user
   */
  async revokeAllUserSessions(
    userId: string,
    excludeTokenId?: string
  ): Promise<number> {
    let query = `
      UPDATE device_sessions
      SET is_active = false, revoked_at = NOW()
      WHERE user_id = $1 AND is_active = true
    `;
    const params = [userId];

    if (excludeTokenId) {
      query += ` AND token_id != $2`;
      params.push(excludeTokenId);
    }

    query += ` RETURNING id, token_id`;

    const result = await databaseService.query(query, params);

    // Blacklist all tokens and log activities
    for (const row of result.rows) {
      await this.blacklistToken(row.token_id);
      await this.logActivity(row.id, userId, 'revoke', {
        reason: 'all_sessions_revoked',
      });
    }

    return result.rows.length;
  }

  /**
   * Revoke all sessions for a specific device
   */
  async revokeDeviceSessions(
    userId: string,
    deviceId: string
  ): Promise<number> {
    const query = `
      UPDATE device_sessions
      SET is_active = false, revoked_at = NOW()
      WHERE user_id = $1 AND device_id = $2 AND is_active = true
      RETURNING id, token_id
    `;

    const result = await databaseService.query(query, [userId, deviceId]);

    // Blacklist all tokens and log activities
    for (const row of result.rows) {
      await this.blacklistToken(row.token_id);
      await this.logActivity(row.id, userId, 'revoke', {
        reason: 'device_sessions_revoked',
        deviceId,
      });
    }

    return result.rows.length;
  }

  /**
   * Clean up expired sessions
   */
  async cleanupExpiredSessions(): Promise<number> {
    const query = `
      UPDATE device_sessions
      SET is_active = false, revoked_at = NOW()
      WHERE expires_at < NOW() AND is_active = true
      RETURNING id, user_id, token_id
    `;

    const result = await databaseService.query(query);

    // Blacklist expired tokens
    for (const row of result.rows) {
      await this.blacklistToken(row.token_id);
      await this.logActivity(row.id, row.user_id, 'revoke', {
        reason: 'expired',
      });
    }

    return result.rows.length;
  }

  /**
   * Mark device as trusted
   */
  async markDeviceAsTrusted(
    userId: string,
    deviceId: string
  ): Promise<boolean> {
    const query = `
      UPDATE device_sessions
      SET is_trusted = true
      WHERE user_id = $1 AND device_id = $2
      RETURNING id
    `;

    const result = await databaseService.query(query, [userId, deviceId]);
    return result.rows.length > 0;
  }

  /**
   * Log session activity
   */
  async logActivity(
    sessionId: string,
    userId: string,
    activityType: SessionActivity['activityType'],
    details?: Record<string, any>,
    ipAddress?: string,
    userAgent?: string,
    endpoint?: string,
    success: boolean = true,
    errorMessage?: string
  ): Promise<void> {
    const query = `
      INSERT INTO session_activities (
        session_id, user_id, activity_type, endpoint,
        ip_address, user_agent, details, success, error_message
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
    `;

    await databaseService.query(query, [
      sessionId,
      userId,
      activityType,
      endpoint,
      ipAddress,
      userAgent,
      JSON.stringify(details || {}),
      success,
      errorMessage,
    ]);
  }

  /**
   * Get session activities for audit
   */
  async getSessionActivities(
    userId: string,
    limit: number = 50,
    offset: number = 0
  ): Promise<SessionActivity[]> {
    const query = `
      SELECT sa.*, ds.device_id, ds.device_name
      FROM session_activities sa
      JOIN device_sessions ds ON sa.session_id = ds.id
      WHERE sa.user_id = $1
      ORDER BY sa.created_at DESC
      LIMIT $2 OFFSET $3
    `;

    const result = await databaseService.query(query, [userId, limit, offset]);
    return result.rows.map(row => this.mapDatabaseRowToActivity(row));
  }

  /**
   * Generate device ID from user agent and IP
   */
  private generateDeviceId(userAgent: string, ipAddress: string): string {
    const data = `${userAgent}:${ipAddress}`;
    return crypto
      .createHash('sha256')
      .update(data)
      .digest('hex')
      .substring(0, 32);
  }

  /**
   * Detect device type from user agent
   */
  private detectDeviceType(userAgent: string): DeviceInfo['deviceType'] {
    const ua = userAgent.toLowerCase();

    if (
      ua.includes('mobile') ||
      ua.includes('android') ||
      ua.includes('iphone')
    ) {
      return 'mobile';
    }
    if (ua.includes('tablet') || ua.includes('ipad')) {
      return 'tablet';
    }
    if (ua.includes('electron') || ua.includes('desktop')) {
      return 'desktop';
    }
    if (
      ua.includes('mozilla') ||
      ua.includes('chrome') ||
      ua.includes('safari') ||
      ua.includes('firefox')
    ) {
      return 'web';
    }

    return 'unknown';
  }

  /**
   * Generate device fingerprint
   */
  private generateDeviceFingerprint(
    userAgent: string,
    headers: Record<string, any>
  ): string {
    const fingerprintData = {
      userAgent,
      acceptLanguage: headers['accept-language'],
      acceptEncoding: headers['accept-encoding'],
      accept: headers['accept'],
    };

    const data = JSON.stringify(fingerprintData);
    return crypto.createHash('sha256').update(data).digest('hex');
  }

  /**
   * Blacklist token in cache
   */
  private async blacklistToken(tokenId: string): Promise<void> {
    const key = `auth:blacklist:${tokenId}`;
    // Store blacklist entry with TTL of 30 days
    await Cache.set(key, true, 30 * 24 * 60 * 60);
  }

  /**
   * Map database row to DeviceSession object
   */
  private mapDatabaseRowToSession(row: any): DeviceSession {
    return {
      id: row.id,
      userId: row.user_id,
      deviceId: row.device_id,
      tokenId: row.token_id,
      refreshTokenHash: row.refresh_token_hash,
      deviceName: row.device_name,
      deviceType: row.device_type,
      deviceFingerprint: row.device_fingerprint,
      ipAddress: row.ip_address,
      userAgent: row.user_agent,
      locationData: row.location_data,
      createdAt: new Date(row.created_at),
      lastAccessedAt: new Date(row.last_accessed_at),
      expiresAt: new Date(row.expires_at),
      revokedAt: row.revoked_at ? new Date(row.revoked_at) : undefined,
      isActive: row.is_active,
      isTrusted: row.is_trusted,
      loginMethod: row.login_method,
    };
  }

  /**
   * Map database row to SessionActivity object
   */
  private mapDatabaseRowToActivity(row: any): SessionActivity {
    return {
      id: row.id,
      sessionId: row.session_id,
      userId: row.user_id,
      activityType: row.activity_type,
      endpoint: row.endpoint,
      ipAddress: row.ip_address,
      userAgent: row.user_agent,
      details: row.details,
      success: row.success,
      errorMessage: row.error_message,
      createdAt: new Date(row.created_at),
    };
  }
}

// Global device session service instance
export const deviceSessionService = new DeviceSessionService();
