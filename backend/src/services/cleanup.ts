import { deviceSessionService } from './device-session';

export class CleanupService {
  private isRunning = false;
  private intervalId?: NodeJS.Timeout;

  /**
   * Start the cleanup service with scheduled tasks
   */
  start(): void {
    if (this.isRunning) {
      console.log('Cleanup service already running');
      return;
    }

    this.isRunning = true;
    console.log('Starting cleanup service...');

    // Run cleanup every hour
    this.intervalId = setInterval(async () => {
      await this.runCleanupTasks();
    }, 60 * 60 * 1000); // 1 hour

    // Run initial cleanup after 1 minute
    setTimeout(async () => {
      await this.runCleanupTasks();
    }, 60 * 1000);
  }

  /**
   * Stop the cleanup service
   */
  stop(): void {
    if (this.intervalId) {
      clearInterval(this.intervalId);
      this.intervalId = undefined;
    }
    this.isRunning = false;
    console.log('Cleanup service stopped');
  }

  /**
   * Run all cleanup tasks
   */
  async runCleanupTasks(): Promise<void> {
    console.log('Running cleanup tasks...');

    try {
      // Cleanup expired device sessions
      const expiredSessions = await deviceSessionService.cleanupExpiredSessions();
      if (expiredSessions > 0) {
        console.log(`Cleaned up ${expiredSessions} expired device sessions`);
      }

      // Note: Redis automatically handles TTL expiration for rate limit keys
      // so we don't need to manually clean those up

      console.log('Cleanup tasks completed successfully');
    } catch (error) {
      console.error('Error running cleanup tasks:', error);
    }
  }

  /**
   * Get cleanup service status
   */
  getStatus(): { isRunning: boolean; nextRun?: Date } {
    return {
      isRunning: this.isRunning,
      nextRun: this.isRunning ? new Date(Date.now() + 60 * 60 * 1000) : undefined,
    };
  }
}

// Global cleanup service instance
export const cleanupService = new CleanupService();