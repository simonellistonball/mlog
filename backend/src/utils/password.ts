import bcrypt from 'bcryptjs';
import crypto from 'crypto';

/**
 * Password security utilities following OWASP guidelines
 */

export interface PasswordStrengthResult {
  score: number; // 0-4, where 4 is strongest
  feedback: string[];
  isValid: boolean;
}

export interface PasswordConfig {
  minLength: number;
  maxLength: number;
  requireUppercase: boolean;
  requireLowercase: boolean;
  requireNumbers: boolean;
  requireSpecialChars: boolean;
  preventCommonPasswords: boolean;
  preventUserInfoInPassword: boolean;
}

// Default password configuration
export const DEFAULT_PASSWORD_CONFIG: PasswordConfig = {
  minLength: 8,
  maxLength: 128,
  requireUppercase: true,
  requireLowercase: true,
  requireNumbers: true,
  requireSpecialChars: true,
  preventCommonPasswords: true,
  preventUserInfoInPassword: true,
};

// Common weak passwords to reject
const COMMON_PASSWORDS = new Set([
  'password', '123456', '123456789', 'qwerty', 'abc123', 'password123',
  'admin', 'letmein', 'welcome', 'monkey', '1234567890', 'password1',
  'qwerty123', 'welcome123', 'admin123', '12345678', 'iloveyou',
  'password12', 'qwertyuiop', 'sunshine', 'princess', 'football',
]);

