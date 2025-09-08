import Dexie, { type Table } from 'dexie';
import type { User, Metric, Entry, SyncQueueItem } from '@/types';

class MLogDatabase extends Dexie {
  users!: Table<User>;
  metrics!: Table<Metric>;
  entries!: Table<Entry>;
  syncQueue!: Table<SyncQueueItem>;

  constructor() {
    super('MLogDatabase');
    
    this.version(1).stores({
      users: 'id, email',
      metrics: 'id, userId, name, type, category, createdAt, updatedAt, deletedAt',
      entries: 'id, userId, metricId, loggedAt, createdAt, updatedAt, deletedAt, syncVersion',
      syncQueue: '++id, entityType, entityId, operation, createdAt, retryCount',
    });
  }
}

export const db = new MLogDatabase();