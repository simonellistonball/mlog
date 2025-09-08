#!/bin/bash
set -e

echo "🚀 Setting up mLog development environment..."

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${YELLOW}→${NC} $1"
}

# Ensure we're in the workspace directory
cd /workspace

# Create .env file if it doesn't exist
if [ ! -f .env ]; then
    print_info "Creating .env file..."
    cat > .env << EOF
# Development Environment Variables
NODE_ENV=development
DATABASE_URL=postgresql://mlog_user:mlog_password@postgres:5432/mlog_dev
REDIS_URL=redis://redis:6379
JWT_SECRET=dev-secret-key

# Backend Configuration
BACKEND_PORT=3000
BACKEND_HOST=0.0.0.0
LOG_LEVEL=debug
CORS_ORIGIN=http://localhost:5173

# PWA Configuration
VITE_API_URL=http://localhost:3000
VITE_PORT=5173

# Email Configuration (Development)
EMAIL_ENABLED=false
EMAIL_FROM=noreply@mlog.dev
EMAIL_SMTP_HOST=localhost
EMAIL_SMTP_PORT=1025

# Rate Limiting
RATE_LIMIT_WINDOW_MS=900000
RATE_LIMIT_MAX_REQUESTS=100
EOF
    print_status ".env file created"
fi

# Install dependencies
print_info "Installing root dependencies..."
npm install

print_info "Installing workspace dependencies..."
npm install --workspaces

# Build shared package first as other packages depend on it
print_info "Building shared package..."
npm run build --workspace=shared
print_status "Shared package built"

# Run database migrations
print_info "Waiting for database to be ready..."
until pg_isready -h postgres -p 5432 -U mlog_user -d mlog_dev > /dev/null 2>&1; do
    sleep 1
done
print_status "Database is ready"

print_info "Running database migrations..."
cd /workspace/backend
npm run migrate:up || {
    print_error "Migration failed. This might be expected if migrations are already applied."
}
cd /workspace

# Setup git hooks
print_info "Setting up git hooks..."
if [ ! -f .husky/pre-commit ]; then
    npx husky init || true
    cat > .husky/pre-commit << 'EOF'
#!/bin/bash
npm run lint --workspaces --if-present
npm run typecheck --workspaces --if-present
EOF
    chmod +x .husky/pre-commit
    print_status "Git hooks configured"
fi

# Create useful aliases
print_info "Setting up shell aliases..."
cat >> ~/.bashrc << 'EOF'

# mLog Development Aliases
alias ll='ls -la'
alias dev='npm run dev'
alias build='npm run build'
alias test='npm run test'
alias lint='npm run lint'
alias typecheck='npm run typecheck'
alias logs='docker-compose -f docker-compose.dev.yml logs -f'
alias db='psql -h postgres -U mlog_user -d mlog_dev'
alias redis='redis-cli -h redis'
alias migrate='cd /workspace/backend && npm run migrate:up && cd -'
alias migrate-down='cd /workspace/backend && npm run migrate:down && cd -'
alias migrate-status='cd /workspace/backend && npm run migrate:status && cd -'
alias reset-db='cd /workspace/backend && npm run migrate:reset && npm run migrate:up && cd -'

# Navigation shortcuts
alias root='cd /workspace'
alias backend='cd /workspace/backend'
alias pwa='cd /workspace/pwa'
alias shared='cd /workspace/shared'

# Git shortcuts
alias gs='git status'
alias gd='git diff'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline -10'
EOF

# Copy aliases to zsh (append to existing .zshrc)
if [ -f ~/.zshrc ]; then
    cat >> ~/.zshrc << 'EOF'

# mLog Development Aliases
alias ll='ls -la'
alias dev='npm run dev'
alias build='npm run build'
alias test='npm run test'
alias lint='npm run lint'
alias typecheck='npm run typecheck'
alias logs='docker-compose -f docker-compose.dev.yml logs -f'
alias db='psql -h postgres -U mlog_user -d mlog_dev'
alias redis='redis-cli -h redis'
alias migrate='cd /workspace/backend && npm run migrate:up && cd -'
alias migrate-down='cd /workspace/backend && npm run migrate:down && cd -'
alias migrate-status='cd /workspace/backend && npm run migrate:status && cd -'
alias reset-db='cd /workspace/backend && npm run migrate:reset && npm run migrate:up && cd -'

# Navigation shortcuts
alias root='cd /workspace'
alias backend='cd /workspace/backend'
alias pwa='cd /workspace/pwa'
alias shared='cd /workspace/shared'

# Git shortcuts
alias gs='git status'
alias gd='git diff'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline -10'
EOF
    print_status "Zsh aliases configured"
fi

# Create terminal multiplexer config
print_info "Setting up terminal multiplexer..."
cat > ~/.tmux.conf << 'EOF'
# Enable mouse support
set -g mouse on

# Set prefix to Ctrl-a
unbind C-b
set-option -g prefix C-a
bind-key C-a send-prefix

# Split panes using | and -
bind | split-window -h
bind - split-window -v
unbind '"'
unbind %

# Reload config
bind r source-file ~/.tmux.conf

# Switch panes using Alt-arrow without prefix
bind -n M-Left select-pane -L
bind -n M-Right select-pane -R
bind -n M-Up select-pane -U
bind -n M-Down select-pane -D

# Set default terminal
set -g default-terminal "screen-256color"
EOF

# Final setup
print_info "Running final setup tasks..."

# Ensure all TypeScript projects are built
npm run build --workspace=shared --if-present || true
npm run build --workspace=backend --if-present || true

# Create VS Code workspace recommended settings
mkdir -p .vscode
cat > .vscode/settings.json << 'EOF'
{
  "files.watcherExclude": {
    "**/node_modules/**": true,
    "**/dist/**": true
  },
  "typescript.tsdk": "node_modules/typescript/lib",
  "eslint.workingDirectories": [
    { "directory": "backend", "changeProcessCWD": true },
    { "directory": "pwa", "changeProcessCWD": true },
    { "directory": "shared", "changeProcessCWD": true }
  ]
}
EOF

print_status "VS Code settings configured"

# Summary
echo ""
echo "=================================="
echo -e "${GREEN}✨ Development environment setup complete!${NC}"
echo "=================================="
echo ""
echo "🌐 Available services:"
echo "  - Backend API: http://localhost:3000"
echo "  - PWA Dev Server: http://localhost:5173"
echo "  - PostgreSQL: postgres:5432"
echo "  - Redis: redis:6379"
echo "  - Redis Commander: http://localhost:8081"
echo ""
echo "📚 Quick commands:"
echo "  - Start development: npm run dev"
echo "  - Run tests: npm test"
echo "  - Run migrations: migrate"
echo "  - View logs: logs"
echo "  - Connect to DB: db"
echo ""
echo "💡 Tips:"
echo "  - Use 'root', 'backend', 'pwa', or 'shared' to navigate"
echo "  - Run 'alias' to see all available shortcuts"
echo "  - The environment is fully configured and ready to use!"
echo ""