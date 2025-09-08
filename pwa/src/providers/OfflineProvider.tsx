import { createContext, useContext, useEffect, useState } from 'react';
import { useAppStore } from '@/stores/appStore';
import { syncService } from '@/services/syncService';
import { showToast } from '@/utils/toast';

interface OfflineContextValue {
  isOnline: boolean;
  syncStatus: 'idle' | 'syncing' | 'error' | 'offline';
  pendingChangesCount: number;
  lastSyncAt: Date | null;
  syncNow: () => Promise<void>;
}

const OfflineContext = createContext<OfflineContextValue | undefined>(undefined);

export function OfflineProvider({ children }: { children: React.ReactNode }) {
  const { isOnline, syncStatus, pendingChanges, lastSyncAt } = useAppStore();
  const [prevOnlineStatus, setPrevOnlineStatus] = useState(isOnline);

  useEffect(() => {
    // Set up auto sync
    syncService.setupAutoSync();
  }, []);

  useEffect(() => {
    // Handle online/offline status changes
    if (prevOnlineStatus !== isOnline) {
      if (isOnline) {
        showToast('Back online! Syncing data...', 'info');
        syncService.syncData().catch((error) => {
          console.error('Sync failed:', error);
          showToast('Failed to sync data', 'error');
        });
      } else {
        showToast('You are offline. Changes will be synced when connection is restored.', 'warning');
      }
      setPrevOnlineStatus(isOnline);
    }
  }, [isOnline, prevOnlineStatus]);

  const syncNow = async () => {
    if (!isOnline) {
      showToast('Cannot sync while offline', 'error');
      return;
    }

    try {
      await syncService.triggerSync();
      showToast('Data synced successfully', 'success');
    } catch (error) {
      console.error('Manual sync failed:', error);
      showToast('Failed to sync data', 'error');
    }
  };

  const value: OfflineContextValue = {
    isOnline,
    syncStatus,
    pendingChangesCount: pendingChanges.length,
    lastSyncAt,
    syncNow,
  };

  return (
    <OfflineContext.Provider value={value}>{children}</OfflineContext.Provider>
  );
}

export function useOffline() {
  const context = useContext(OfflineContext);
  if (context === undefined) {
    throw new Error('useOffline must be used within an OfflineProvider');
  }
  return context;
}