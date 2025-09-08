import { create } from 'zustand';
import type { AppStore, PendingChange } from '@/types';
import { syncService } from '@/services/syncService';

export const useAppStore = create<AppStore>((set, get) => ({
  isOnline: navigator.onLine,
  syncStatus: 'idle',
  lastSyncAt: null,
  pendingChanges: [],

  setOnlineStatus: (isOnline: boolean) => {
    set({ isOnline });
    if (isOnline && get().pendingChanges.length > 0) {
      get().syncPendingChanges();
    }
  },

  setSyncStatus: (syncStatus) => {
    set({ syncStatus });
  },

  setLastSyncAt: (date) => {
    set({ lastSyncAt: date });
  },

  addPendingChange: (change: PendingChange) => {
    set((state) => ({
      pendingChanges: [...state.pendingChanges, change],
    }));
  },

  removePendingChange: (id: string) => {
    set((state) => ({
      pendingChanges: state.pendingChanges.filter((change) => change.id !== id),
    }));
  },

  syncPendingChanges: async () => {
    const { pendingChanges, isOnline } = get();
    if (!isOnline || pendingChanges.length === 0) return;

    set({ syncStatus: 'syncing' });

    try {
      await syncService.syncData();
      
      set({
        pendingChanges: [],
        syncStatus: 'idle',
        lastSyncAt: new Date(),
      });
    } catch (error) {
      set({ syncStatus: 'error' });
      throw error;
    }
  },
}));

// Set up online/offline listeners
if (typeof window !== 'undefined') {
  window.addEventListener('online', () => {
    useAppStore.getState().setOnlineStatus(true);
  });

  window.addEventListener('offline', () => {
    useAppStore.getState().setOnlineStatus(false);
  });
}