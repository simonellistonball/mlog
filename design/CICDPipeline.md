# CI/CD Pipeline & Best Practices

## Overview

This document outlines the Continuous Integration and Continuous Deployment (CI/CD) pipeline for the mLog project. The pipeline is designed around GitHub Actions and follows industry best practices for automated testing, security scanning, and deployment.

## Pipeline Architecture

### Core Principles
- **Every commit triggers CI**: No exceptions, including feature branches
- **Fail fast, fail loud**: Quick feedback on issues
- **Security first**: Automated security scanning at multiple stages
- **Parallel execution**: Maximize speed through parallelization
- **Reproducible builds**: Consistent environments and dependencies
- **Comprehensive testing**: Unit, integration, and end-to-end tests

### Pipeline Stages
```
┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   Trigger   │───▶│  Validate   │───▶│    Test     │───▶│   Deploy    │
│             │    │             │    │             │    │             │
│ • Push      │    │ • Lint      │    │ • Unit      │    │ • Staging   │
│ • PR        │    │ • TypeCheck │    │ • Integration│    │ • Production│
│ • Schedule  │    │ • Security  │    │ • E2E       │    │ • Rollback  │
└─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘
```

## GitHub Actions Workflows

### Main CI Workflow
```yaml
# .github/workflows/ci.yml
name: CI Pipeline

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main, develop]
  schedule:
    - cron: '0 2 * * *'  # Daily at 2 AM UTC

env:
  NODE_VERSION: '22'
  POSTGRES_VERSION: '15'
  REDIS_VERSION: '7'

jobs:
  # Job 1: Code Quality and Security
  validate:
    name: Code Quality & Security
    runs-on: ubuntu-latest
    timeout-minutes: 10
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
        with:
          fetch-depth: 0  # Full history for better analysis
      
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: 'npm'
      
      - name: Install dependencies
        run: npm ci --prefer-offline --no-audit
      
      - name: Lint code
        run: npm run lint
      
      - name: Type check
        run: npm run type-check
      
      - name: Check code formatting
        run: npm run format:check
      
      - name: Security audit
        run: npm audit --audit-level=moderate
      
      - name: License check
        run: npm run license-check
      
      - name: Dependency vulnerability scan
        uses: snyk/actions/node@master
        env:
          SNYK_TOKEN: ${{ secrets.SNYK_TOKEN }}
        with:
          args: --severity-threshold=medium
      
      - name: CodeQL Analysis
        uses: github/codeql-action/init@v3
        with:
          languages: typescript, javascript
      
      - name: Perform CodeQL Analysis
        uses: github/codeql-action/analyze@v3

  # Job 2: Unit and Integration Tests
  test:
    name: Unit & Integration Tests
    runs-on: ubuntu-latest
    timeout-minutes: 15
    
    strategy:
      matrix:
        node-version: ['20', '22']  # Test multiple Node versions
    
    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
          POSTGRES_DB: mlog_test
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
        ports:
          - 5432:5432
      
      redis:
        image: redis:7
        options: >-
          --health-cmd "redis-cli ping"
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
        ports:
          - 6379:6379
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Setup Node.js ${{ matrix.node-version }}
        uses: actions/setup-node@v4
        with:
          node-version: ${{ matrix.node-version }}
          cache: 'npm'
      
      - name: Install dependencies
        run: npm ci --prefer-offline --no-audit
      
      - name: Setup test database
        env:
          DATABASE_URL: postgresql://postgres:postgres@localhost:5432/mlog_test
        run: |
          cd backend
          npm run migrate:test
          npm run seed:test
      
      - name: Run backend tests
        env:
          NODE_ENV: test
          DATABASE_URL: postgresql://postgres:postgres@localhost:5432/mlog_test
          REDIS_URL: redis://localhost:6379
          JWT_SECRET: test-secret
        run: npm run test:backend -- --coverage --ci
      
      - name: Run PWA tests
        env:
          NODE_ENV: test
        run: npm run test:pwa -- --coverage --ci --watchAll=false
      
      - name: Upload coverage to Codecov
        uses: codecov/codecov-action@v3
        with:
          token: ${{ secrets.CODECOV_TOKEN }}
          files: ./backend/coverage/lcov.info,./pwa/coverage/lcov.info
          flags: unittests
          name: codecov-umbrella

  # Job 3: End-to-End Tests
  e2e:
    name: End-to-End Tests
    runs-on: ubuntu-latest
    timeout-minutes: 20
    
    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
          POSTGRES_DB: mlog_e2e
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
        ports:
          - 5432:5432
      
      redis:
        image: redis:7
        options: >-
          --health-cmd "redis-cli ping"
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
        ports:
          - 6379:6379
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: 'npm'
      
      - name: Install dependencies
        run: npm ci --prefer-offline --no-audit
      
      - name: Install Playwright
        run: npx playwright install --with-deps
      
      - name: Build applications
        run: npm run build
      
      - name: Setup E2E database
        env:
          DATABASE_URL: postgresql://postgres:postgres@localhost:5432/mlog_e2e
        run: |
          cd backend
          npm run migrate:test
          npm run seed:e2e
      
      - name: Start applications
        env:
          NODE_ENV: test
          DATABASE_URL: postgresql://postgres:postgres@localhost:5432/mlog_e2e
          REDIS_URL: redis://localhost:6379
          JWT_SECRET: test-secret
          API_PORT: 3001
          PWA_PORT: 3000
        run: |
          npm run start:test &
          npx wait-on http://localhost:3000 http://localhost:3001 --timeout 60000
      
      - name: Run E2E tests
        run: npm run test:e2e
      
      - name: Upload E2E test results
        uses: actions/upload-artifact@v4
        if: always()
        with:
          name: playwright-report
          path: playwright-report/
          retention-days: 30

  # Job 4: Build and Package
  build:
    name: Build & Package
    runs-on: ubuntu-latest
    timeout-minutes: 10
    needs: [validate, test]
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: 'npm'
      
      - name: Install dependencies
        run: npm ci --prefer-offline --no-audit
      
      - name: Build applications
        run: npm run build:prod
      
      - name: Create deployment package
        run: |
          mkdir -p dist/
          tar -czf dist/mlog-backend.tar.gz -C backend/dist .
          tar -czf dist/mlog-pwa.tar.gz -C pwa/dist .
      
      - name: Upload build artifacts
        uses: actions/upload-artifact@v4
        with:
          name: build-artifacts
          path: dist/
          retention-days: 7

  # Job 5: Performance Tests
  performance:
    name: Performance Tests
    runs-on: ubuntu-latest
    timeout-minutes: 15
    needs: [build]
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    
    services:
      postgres:
        image: postgres:15
        env:
          POSTGRES_PASSWORD: postgres
          POSTGRES_DB: mlog_perf
        options: >-
          --health-cmd pg_isready
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
        ports:
          - 5432:5432
      
      redis:
        image: redis:7
        options: >-
          --health-cmd "redis-cli ping"
          --health-interval 10s
          --health-timeout 5s
          --health-retries 5
        ports:
          - 6379:6379
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: ${{ env.NODE_VERSION }}
          cache: 'npm'
      
      - name: Download build artifacts
        uses: actions/download-artifact@v4
        with:
          name: build-artifacts
          path: dist/
      
      - name: Setup performance test environment
        env:
          DATABASE_URL: postgresql://postgres:postgres@localhost:5432/mlog_perf
        run: |
          cd backend
          npm run migrate:test
          npm run seed:performance
      
      - name: Run load tests
        env:
          NODE_ENV: production
          DATABASE_URL: postgresql://postgres:postgres@localhost:5432/mlog_perf
          REDIS_URL: redis://localhost:6379
        run: npm run test:load
      
      - name: Run Lighthouse audit
        uses: treosh/lighthouse-ci-action@v10
        with:
          urls: |
            http://localhost:3000
            http://localhost:3000/login
            http://localhost:3000/dashboard
          configPath: './lighthouse.config.js'
          uploadArtifacts: true
          temporaryPublicStorage: true

  # Job 6: Security Scanning
  security:
    name: Security Scanning
    runs-on: ubuntu-latest
    timeout-minutes: 10
    needs: [build]
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Run Trivy vulnerability scanner
        uses: aquasecurity/trivy-action@master
        with:
          scan-type: 'fs'
          scan-ref: '.'
          format: 'sarif'
          output: 'trivy-results.sarif'
      
      - name: Upload Trivy scan results
        uses: github/codeql-action/upload-sarif@v3
        with:
          sarif_file: 'trivy-results.sarif'
      
      - name: SAST with Semgrep
        uses: returntocorp/semgrep-action@v1
        with:
          config: >-
            p/security-audit
            p/secrets
            p/typescript
            p/react
```

