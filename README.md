# mLog - Universal Life Logging App

A universal logging platform that enables users to track any aspect of their life with minimal friction.

## Documentation

All product requirements and design documentation is located in the `design/` folder.

### Quick Start
```bash
npm install
npm run docs
```

This will serve the PRD documentation website at `http://localhost:3000`

### Available Scripts
- `npm run docs` - Serve the design documentation at localhost:3000
- `npm run serve` - Serve the project files at localhost:8080

### Documentation Structure
- `design/` - All PRDs and documentation
  - `README.md` - Table of contents for all PRDs
  - `index.html` - Interactive website viewer
  - `PRD_*.md` - Individual product requirement documents

## Development

### Development Container (Recommended)

The project includes a fully configured development container that provides a consistent, high-performance development environment.

#### Prerequisites
- Docker Desktop (Windows/Mac) or Docker Engine (Linux)
- Visual Studio Code with the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
- At least 8GB of RAM allocated to Docker

#### Getting Started with DevContainer

1. **Open in DevContainer**
   - Open VS Code
   - Open the command palette (Cmd/Ctrl + Shift + P)
   - Run "Dev Containers: Open Folder in Container..."
   - Select the mlog project folder
   - VS Code will build and start the development container

2. **First Time Setup**
   The container will automatically:
   - Install all dependencies
   - Build shared packages
   - Set up the database
   - Run migrations
   - Configure git hooks

3. **Start Development**
   ```bash
   npm run dev
   ```
   This starts both the backend API (port 3000) and PWA dev server (port 5173)

#### DevContainer Features
- **Performance Optimized**: Named volumes for node_modules ensure fast dependency resolution
- **Pre-configured Tools**: Includes PostgreSQL client, Redis CLI, and development utilities
- **VSCode Extensions**: All recommended extensions are automatically installed
- **Consistent Environment**: Same Node.js version, tools, and configurations for all developers
- **Database Access**: PostgreSQL and Redis are automatically connected
- **Hot Reloading**: Both backend and frontend support hot module replacement

#### Useful Commands in DevContainer
- `dev` - Start development servers
- `test` - Run all tests
- `lint` - Run linting
- `typecheck` - Run TypeScript type checking
- `migrate` - Run database migrations
- `db` - Connect to PostgreSQL CLI
- `redis` - Connect to Redis CLI
- `logs` - View Docker logs

### Local Development (Alternative)

If you prefer to run the development environment locally:

1. **Prerequisites**
   - Node.js 22.x
   - PostgreSQL 15
   - Redis 7
   - npm or pnpm

2. **Setup**
   ```bash
   # Install dependencies
   npm install
   
   # Start Docker services (PostgreSQL, Redis)
   npm run docker:dev
   
   # Run development servers
   npm run dev
   ```

3. **Environment Variables**
   Copy `.env.example` to `.env` and update as needed.

### Architecture

The app is built as a monorepo with the following structure:
- `backend/` - Fastify API server
- `pwa/` - React Progressive Web App
- `shared/` - Shared TypeScript types and utilities
- `database/` - SQL migrations and seeds
- `design/` - Product requirements and documentation

### Available Scripts
- `npm run dev` - Start all development servers
- `npm run build` - Build all packages
- `npm run test` - Run all tests
- `npm run lint` - Lint all packages
- `npm run typecheck` - Type check all packages
- `npm run docs` - Serve design documentation
- `npm run docker:dev` - Start Docker services
- `npm run docker:stop` - Stop Docker services
- `npm run docker:reset` - Reset Docker volumes

See the design documentation for complete technical specifications and requirements.