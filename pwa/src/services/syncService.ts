import { localStorageService } from './localStorageService';
import { syncApi } from './apiService';
import { useAppStore } from '@/stores/appStore';
import { useAuthStore } from '@/stores/authStore';
import type { SyncChange, SyncQueueItem } from '@/types';

export class SyncService {
  private syncInProgress = false;
  private lastSyncVersion = 0;

  async syncData(): Promise<void> {
    if (this.syncInProgress || !navigator.onLine) {
      return;
    }

    const { isAuthenticated } = useAuthStore.getState();
    if (!isAuthenticated) {
      return;
    }

    this.syncInProgress = true;
    useAppStore.getState().setSyncStatus('syncing');

    try {
      // 1. Upload pending changes
      await this.uploadPendingChanges();

      // 2. Download server changes
      await this.downloadServerChanges();

      // 3. Update last sync timestamp
      useAppStore.getState().setLastSyncAt(new Date());
      useAppStore.getState().setSyncStatus('idle');

    } catch (error) {
      console.error('Sync failed:', error);
      useAppStore.getState().setSyncStatus('error');
      throw error;
    } finally {
      this.syncInProgress = false;
    }
  }

  private async uploadPendingChanges(): Promise<void> {
    const queueItems = await localStorageService.getSyncQueue();
    if (queueItems.length === 0) return;

    // Group changes by entity type
    const groupedChanges = queueItems.reduce((groups, item) => {
      const key = item.entityType;
      if (!groups[key]) groups[key] = [];
      groups[key].push(item);
      return groups;
    }, {} as Record<string, SyncQueueItem[]>);

    // Upload changes
    for (const [entityType, changes] of Object.entries(groupedChanges)) {
      try {
        await this.uploadEntityChanges(entityType, changes);
        
        // Remove successful items from queue
        for (const change of changes) {
          if (change.id) {
            await localStorageService.removeSyncQueueItem(change.id);
          }
        }
      } catch (error) {
        console.error(`Failed to upload ${entityType} changes:`, error);
        
        // Increment retry count for failed items
        for (const change of changes) {
          if (change.id && change.retryCount < 3) {
            await localStorageService.updateSyncQueueItem(change.id, {
              retryCount: change.retryCount + 1,
            });
          }
        }
      }
    }
  }

  private async uploadEntityChanges(_entityType: string, changes: SyncQueueItem[]): Promise<void> {
    const syncData = changes.map(change => ({
      entityType: change.entityType,
      entityId: change.entityId,
      operation: change.operation,
      data: change.data,
      clientTimestamp: change.createdAt,
    }));

    await syncApi.uploadChanges(syncData);
  }

  private async downloadServerChanges(): Promise<void> {
    const { user } = useAuthStore.getState();
    if (!user) return;

    // Get delta changes from server
    const deltaResponse = await syncApi.getDelta(this.lastSyncVersion);

    // Apply changes locally
    for (const change of deltaResponse.changes) {
      await this.applyServerChange(change);
    }

    // Update sync version
    this.lastSyncVersion = deltaResponse.syncVersion;
  }

  private async applyServerChange(change: SyncChange): Promise<void> {
    switch (change.entityType) {
      case 'metric':
        await this.applyMetricChange(change);
        break;
      case 'entry':
        await this.applyEntryChange(change);
        break;
    }
  }

  private async applyMetricChange(change: SyncChange): Promise<void> {
    switch (change.operation) {
      case 'create':
      case 'update':
        await localStorageService.saveMetric(change.data);
        break;
      case 'delete':
        await localStorageService.deleteMetric(change.entityId);
        break;
    }
  }

  private async applyEntryChange(change: SyncChange): Promise<void> {
    switch (change.operation) {
      case 'create':
      case 'update':
        await localStorageService.saveEntry(change.data);
        break;
      case 'delete':
        await localStorageService.deleteEntry(change.entityId);
        break;
    }
  }

  // Auto-sync on network reconnection
  setupAutoSync(): void {
    window.addEventListener('online', () => {
      useAppStore.getState().setOnlineStatus(true);
      this.syncData().catch(console.error);
    });

    window.addEventListener('offline', () => {
      useAppStore.getState().setOnlineStatus(false);
    });

    // Periodic sync when online
    setInterval(() => {
      if (navigator.onLine) {
        this.syncData().catch(console.error);
      }
    }, 5 * 60 * 1000); // Every 5 minutes
  }

  // Manual sync trigger
  async triggerSync(): Promise<void> {
    if (!navigator.onLine) {
      throw new Error('Cannot sync while offline');
    }
    
    return this.syncData();
  }

  // Get sync status
  getSyncStatus() {
    const { syncStatus, lastSyncAt, pendingChanges } = useAppStore.getState();
    return {
      status: syncStatus,
      lastSyncAt,
      pendingChangesCount: pendingChanges.length,
      isOnline: navigator.onLine,
    };
  }
}

export const syncService = new SyncService();