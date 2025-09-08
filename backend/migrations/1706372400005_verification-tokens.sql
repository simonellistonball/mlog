-- Migration: Add verification tokens for email verification and password reset
-- Created: 2025-07-28

-- Verification tokens table
CREATE TABLE IF NOT EXISTS verification_tokens (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token VARCHAR(255) NOT NULL UNIQUE,
    token_type VARCHAR(50) NOT NULL CHECK (token_type IN ('email_verification', 'password_reset', 'email_change')),
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    used_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Constraints
    CONSTRAINT token_not_empty CHECK (LENGTH(TRIM(token)) > 0),
    CONSTRAINT valid_expiry CHECK (expires_at > created_at)
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_verification_tokens_user_id 
ON verification_tokens (user_id);

CREATE INDEX IF NOT EXISTS idx_verification_tokens_token 
ON verification_tokens (token);

CREATE INDEX IF NOT EXISTS idx_verification_tokens_type_user 
ON verification_tokens (token_type, user_id);

CREATE INDEX IF NOT EXISTS idx_verification_tokens_expires 
ON verification_tokens (expires_at) 
WHERE used_at IS NULL;

-- Comments
COMMENT ON TABLE verification_tokens IS 'Tokens for email verification and password reset flows';
COMMENT ON COLUMN verification_tokens.token_type IS 'Token type: email_verification, password_reset, email_change';
COMMENT ON COLUMN verification_tokens.used_at IS 'Timestamp when token was consumed';