### Deployment Workflow
```yaml
# .github/workflows/deploy.yml
name: Deploy

on:
  push:
    branches: [main]
  workflow_dispatch:
    inputs:
      environment:
        description: 'Environment to deploy'
        required: true
        default: 'staging'
        type: choice
        options:
        - staging
        - production

env:
  NODE_VERSION: '20'

jobs:
  deploy-staging:
    name: Deploy to Staging
    runs-on: ubuntu-latest
    environment: staging
    if: github.ref == 'refs/heads/main' || (github.event_name == 'workflow_dispatch' && github.event.inputs.environment == 'staging')
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Download build artifacts
        uses: actions/download-artifact@v4
        with:
          name: build-artifacts
          path: dist/
      
      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
          aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
          aws-region: us-east-1
      
      - name: Deploy to staging
        run: |
          # Deploy backend
          aws s3 cp dist/mlog-backend.tar.gz s3://mlog-deployments/staging/backend/
          aws ecs update-service --cluster mlog-staging --service mlog-backend --force-new-deployment
          
          # Deploy PWA
          aws s3 sync pwa/dist/ s3://mlog-staging-frontend/
          aws cloudfront create-invalidation --distribution-id ${{ secrets.STAGING_CLOUDFRONT_ID }} --paths "/*"
      
      - name: Run smoke tests
        run: |
          npx wait-on https://staging.mlog.app --timeout 300000
          npm run test:smoke -- --env=staging
      
      - name: Notify deployment
        uses: 8398a7/action-slack@v3
        with:
          status: ${{ job.status }}
          channel: '#deployments'
          text: 'Staging deployment completed'
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK_URL }}

  deploy-production:
    name: Deploy to Production
    runs-on: ubuntu-latest
    environment: production
    needs: [deploy-staging]
    if: github.event_name == 'workflow_dispatch' && github.event.inputs.environment == 'production'
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Download build artifacts
        uses: actions/download-artifact@v4
        with:
          name: build-artifacts
          path: dist/
      
      - name: Configure AWS credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          aws-access-key-id: ${{ secrets.PROD_AWS_ACCESS_KEY_ID }}
          aws-secret-access-key: ${{ secrets.PROD_AWS_SECRET_ACCESS_KEY }}
          aws-region: us-east-1
      
      - name: Create backup
        run: |
          # Backup current deployment
          aws s3 cp s3://mlog-production-backend/ s3://mlog-backups/$(date +%Y%m%d-%H%M%S)/ --recursive
      
      - name: Deploy to production
        run: |
          # Blue-green deployment
          ./scripts/deploy-production.sh
      
      - name: Run production health checks
        run: |
          npx wait-on https://app.mlog.com --timeout 300000
          npm run test:health -- --env=production
      
      - name: Update monitoring
        run: |
          # Update monitoring dashboards
          curl -X POST "${{ secrets.GRAFANA_WEBHOOK }}" \
            -H "Content-Type: application/json" \
            -d '{"deployment": "production", "version": "${{ github.sha }}"}'
      
      - name: Notify deployment
        uses: 8398a7/action-slack@v3
        with:
          status: ${{ job.status }}
          channel: '#production'
          text: 'Production deployment completed successfully'
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK_URL }}
```

