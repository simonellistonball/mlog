import { describe, it, expect, vi, beforeEach } from 'vitest';

describe('ApiService Basic Tests', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('should export api service instances', async () => {
    // Mock all dependencies before importing
    vi.mock('@/stores/authStore', () => ({
      useAuthStore: {
        getState: () => ({ accessToken: 'test' }),
      },
    }));

    vi.mock('@/constants/config', () => ({
      config: {
        API_BASE_URL: 'http://test.com',
        SYNC_BATCH_SIZE: 10,
      },
    }));

    vi.mock('axios', () => ({
      default: {
        create: () => ({
          interceptors: {
            request: { use: vi.fn() },
            response: { use: vi.fn() },
          },
          get: vi.fn(),
          post: vi.fn(),
        }),
      },
    }));

    const { authApi, metricsApi, entriesApi, syncApi } = await import('../apiService');

    expect(authApi).toBeDefined();
    expect(metricsApi).toBeDefined();
    expect(entriesApi).toBeDefined();
    expect(syncApi).toBeDefined();
  });

  it('should have correct API methods', async () => {
    vi.mock('@/stores/authStore', () => ({
      useAuthStore: {
        getState: () => ({ accessToken: 'test' }),
      },
    }));

    vi.mock('@/constants/config', () => ({
      config: {
        API_BASE_URL: 'http://test.com',
        SYNC_BATCH_SIZE: 10,
      },
    }));

    vi.mock('axios', () => ({
      default: {
        create: () => ({
          interceptors: {
            request: { use: vi.fn() },
            response: { use: vi.fn() },
          },
          get: vi.fn(),
          post: vi.fn(),
        }),
      },
    }));

    const { AuthApiService } = await import('../apiService');
    const authService = new AuthApiService();

    expect(typeof authService.login).toBe('function');
    expect(typeof authService.register).toBe('function');
    expect(typeof authService.logout).toBe('function');
    expect(typeof authService.refreshToken).toBe('function');
  });
});