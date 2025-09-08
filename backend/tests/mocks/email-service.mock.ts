import { emailService } from '../../src/services/email';

/**
 * Mock email service for testing
 * Tracks all email operations for verification in tests
 */
export class EmailServiceMock {
  private static sentEmails: EmailRecord[] = [];
  private static shouldFailSending = false;
  private static originalService: any;

  static init() {
    // Store original service methods
    this.originalService = {
      sendEmailVerification: emailService.sendEmailVerification,
      sendPasswordReset: emailService.sendPasswordReset,
    };

    // Mock the email service methods
    emailService.sendEmailVerification = jest
      .fn()
      .mockImplementation(async (email: string, token: string) => {
        if (this.shouldFailSending) {
          return false;
        }

        this.sentEmails.push({
          type: 'email_verification',
          to: email,
          token: token,
          sentAt: new Date(),
        });

        return true;
      });

    emailService.sendPasswordReset = jest
      .fn()
      .mockImplementation(async (email: string, token: string) => {
        if (this.shouldFailSending) {
          return false;
        }

        this.sentEmails.push({
          type: 'password_reset',
          to: email,
          token: token,
          sentAt: new Date(),
        });

        return true;
      });
  }

  /**
   * Reset mock state
   */
  static reset() {
    this.sentEmails = [];
    this.shouldFailSending = false;
    jest.clearAllMocks();
  }

  /**
   * Restore original email service
   */
  static restore() {
    if (this.originalService) {
      emailService.sendEmailVerification =
        this.originalService.sendEmailVerification;
      emailService.sendPasswordReset = this.originalService.sendPasswordReset;
    }
    this.reset();
  }

  /**
   * Get all sent emails
   */
  static getSentEmails(): EmailRecord[] {
    return [...this.sentEmails];
  }

  /**
   * Get sent emails of a specific type
   */
  static getEmailsByType(
    type: 'email_verification' | 'password_reset'
  ): EmailRecord[] {
    return this.sentEmails.filter(email => email.type === type);
  }

  /**
   * Get sent emails to a specific address
   */
  static getEmailsToAddress(email: string): EmailRecord[] {
    return this.sentEmails.filter(emailRecord => emailRecord.to === email);
  }

  /**
   * Get the last sent email
   */
  static getLastEmail(): EmailRecord | null {
    return this.sentEmails.length > 0
      ? this.sentEmails[this.sentEmails.length - 1]
      : null;
  }

  /**
   * Get the last email verification sent to an address
   */
  static getLastVerificationEmail(email: string): EmailRecord | undefined {
    const emails = this.getEmailsToAddress(email).filter(
      e => e.type === 'email_verification'
    );
    return emails.length > 0 ? emails[emails.length - 1] : undefined;
  }

  /**
   * Get the last password reset email sent to an address
   */
  static getLastPasswordResetEmail(email: string): EmailRecord | null {
    const emails = this.getEmailsToAddress(email).filter(
      e => e.type === 'password_reset'
    );
    return emails.length > 0 ? emails[emails.length - 1] : null;
  }

  /**
   * Check if an email was sent
   */
  static wasEmailSent(
    email: string,
    type?: 'email_verification' | 'password_reset'
  ): boolean {
    const emails = this.getEmailsToAddress(email);
    if (!type) {
      return emails.length > 0;
    }
    return emails.some(e => e.type === type);
  }

  /**
   * Get the count of emails sent
   */
  static getEmailCount(): number {
    return this.sentEmails.length;
  }

  /**
   * Get the count of emails sent to a specific address
   */
  static getEmailCountToAddress(email: string): number {
    return this.getEmailsToAddress(email).length;
  }

  /**
   * Get the count of emails of a specific type
   */
  static getEmailCountByType(
    type: 'email_verification' | 'password_reset'
  ): number {
    return this.getEmailsByType(type).length;
  }

  /**
   * Simulate email sending failure
   */
  static simulateFailure(shouldFail = true) {
    this.shouldFailSending = shouldFail;
  }

  /**
   * Check if email service methods were called
   */
  static getCallCounts() {
    return {
      sendEmailVerification: (emailService.sendEmailVerification as jest.Mock)
        .mock.calls.length,
      sendPasswordReset: (emailService.sendPasswordReset as jest.Mock).mock
        .calls.length,
    };
  }

  /**
   * Get the arguments of the last call to sendEmailVerification
   */
  static getLastVerificationCall(): [string, string] | null {
    const mock = emailService.sendEmailVerification as jest.Mock;
    const calls = mock.mock.calls;
    return calls.length > 0 ? calls[calls.length - 1] : null;
  }

  /**
   * Get the arguments of the last call to sendPasswordReset
   */
  static getLastPasswordResetCall(): [string, string] | null {
    const mock = emailService.sendPasswordReset as jest.Mock;
    const calls = mock.mock.calls;
    return calls.length > 0 ? calls[calls.length - 1] : null;
  }
}

interface EmailRecord {
  type: 'email_verification' | 'password_reset';
  to: string;
  token: string;
  sentAt: Date;
}

// Auto-initialize the mock when imported
EmailServiceMock.init();