### Dependency Updates
```yaml
# .github/workflows/dependency-updates.yml
name: Dependency Updates

on:
  schedule:
    - cron: '0 8 * * MON'  # Weekly on Monday at 8 AM UTC
  workflow_dispatch:

jobs:
  update-dependencies:
    name: Update Dependencies
    runs-on: ubuntu-latest
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
      
      - name: Setup Node.js
        uses: actions/setup-node@v4
        with:
          node-version: '22'
          cache: 'npm'
      
      - name: Update dependencies
        run: |
          npm update
          cd backend && npm update && cd ..
          cd pwa && npm update && cd ..
      
      - name: Run tests
        run: npm test
      
      - name: Create Pull Request
        uses: peter-evans/create-pull-request@v5
        with:
          token: ${{ secrets.GITHUB_TOKEN }}
          commit-message: 'chore: update dependencies'
          title: 'Automated dependency updates'
          body: |
            Automated dependency updates by GitHub Actions.
            
            Please review the changes and ensure all tests pass before merging.
          branch: automated/dependency-updates
          delete-branch: true
```

## Quality Gates and Branch Protection

### Branch Protection Rules
```yaml
# Required for main branch
protection_rules:
  main:
    required_status_checks:
      strict: true
      contexts:
        - "Code Quality & Security"
        - "Unit & Integration Tests"
        - "End-to-End Tests"
        - "Build & Package"
    enforce_admins: true
    required_pull_request_reviews:
      required_approving_review_count: 2
      dismiss_stale_reviews: true
      require_code_owner_reviews: true
    restrictions:
      users: []
      teams: ["mlog-core-team"]
```

