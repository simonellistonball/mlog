import { vi } from 'vitest';

export const mockAuthStore = {
  accessToken: 'mock-access-token',
  refreshToken: 'mock-refresh-token',
  user: {
    id: 'user-1',
    email: 'test@example.com',
    isVerified: true,
  },
  isAuthenticated: true,
  refreshAuthToken: vi.fn(),
  logout: vi.fn(),
  getState: vi.fn(() => mockAuthStore),
};

vi.mock('@/stores/authStore', () => ({
  useAuthStore: mockAuthStore,
}));