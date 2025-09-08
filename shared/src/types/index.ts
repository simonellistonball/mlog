export interface User {
  id: string;
  email: string;
  createdAt: Date;
  updatedAt: Date;
  subscriptionTier: 'FREE' | 'PRO' | 'TEAM';
  timezone: string;
  preferences: Record<string, unknown>;
}

export interface Metric {
  id: string;
  userId: string;
  name: string;
  type: 'NUMBER' | 'SCALE' | 'BOOLEAN' | 'TEXT' | 'DURATION' | 'CHOICE';
  config: Record<string, unknown>;
  isTemplate: boolean;
  category: string;
  icon: string;
  color: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface Entry {
  id: string;
  userId: string;
  metricId: string;
  value: unknown;
  loggedAt: Date;
  createdAt: Date;
  updatedAt: Date;
  deviceId: string;
  syncVersion: number;
  deletedAt?: Date;
  tags: string[];
  location?: {
    latitude: number;
    longitude: number;
  };
  attachments: string[];
}

export interface SyncState {
  userId: string;
  deviceId: string;
  lastSyncVersion: number;
  lastSyncAt: Date;
}