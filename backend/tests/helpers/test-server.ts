import { FastifyInstance } from 'fastify';
import { createServer } from '../../src/server';

/**
 * Test server helper for integration tests
 */
export class TestServer {
  private static instance: FastifyInstance | null = null;

  /**
   * Get or create a Fastify server instance for testing
   */
  static async getInstance(): Promise<FastifyInstance> {
    if (!TestServer.instance) {
      TestServer.instance = await createServer();
      await TestServer.instance.ready();
    }
    return TestServer.instance;
  }

  /**
   * Close the test server instance
   */
  static async close(): Promise<void> {
    if (TestServer.instance) {
      await TestServer.instance.close();
      TestServer.instance = null;
    }
  }

  /**
   * Reset the server instance (force recreation)
   */
  static async reset(): Promise<void> {
    await TestServer.close();
    TestServer.instance = null;
  }
}

/**
 * Helper to make HTTP requests to the test server
 */
export async function makeRequest(
  method: 'GET' | 'POST' | 'PUT' | 'DELETE' | 'PATCH',
  url: string,
  options: {
    headers?: Record<string, string>;
    body?: unknown;
    query?: Record<string, string>;
  } = {}
) {
  const server = await TestServer.getInstance();
  
  const requestOptions: any = {
    method,
    url,
    headers: {
      ...options.headers,
    },
  };

  // Only set content-type when we have a body to send
  if (options.body !== undefined && ['POST', 'PUT', 'PATCH'].includes(method)) {
    requestOptions.headers['content-type'] = 'application/json';
    requestOptions.payload = options.body;
  }

  if (options.query) {
    const queryString = new URLSearchParams(options.query).toString();
    requestOptions.url = `${url}?${queryString}`;
  }

  const response = await server.inject(requestOptions);
  
  return {
    statusCode: response.statusCode,
    headers: response.headers,
    body: response.body,
    json: <T = any>(): T => {
      try {
        return JSON.parse(response.body);
      } catch {
        throw new Error(`Failed to parse response body as JSON: ${response.body}`);
      }
    },
  };
}