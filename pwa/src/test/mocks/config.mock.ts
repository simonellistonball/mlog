import { vi } from 'vitest';

export const mockConfig = {
  API_BASE_URL: 'http://localhost:3000/api',
  SYNC_BATCH_SIZE: 10,
};

vi.mock('@/constants/config', () => ({
  config: mockConfig,
}));