// Special characters that are allowed
const SPECIAL_CHARS = /[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>\/?~`]/;

export class PasswordSecurity {
  private config: PasswordConfig;

  constructor(config: PasswordConfig = DEFAULT_PASSWORD_CONFIG) {
    this.config = config;
  }

  /**
   * Hash password using bcrypt with appropriate salt rounds
   */
  async hashPassword(password: string): Promise<string> {
    // Use 12 rounds for good security/performance balance
    return bcrypt.hash(password, 12);
  }

  /**
   * Verify password against hash with timing attack prevention
   */
  async verifyPassword(password: string, hash: string): Promise<boolean> {
    try {
      // Always run bcrypt.compare to prevent timing attacks
      // even if the hash looks invalid
      const result = await bcrypt.compare(password, hash);
      
      // Add small random delay to prevent timing analysis
      await this.addRandomDelay();
      
      return result;
    } catch (error) {
      // Add delay even on error to prevent timing analysis
      await this.addRandomDelay();
      return false;
    }
  }

  /**
   * Validate password strength and requirements
   */
  validatePasswordStrength(password: string, userInfo?: {
    email?: string;
    name?: string;
  }): PasswordStrengthResult {
    const feedback: string[] = [];
    let score = 0;

    // Check length
    if (password.length < this.config.minLength) {
      feedback.push(`Password must be at least ${this.config.minLength} characters long`);
    } else if (password.length >= this.config.minLength) {
      score += 1;
    }

    if (password.length > this.config.maxLength) {
      feedback.push(`Password must be no more than ${this.config.maxLength} characters long`);
    }

    // Check character requirements
    const hasUppercase = /[A-Z]/.test(password);
    const hasLowercase = /[a-z]/.test(password);
    const hasNumbers = /\d/.test(password);
    const hasSpecialChars = SPECIAL_CHARS.test(password);

    if (this.config.requireUppercase && !hasUppercase) {
      feedback.push('Password must contain at least one uppercase letter');
    } else if (hasUppercase) {
      score += 0.5;
    }

    if (this.config.requireLowercase && !hasLowercase) {
      feedback.push('Password must contain at least one lowercase letter');
    } else if (hasLowercase) {
      score += 0.5;
    }

    if (this.config.requireNumbers && !hasNumbers) {
      feedback.push('Password must contain at least one number');
    } else if (hasNumbers) {
      score += 0.5;
    }

    if (this.config.requireSpecialChars && !hasSpecialChars) {
      feedback.push('Password must contain at least one special character (!@#$%^&* etc.)');
    } else if (hasSpecialChars) {
      score += 0.5;
    }

    // Check for common passwords
    if (this.config.preventCommonPasswords && this.isCommonPassword(password)) {
      feedback.push('This password is too common. Please choose a more unique password');
      score = Math.max(0, score - 1);
    }

    // Check for user info in password
    if (this.config.preventUserInfoInPassword && userInfo) {
      if (this.containsUserInfo(password, userInfo)) {
        feedback.push('Password should not contain your email or personal information');
        score = Math.max(0, score - 0.5);
      }
    }

    // Check for additional strength indicators
    if (password.length >= 12) {
      score += 0.5;
    }

    if (password.length >= 16) {
      score += 0.5;
    }

    // Check for pattern diversity
    const uniqueChars = new Set(password.toLowerCase()).size;
    if (uniqueChars >= password.length * 0.6) {
      score += 0.5;
    }

    // Check for no repeated sequences
    if (!this.hasRepeatedSequences(password)) {
      score += 0.5;
    }

    // Cap score at 4
    score = Math.min(4, score);

    return {
      score: Math.round(score * 10) / 10, // Round to 1 decimal place
      feedback,
      isValid: feedback.length === 0 && score >= 2,
    };
  }

  /**
   * Generate a cryptographically secure password
   */
  generateSecurePassword(length: number = 16): string {
    const uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    const lowercase = 'abcdefghijklmnopqrstuvwxyz';
    const numbers = '0123456789';
    const symbols = '!@#$%^&*()_+-=[]{}|;:,.<>?';
    
    const allChars = uppercase + lowercase + numbers + symbols;
    
    let password = '';
    
    // Ensure at least one character from each category
    password += this.getRandomChar(uppercase);
    password += this.getRandomChar(lowercase);
    password += this.getRandomChar(numbers);
    password += this.getRandomChar(symbols);
    
    // Fill the rest randomly
    for (let i = 4; i < length; i++) {
      password += this.getRandomChar(allChars);
    }
    
    // Shuffle the password to avoid predictable patterns
    return this.shuffleString(password);
  }

  /**
   * Check if password was previously used (for password history)
   */
  async isPasswordReused(newPassword: string, previousHashes: string[]): Promise<boolean> {
    for (const hash of previousHashes) {
      if (await this.verifyPassword(newPassword, hash)) {
        return true;
      }
    }
    return false;
  }

  /**
   * Estimate time to crack password
   */
  estimateCrackTime(password: string): {
    score: number;
    description: string;
  } {
    const length = password.length;
    const hasUpper = /[A-Z]/.test(password);
    const hasLower = /[a-z]/.test(password);
    const hasDigits = /\d/.test(password);
    const hasSymbols = SPECIAL_CHARS.test(password);

    let charSpace = 0;
    if (hasLower) charSpace += 26;
    if (hasUpper) charSpace += 26;
    if (hasDigits) charSpace += 10;
    if (hasSymbols) charSpace += 32;

    // Rough estimate of combinations
    const combinations = Math.pow(charSpace, length);
    
    // Assume 1 billion guesses per second (modern GPU)
    const secondsToCrack = combinations / (2 * 1e9);

    if (secondsToCrack < 1) {
      return { score: 0, description: 'Less than 1 second' };
    } else if (secondsToCrack < 60) {
      return { score: 1, description: 'Less than 1 minute' };
    } else if (secondsToCrack < 3600) {
      return { score: 2, description: 'Less than 1 hour' };
    } else if (secondsToCrack < 86400) {
      return { score: 3, description: 'Less than 1 day' };
    } else if (secondsToCrack < 2592000) {
      return { score: 4, description: 'Less than 1 month' };
    } else if (secondsToCrack < 31536000) {
      return { score: 5, description: 'Less than 1 year' };
    } else {
      return { score: 6, description: 'More than 1 year' };
    }
  }

  // Private helper methods

  private async addRandomDelay(): Promise<void> {
    // Add 1-10ms random delay to prevent timing analysis
    const delay = Math.floor(Math.random() * 10) + 1;
    return new Promise(resolve => setTimeout(resolve, delay));
  }

  private isCommonPassword(password: string): boolean {
    return COMMON_PASSWORDS.has(password.toLowerCase());
  }

  private containsUserInfo(password: string, userInfo: { email?: string; name?: string }): boolean {
    const lowerPassword = password.toLowerCase();
    
    if (userInfo.email) {
      const emailLocal = userInfo.email.split('@')[0].toLowerCase();
      if (emailLocal.length > 2 && lowerPassword.includes(emailLocal)) {
        return true;
      }
    }
    
    if (userInfo.name) {
      const nameParts = userInfo.name.toLowerCase().split(' ');
      for (const part of nameParts) {
        if (part.length > 2 && lowerPassword.includes(part)) {
          return true;
        }
      }
    }
    
    return false;
  }

  private hasRepeatedSequences(password: string): boolean {
    // Check for repeated characters (3 or more in a row)
    for (let i = 0; i < password.length - 2; i++) {
      if (password[i] === password[i + 1] && password[i] === password[i + 2]) {
        return true;
      }
    }
    
    // Check for sequential characters (3 or more)
    for (let i = 0; i < password.length - 2; i++) {
      const char1 = password.charCodeAt(i);
      const char2 = password.charCodeAt(i + 1);
      const char3 = password.charCodeAt(i + 2);
      
      if ((char2 === char1 + 1 && char3 === char2 + 1) ||
          (char2 === char1 - 1 && char3 === char2 - 1)) {
        return true;
      }
    }
    
    return false;
  }

  private getRandomChar(charset: string): string {
    return charset[crypto.randomInt(0, charset.length)];
  }

  private shuffleString(str: string): string {
    const array = str.split('');
    for (let i = array.length - 1; i > 0; i--) {
      const j = crypto.randomInt(0, i + 1);
      [array[i], array[j]] = [array[j], array[i]];
    }
    return array.join('');
  }
}

// Global password security instance
export const passwordSecurity = new PasswordSecurity();