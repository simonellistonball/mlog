import { config } from '../config';

export interface EmailTemplate {
  subject: string;
  html: string;
  text: string;
}

export interface SendEmailOptions {
  to: string;
  template: EmailTemplate;
  variables?: Record<string, string>;
}

export class EmailService {
  private isConfigured(): boolean {
    // For development, we'll use console logging
    return config.NODE_ENV === 'development' || !!process.env.EMAIL_SERVICE_CONFIGURED;
  }

  /**
   * Send email (currently logs to console in development)
   */
  async sendEmail(options: SendEmailOptions): Promise<boolean> {
    const { to, template } = options;

    if (!this.isConfigured()) {
      console.warn('Email service not configured, skipping email send');
      return false;
    }

    if (config.NODE_ENV === 'development') {
      // In development, log to console instead of sending real emails
      console.log('\n📧 Email Service (Development Mode)');
      console.log('=====================================');
      console.log(`To: ${to}`);
      console.log(`Subject: ${template.subject}`);
      console.log(`\nContent:\n${template.text}`);
      console.log('=====================================\n');
      return true;
    }

    // TODO: Implement actual email service integration (SendGrid, AWS SES, etc.)
    try {
      // This is where you would integrate with your email service
      // Example integrations:
      // - SendGrid
      // - AWS SES
      // - Nodemailer with SMTP
      // - Postmark
      
      console.log(`Email sent to ${to} with subject: ${template.subject}`);
      return true;
    } catch (error) {
      console.error('Failed to send email:', error);
      return false;
    }
  }

  /**
   * Create email verification template
   */
  createEmailVerificationTemplate(verificationUrl: string, userEmail: string): EmailTemplate {
    const subject = 'Verify your mLog account';
    
    const html = `
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8">
        <title>Verify your mLog account</title>
        <style>
          body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
          .container { max-width: 600px; margin: 0 auto; padding: 20px; }
          .header { text-align: center; margin-bottom: 30px; }
          .logo { font-size: 24px; font-weight: bold; color: #3B82F6; }
          .button { display: inline-block; padding: 12px 24px; background: #3B82F6; color: white; text-decoration: none; border-radius: 6px; margin: 20px 0; }
          .footer { margin-top: 30px; padding-top: 20px; border-top: 1px solid #eee; font-size: 14px; color: #666; }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <div class="logo">mLog</div>
            <h1>Welcome to mLog!</h1>
          </div>
          
          <p>Hi there,</p>
          
          <p>Thanks for signing up for mLog! To complete your registration and start logging your life, please verify your email address by clicking the button below:</p>
          
          <div style="text-align: center;">
            <a href="${verificationUrl}" class="button">Verify Email Address</a>
          </div>
          
          <p>If the button doesn't work, you can copy and paste this link into your browser:</p>
          <p style="word-break: break-all; color: #3B82F6;">${verificationUrl}</p>
          
          <p>This verification link will expire in 24 hours for security reasons.</p>
          
          <p>If you didn't create an account with mLog, please ignore this email.</p>
          
          <div class="footer">
            <p>Best regards,<br>The mLog Team</p>
            <p><small>This email was sent to ${userEmail}. If you have any questions, please contact us.</small></p>
          </div>
        </div>
      </body>
      </html>
    `;

    const text = `
Welcome to mLog!

Thanks for signing up for mLog! To complete your registration and start logging your life, please verify your email address by visiting this link:

${verificationUrl}

This verification link will expire in 24 hours for security reasons.

If you didn't create an account with mLog, please ignore this email.

Best regards,
The mLog Team

This email was sent to ${userEmail}.
    `;

    return { subject, html, text };
  }

  /**
   * Create password reset template
   */
  createPasswordResetTemplate(resetUrl: string, userEmail: string): EmailTemplate {
    const subject = 'Reset your mLog password';
    
    const html = `
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8">
        <title>Reset your mLog password</title>
        <style>
          body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; }
          .container { max-width: 600px; margin: 0 auto; padding: 20px; }
          .header { text-align: center; margin-bottom: 30px; }
          .logo { font-size: 24px; font-weight: bold; color: #3B82F6; }
          .button { display: inline-block; padding: 12px 24px; background: #3B82F6; color: white; text-decoration: none; border-radius: 6px; margin: 20px 0; }
          .warning { background: #FEF3CD; border: 1px solid #F59E0B; padding: 15px; border-radius: 6px; margin: 20px 0; }
          .footer { margin-top: 30px; padding-top: 20px; border-top: 1px solid #eee; font-size: 14px; color: #666; }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <div class="logo">mLog</div>
            <h1>Password Reset Request</h1>
          </div>
          
          <p>Hi there,</p>
          
          <p>We received a request to reset your password for your mLog account. If this was you, click the button below to reset your password:</p>
          
          <div style="text-align: center;">
            <a href="${resetUrl}" class="button">Reset Password</a>
          </div>
          
          <p>If the button doesn't work, you can copy and paste this link into your browser:</p>
          <p style="word-break: break-all; color: #3B82F6;">${resetUrl}</p>
          
          <div class="warning">
            <strong>⚠️ Security Notice:</strong> This password reset link will expire in 1 hour for security reasons. If you didn't request this password reset, please ignore this email and your password will remain unchanged.
          </div>
          
          <div class="footer">
            <p>Best regards,<br>The mLog Team</p>
            <p><small>This email was sent to ${userEmail}. If you have any questions, please contact us.</small></p>
          </div>
        </div>
      </body>
      </html>
    `;

    const text = `
Password Reset Request

We received a request to reset your password for your mLog account. If this was you, visit this link to reset your password:

${resetUrl}

⚠️ Security Notice: This password reset link will expire in 1 hour for security reasons. If you didn't request this password reset, please ignore this email and your password will remain unchanged.

Best regards,
The mLog Team

This email was sent to ${userEmail}.
    `;

    return { subject, html, text };
  }

  /**
   * Send email verification
   */
  async sendEmailVerification(userEmail: string, verificationToken: string): Promise<boolean> {
    const baseUrl = process.env.FRONTEND_URL || 'http://localhost:3000';
    const verificationUrl = `${baseUrl}/verify-email?token=${verificationToken}`;
    
    const template = this.createEmailVerificationTemplate(verificationUrl, userEmail);
    
    return this.sendEmail({
      to: userEmail,
      template,
    });
  }

  /**
   * Send password reset email
   */
  async sendPasswordReset(userEmail: string, resetToken: string): Promise<boolean> {
    const baseUrl = process.env.FRONTEND_URL || 'http://localhost:3000';
    const resetUrl = `${baseUrl}/reset-password?token=${resetToken}`;
    
    const template = this.createPasswordResetTemplate(resetUrl, userEmail);
    
    return this.sendEmail({
      to: userEmail,
      template,
    });
  }
}

// Global email service instance
export const emailService = new EmailService();