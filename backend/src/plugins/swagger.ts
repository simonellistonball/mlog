import { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { config } from '../config';
import { jsonSchemaTransform } from 'fastify-type-provider-zod';

/**
 * Enhanced Swagger/OpenAPI documentation plugin
 */

export const swaggerConfig = {
  transform: jsonSchemaTransform,

  swagger: {
    info: {
      title: 'mLog API',
      description: `
# Universal Life Logging API

A comprehensive platform for tracking personal metrics and life data with advanced analytics and insights.

## Features

- **Metric Management**: Create custom metrics with various data types (NUMBER, SCALE, BOOLEAN, TEXT, DURATION, CHOICE)
- **Template System**: Pre-built metric templates across 12+ categories
- **Data Analytics**: Statistical analysis, trends, correlations, and anomaly detection
- **Batch Operations**: Efficient bulk data operations for imports and updates
- **Real-time Validation**: Type-safe data validation with custom business rules
- **Advanced Search**: Full-text search across entries with metadata filtering
- **Authentication**: JWT-based auth with device session management
- **Rate Limiting**: Progressive rate limiting with user-specific configurations

## Getting Started

1. **Register an account** using the \`/auth/register\` endpoint
2. **Verify your email** with the token sent to your inbox
3. **Login** to receive your JWT tokens
4. **Create metrics** or use templates from our library
5. **Start logging** your data with the entries endpoints

## Authentication

All protected endpoints require a JWT token in the Authorization header:

\`\`\`
Authorization: Bearer <your-jwt-token>
\`\`\`

Tokens expire after 15 minutes. Use the refresh token to get new access tokens.

## Rate Limiting

- **Registration**: 3 attempts per 15 minutes
- **Login**: 5 attempts per 15 minutes (progressive delays)
- **API Calls**: 1000 requests per hour per user
- **Bulk Operations**: 10 requests per minute

## Error Handling

All errors follow a consistent format:

\`\`\`json
{
  "error": "Error Type",
  "message": "Human readable description",
  "code": "MACHINE_READABLE_CODE",
  "details": [
    {
      "field": "fieldName",
      "message": "Field-specific error",
      "code": "VALIDATION_CODE"
    }
  ]
}
\`\`\`

## Data Types

### Metric Types

- **NUMBER**: Numeric values with optional units, precision, and ranges
- **SCALE**: Integer scales with customizable labels (1-10, etc.)
- **BOOLEAN**: True/false values with custom labels
- **TEXT**: String values with length limits and validation patterns
- **DURATION**: Time durations in various units (seconds, minutes, hours, days)
- **CHOICE**: Single or multiple choice from predefined options

### Entry Metadata

All entries can include optional metadata:

- **Location**: GPS coordinates with optional address
- **Mood/Energy/Stress**: Contextual state information
- **Weather**: Environmental conditions
- **Tags**: Custom categorization
- **Notes**: Free-form text descriptions
- **Source**: How the data was collected (manual, import, API, automated)
- **Confidence**: Data quality indicator (0-1)

## Bulk Operations

For efficient data management:

- **Bulk Create**: Up to 1000 entries per request
- **Bulk Update**: Up to 500 entries per request
- **Bulk Delete**: Up to 500 entries per request
- **Import**: Support for CSV, JSON, and health platform formats

## Analytics Features

- **Statistics**: Count, sum, average, min, max, median for any metric
- **Trends**: Linear, polynomial, and exponential trend analysis
- **Correlations**: Pearson, Spearman, and Kendall correlation analysis
- **Patterns**: Daily, weekly, monthly, and seasonal pattern detection
- **Anomalies**: Statistical anomaly detection using various methods

## Data Export

Export your data in multiple formats:

- **JSON**: Complete data with metadata
- **CSV**: Tabular format for spreadsheet applications
- **Excel**: XLSX format with multiple sheets

## Templates

Choose from 16+ pre-built templates across categories:

- **Health**: Weight tracking, blood pressure, water intake
- **Fitness**: Workout duration, steps, intensity ratings
- **Mood**: Daily mood, stress levels, gratitude journaling
- **Sleep**: Duration and quality tracking
- **Habits**: Completion tracking, meditation time
- **Productivity**: Focus time, tasks completed
- **Nutrition**: Calorie intake and meal tracking

Or create your own custom metrics with flexible configurations.
      `,
      version: '1.0.0',
      termsOfService: 'https://mlog.app/terms',
      contact: {
        name: 'mLog API Support',
        email: 'support@mlog.app',
        url: 'https://mlog.app/support',
      },
      license: {
        name: 'MIT',
        url: 'https://opensource.org/licenses/MIT',
      },
    },
    host:
      config.NODE_ENV === 'production'
        ? 'api.mlog.app'
        : `${config.HOST}:${config.PORT}`,
    basePath: '/api/v1',
    schemes: config.NODE_ENV === 'production' ? ['https'] : ['http'],
    consumes: ['application/json'],
    produces: ['application/json'],
    securityDefinitions: {
      bearerAuth: {
        type: 'apiKey' as const,
        name: 'Authorization',
        in: 'header' as const,
        description: 'JWT Bearer token. Format: "Bearer {token}"',
      },
      apiKey: {
        type: 'apiKey' as const,
        name: 'X-API-Key',
        in: 'header' as const,
        description: 'API Key for programmatic access',
      },
    },
    tags: [
      {
        name: 'health',
        description: 'Health check and system status endpoints',
        externalDocs: {
          description: 'Health check documentation',
          url: 'https://docs.mlog.app/api/health',
        },
      },
      {
        name: 'auth',
        description:
          'User authentication, registration, and session management',
        externalDocs: {
          description: 'Authentication guide',
          url: 'https://docs.mlog.app/api/auth',
        },
      },
      {
        name: 'metrics',
        description: 'Metric definition, configuration, and management',
        externalDocs: {
          description: 'Metrics documentation',
          url: 'https://docs.mlog.app/api/metrics',
        },
      },
      {
        name: 'entries',
        description: 'Log entry creation, retrieval, and management',
        externalDocs: {
          description: 'Entries guide',
          url: 'https://docs.mlog.app/api/entries',
        },
      },
      {
        name: 'templates',
        description: 'Metric templates and pre-built configurations',
        externalDocs: {
          description: 'Templates documentation',
          url: 'https://docs.mlog.app/api/templates',
        },
      },
      {
        name: 'analytics',
        description: 'Data analysis, statistics, and insights',
        externalDocs: {
          description: 'Analytics guide',
          url: 'https://docs.mlog.app/api/analytics',
        },
      },
      {
        name: 'search',
        description: 'Search and filtering across all data',
        externalDocs: {
          description: 'Search documentation',
          url: 'https://docs.mlog.app/api/search',
        },
      },
      {
        name: 'export',
        description: 'Data export and backup functionality',
        externalDocs: {
          description: 'Export guide',
          url: 'https://docs.mlog.app/api/export',
        },
      },
      {
        name: 'import',
        description: 'Data import from various sources',
        externalDocs: {
          description: 'Import documentation',
          url: 'https://docs.mlog.app/api/import',
        },
      },
    ],
    externalDocs: {
      description: 'Complete mLog documentation',
      url: 'https://docs.mlog.app',
    },
  },
};

export const swaggerUiConfig = {
  routePrefix: '/docs',
  exposeRoute: true,
  uiConfig: {
    docExpansion: 'list' as const,
    deepLinking: true,
    displayOperationId: false,
    defaultModelsExpandDepth: 1,
    defaultModelExpandDepth: 1,
    defaultModelRendering: 'example' as const,
    displayRequestDuration: true,
    filter: true,
    showExtensions: false,
    showCommonExtensions: false,
    tryItOutEnabled: true,
  },
  uiHooks: {
    onRequest: function (
      request: FastifyRequest,
      reply: FastifyReply,
      next: any
    ) {
      // Add security headers for docs
      reply.header('X-Frame-Options', 'DENY');
      reply.header('X-Content-Type-Options', 'nosniff');
      next();
    },
  },
  staticCSP: false,
  transformStaticCSP: (header: any) => header,

  theme: {
    title: 'mLog API Documentation',
    favicon: [
      {
        filename: 'favicon-32x32.png',
        rel: 'icon',
        sizes: '32x32',
        type: 'image/png',
        content: Buffer.from(''),
      },
    ],
  },
};

/**
 * Register Swagger documentation plugin
 */
export async function registerSwagger(server: FastifyInstance) {
  await server.register(await import('@fastify/swagger'), swaggerConfig);
  await server.register(await import('@fastify/swagger-ui'), swaggerUiConfig);
}
