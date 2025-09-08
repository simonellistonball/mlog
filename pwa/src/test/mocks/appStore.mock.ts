import { vi } from 'vitest';

export const mockAppStore = {
  syncStatus: 'idle' as const,
  lastSyncAt: new Date('2023-01-01'),
  pendingChanges: [],
  onlineStatus: true,
  setSyncStatus: vi.fn(),
  setLastSyncAt: vi.fn(),
  setOnlineStatus: vi.fn(),
  getState: vi.fn(() => mockAppStore),
};

vi.mock('@/stores/appStore', () => ({
  useAppStore: mockAppStore,
}));