### Quality Gates
```typescript
// scripts/quality-gates.js
const qualityGates = {
  codeCoverage: {
    minimum: 80,
    trend: 'increasing'
  },
  performanceMetrics: {
    maxBundleSize: '500KB',
    maxLoadTime: '3s',
    lighthouse: {
      performance: 90,
      accessibility: 90,
      bestPractices: 90,
      seo: 90
    }
  },
  security: {
    vulnerabilities: {
      critical: 0,
      high: 0,
      medium: 5  // Maximum allowed
    }
  },
  codeQuality: {
    maintainabilityIndex: 70,
    cyclomaticComplexity: 10,
    duplication: 3  // Maximum 3%
  }
};

module.exports = qualityGates;
```

## Security Best Practices

### Secret Management
```yaml
# Required secrets in GitHub repository settings
secrets:
  # Database
  DATABASE_URL: "postgresql://user:pass@host:port/db"
  
  # Authentication
  JWT_SECRET: "secure-random-string"
  
  # Third-party services
  SNYK_TOKEN: "snyk-api-token"
  CODECOV_TOKEN: "codecov-upload-token"
  
  # Cloud provider
  AWS_ACCESS_KEY_ID: "aws-access-key"
  AWS_SECRET_ACCESS_KEY: "aws-secret-key"
  
  # Notifications
  SLACK_WEBHOOK_URL: "slack-webhook-url"
  
  # Monitoring
  SENTRY_DSN: "sentry-project-dsn"
```

### Security Scanning Configuration
```yaml
# .github/dependabot.yml
version: 2
updates:
  - package-ecosystem: "npm"
    directory: "/"
    schedule:
      interval: "weekly"
      day: "monday"
      time: "08:00"
    open-pull-requests-limit: 10
    reviewers:
      - "mlog-security-team"
    assignees:
      - "mlog-tech-lead"
    commit-message:
      prefix: "chore"
      include: "scope"

  - package-ecosystem: "npm"
    directory: "/backend"
    schedule:
      interval: "weekly"
    open-pull-requests-limit: 5

  - package-ecosystem: "npm"
    directory: "/pwa"
    schedule:
      interval: "weekly"
    open-pull-requests-limit: 5

  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
```

## Performance Monitoring

### Lighthouse CI Configuration
```javascript
// lighthouse.config.js
module.exports = {
  ci: {
    collect: {
      startServerCommand: 'npm run start:ci',
      url: [
        'http://localhost:3000',
        'http://localhost:3000/login',
        'http://localhost:3000/dashboard',
        'http://localhost:3000/metrics'
      ],
      numberOfRuns: 3
    },
    assert: {
      assertions: {
        'categories:performance': ['warn', { minScore: 0.9 }],
        'categories:accessibility': ['error', { minScore: 0.9 }],
        'categories:best-practices': ['warn', { minScore: 0.9 }],
        'categories:seo': ['warn', { minScore: 0.9 }],
        'categories:pwa': ['warn', { minScore: 0.8 }]
      }
    },
    upload: {
      target: 'temporary-public-storage'
    }
  }
};
```

