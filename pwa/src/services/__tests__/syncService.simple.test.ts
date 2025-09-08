import { describe, it, expect, vi } from 'vitest';

describe('SyncService Basic Tests', () => {
  it('should create service instance', async () => {
    // Mock all dependencies
    vi.mock('../localStorageService', () => ({
      localStorageService: {
        getSyncQueue: vi.fn().mockResolvedValue([]),
      },
    }));

    vi.mock('../apiService', () => ({
      syncApi: {
        uploadChanges: vi.fn(),
        getDelta: vi.fn(),
      },
    }));

    vi.mock('@/stores/appStore', () => ({
      useAppStore: {
        getState: () => ({
          setSyncStatus: vi.fn(),
          setLastSyncAt: vi.fn(),
          setOnlineStatus: vi.fn(),
          syncStatus: 'idle',
          lastSyncAt: new Date(),
          pendingChanges: [],
        }),
      },
    }));

    vi.mock('@/stores/authStore', () => ({
      useAuthStore: {
        getState: () => ({
          isAuthenticated: false,
          user: null,
        }),
      },
    }));

    const { SyncService, syncService } = await import('../syncService');

    expect(SyncService).toBeDefined();
    expect(syncService).toBeInstanceOf(SyncService);
  });

  it('should have correct service methods', async () => {
    vi.mock('../localStorageService', () => ({
      localStorageService: {
        getSyncQueue: vi.fn().mockResolvedValue([]),
      },
    }));

    vi.mock('../apiService', () => ({
      syncApi: {
        uploadChanges: vi.fn(),
        getDelta: vi.fn(),
      },
    }));

    vi.mock('@/stores/appStore', () => ({
      useAppStore: {
        getState: () => ({
          setSyncStatus: vi.fn(),
          setLastSyncAt: vi.fn(),
          setOnlineStatus: vi.fn(),
          syncStatus: 'idle',
          lastSyncAt: new Date(),
          pendingChanges: [],
        }),
      },
    }));

    vi.mock('@/stores/authStore', () => ({
      useAuthStore: {
        getState: () => ({
          isAuthenticated: false,
          user: null,
        }),
      },
    }));

    const { syncService } = await import('../syncService');

    expect(typeof syncService.syncData).toBe('function');
    expect(typeof syncService.setupAutoSync).toBe('function');
    expect(typeof syncService.triggerSync).toBe('function');
    expect(typeof syncService.getSyncStatus).toBe('function');
  });

  it('should handle offline sync trigger', async () => {
    vi.mock('../localStorageService', () => ({
      localStorageService: {
        getSyncQueue: vi.fn().mockResolvedValue([]),
      },
    }));

    vi.mock('../apiService', () => ({
      syncApi: {
        uploadChanges: vi.fn(),
        getDelta: vi.fn(),
      },
    }));

    vi.mock('@/stores/appStore', () => ({
      useAppStore: {
        getState: () => ({
          setSyncStatus: vi.fn(),
          setLastSyncAt: vi.fn(),
          setOnlineStatus: vi.fn(),
          syncStatus: 'idle',
          lastSyncAt: new Date(),
          pendingChanges: [],
        }),
      },
    }));

    vi.mock('@/stores/authStore', () => ({
      useAuthStore: {
        getState: () => ({
          isAuthenticated: false,
          user: null,
        }),
      },
    }));

    // Mock navigator.onLine as false
    Object.defineProperty(navigator, 'onLine', {
      writable: true,
      value: false,
    });

    const { syncService } = await import('../syncService');

    await expect(syncService.triggerSync()).rejects.toThrow('Cannot sync while offline');
  });
});