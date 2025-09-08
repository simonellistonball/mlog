import { db } from './database';
import type { User, Metric, Entry, SyncQueueItem } from '@/types';

interface GetEntriesOptions {
  metricId?: string;
  startDate?: Date;
  endDate?: Date;
  limit?: number;
}

export class LocalStorageService {
  // User data
  async saveUser(user: User): Promise<void> {
    await db.users.put(user);
  }

  async getUser(userId: string): Promise<User | undefined> {
    return db.users.get(userId);
  }

  async clearUser(userId: string): Promise<void> {
    await db.users.delete(userId);
  }

  // Metrics
  async saveMetrics(metrics: Metric[]): Promise<void> {
    await db.metrics.bulkPut(metrics);
  }

  async getMetrics(userId: string): Promise<Metric[]> {
    const metrics = await db.metrics
      .where('userId')
      .equals(userId)
      .and(metric => !metric.deletedAt)
      .toArray();
    return metrics.sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());
  }

  async saveMetric(metric: Metric): Promise<void> {
    await db.metrics.put(metric);
  }

  async deleteMetric(metricId: string): Promise<void> {
    await db.metrics.update(metricId, { 
      deletedAt: new Date() 
    });
  }

  // Entries
  async saveEntries(entries: Entry[]): Promise<void> {
    await db.entries.bulkPut(entries);
  }

  async getEntries(
    userId: string, 
    options: GetEntriesOptions = {}
  ): Promise<Entry[]> {
    let query = db.entries
      .where('userId')
      .equals(userId)
      .and(entry => !entry.deletedAt);

    if (options.metricId) {
      query = query.and(entry => entry.metricId === options.metricId);
    }

    if (options.startDate) {
      query = query.and(entry => entry.loggedAt >= options.startDate!);
    }

    if (options.endDate) {
      query = query.and(entry => entry.loggedAt <= options.endDate!);
    }

    const entries = await query.toArray();
    const sorted = entries.sort((a, b) => b.loggedAt.getTime() - a.loggedAt.getTime());
    return sorted.slice(0, options.limit || 50);
  }

  async saveEntry(entry: Entry): Promise<void> {
    await db.entries.put(entry);
    
    // Add to sync queue if offline
    if (!navigator.onLine) {
      await this.addToSyncQueue({
        entityType: 'entry',
        entityId: entry.id,
        operation: 'create',
        data: entry,
      });
    }
  }

  async updateEntry(entryId: string, updates: Partial<Entry>): Promise<void> {
    await db.entries.update(entryId, {
      ...updates,
      updatedAt: new Date(),
    });

    if (!navigator.onLine) {
      await this.addToSyncQueue({
        entityType: 'entry',
        entityId: entryId,
        operation: 'update',
        data: updates,
      });
    }
  }

  async deleteEntry(entryId: string): Promise<void> {
    await db.entries.update(entryId, { 
      deletedAt: new Date() 
    });

    if (!navigator.onLine) {
      await this.addToSyncQueue({
        entityType: 'entry',
        entityId: entryId,
        operation: 'delete',
      });
    }
  }

  // Sync queue management
  async addToSyncQueue(item: Omit<SyncQueueItem, 'id' | 'createdAt' | 'retryCount'>): Promise<void> {
    await db.syncQueue.add({
      ...item,
      createdAt: new Date(),
      retryCount: 0,
    });
  }

  async getSyncQueue(): Promise<SyncQueueItem[]> {
    const items = await db.syncQueue.toArray();
    return items.sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());
  }

  async clearSyncQueue(): Promise<void> {
    await db.syncQueue.clear();
  }

  async removeSyncQueueItem(id: number): Promise<void> {
    await db.syncQueue.delete(id);
  }

  async updateSyncQueueItem(id: number, updates: Partial<SyncQueueItem>): Promise<void> {
    await db.syncQueue.update(id, updates);
  }

  // Data management
  async clearUserData(userId: string): Promise<void> {
    await db.transaction('rw', db.users, db.metrics, db.entries, db.syncQueue, async () => {
      await db.users.where('id').equals(userId).delete();
      await db.metrics.where('userId').equals(userId).delete();
      await db.entries.where('userId').equals(userId).delete();
      await db.syncQueue.clear(); // Clear all sync items for simplicity
    });
  }

  async getStorageUsage(): Promise<{ used: number; available: number }> {
    if ('storage' in navigator && 'estimate' in navigator.storage) {
      const estimate = await navigator.storage.estimate();
      return {
        used: estimate.usage || 0,
        available: estimate.quota || 0,
      };
    }
    return { used: 0, available: 0 };
  }
}

export const localStorageService = new LocalStorageService();