### Load Testing with Artillery
```yaml
# artillery.yml
config:
  target: 'http://localhost:3001'
  phases:
    - duration: 60
      arrivalRate: 10
      name: "Warm up"
    - duration: 120
      arrivalRate: 50
      name: "Normal load"
    - duration: 60
      arrivalRate: 100
      name: "Peak load"
  environments:
    production:
      target: 'https://api.mlog.app'
    staging:
      target: 'https://staging-api.mlog.app'

scenarios:
  - name: "User authentication flow"
    weight: 30
    flow:
      - post:
          url: "/api/v1/auth/login"
          json:
            email: "test@example.com"
            password: "password123"
      - get:
          url: "/api/v1/metrics"
          headers:
            Authorization: "Bearer {{ jwt }}"

  - name: "Logging workflow"
    weight: 70
    flow:
      - post:
          url: "/api/v1/auth/login"
          json:
            email: "test@example.com"
            password: "password123"
      - post:
          url: "/api/v1/entries"
          headers:
            Authorization: "Bearer {{ jwt }}"
          json:
            metricId: "{{ metricId }}"
            value: "{{ randomValue }}"
```

## Monitoring and Alerting

### GitHub Actions Monitoring
```yaml
# .github/workflows/monitor-ci.yml
name: CI/CD Monitoring

on:
  workflow_run:
    workflows: ["CI Pipeline"]
    types:
      - completed

jobs:
  monitor:
    runs-on: ubuntu-latest
    steps:
      - name: Check workflow status
        run: |
          if [ "${{ github.event.workflow_run.conclusion }}" == "failure" ]; then
            curl -X POST ${{ secrets.SLACK_WEBHOOK_URL }} \
              -H 'Content-type: application/json' \
              --data '{"text":"🚨 CI Pipeline failed for commit ${{ github.event.workflow_run.head_sha }}"}'
          fi
      
      - name: Update metrics
        run: |
          # Send metrics to monitoring system
          curl -X POST ${{ secrets.METRICS_ENDPOINT }} \
            -H 'Content-Type: application/json' \
            -d '{
              "metric": "ci_pipeline_duration",
              "value": "${{ github.event.workflow_run.conclusion }}",
              "timestamp": "${{ github.event.workflow_run.updated_at }}"
            }'
```

### SLA Monitoring
```typescript
// scripts/sla-monitor.ts
interface SLAMetrics {
  uptime: number;        // 99.9%
  responseTime: number;  // <200ms p95
  errorRate: number;     // <1%
  deploymentFrequency: number; // Daily
  leadTime: number;      // <2 hours
  mttr: number;          // <30 minutes
}

const slaTargets: SLAMetrics = {
  uptime: 99.9,
  responseTime: 200,
  errorRate: 1,
  deploymentFrequency: 1,
  leadTime: 120,
  mttr: 30
};

export function monitorSLA(): void {
  // Implementation for SLA monitoring
}
```

## Best Practices

### Commit Message Convention
```
type(scope): description

Types:
- feat: New feature
- fix: Bug fix
- docs: Documentation changes
- style: Code style changes
- refactor: Code refactoring
- test: Test changes
- chore: Build process or auxiliary tool changes

Examples:
feat(auth): add OAuth 2.0 support
fix(api): resolve database connection timeout
docs(setup): update development environment guide
test(e2e): add user registration flow tests
```

### Pull Request Guidelines
1. **Title**: Clear, descriptive summary
2. **Description**: Detailed explanation with context
3. **Testing**: Evidence of testing performed
4. **Screenshots**: For UI changes
5. **Breaking Changes**: Clearly marked and documented
6. **Checklist**: All quality checks completed

### Code Review Checklist
- [ ] Code follows style guidelines
- [ ] Tests are included and passing
- [ ] Documentation is updated
- [ ] Security considerations addressed
- [ ] Performance impact assessed
- [ ] Backward compatibility maintained
- [ ] Error handling implemented
- [ ] Logging and monitoring included

### Release Process
1. **Feature freeze** on release branch
2. **QA testing** in staging environment
3. **Performance testing** and optimization
4. **Security review** and penetration testing
5. **Documentation update** and review
6. **Release notes** preparation
7. **Production deployment** with rollback plan
8. **Post-deployment monitoring** and validation

This CI/CD pipeline ensures high code quality, security, and reliability while enabling rapid, confident deployments to production.