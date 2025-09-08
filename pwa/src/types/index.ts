// Core domain types
export interface User {
  id: string;
  email: string;
  username: string;
  createdAt: Date;
  updatedAt: Date;
  preferences?: UserPreferences;
}

export interface UserPreferences {
  theme: 'light' | 'dark' | 'system';
  notifications: boolean;
  syncEnabled: boolean;
  defaultMetrics: string[];
}

export interface Metric {
  id: string;
  userId: string;
  name: string;
  description?: string;
  type: MetricType;
  config: MetricConfig;
  icon?: string;
  color?: string;
  category?: string;
  tags?: string[];
  isArchived: boolean;
  isFavorite: boolean;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date;
}

export type MetricType = 'COUNTER' | 'SCALE' | 'TIME' | 'BOOLEAN' | 'TEXT' | 'CHECKLIST';

export interface MetricConfig {
  // For SCALE type
  min?: number;
  max?: number;
  step?: number;
  unit?: string;
  
  // For TIME type
  format?: 'duration' | 'timestamp';
  
  // For CHECKLIST type
  options?: ChecklistOption[];
  
  // Common
  defaultValue?: any;
  required?: boolean;
  validation?: ValidationRule[];
}

export interface ChecklistOption {
  id: string;
  label: string;
  value: any;
  order: number;
}

export interface ValidationRule {
  type: 'min' | 'max' | 'pattern' | 'custom';
  value: any;
  message?: string;
}

export interface Entry {
  id: string;
  userId: string;
  metricId: string;
  value: any;
  note?: string;
  tags?: string[];
  location?: Location;
  attachments?: Attachment[];
  loggedAt: Date;
  deviceId?: string;
  syncVersion?: number;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date;
}

export interface Location {
  latitude: number;
  longitude: number;
  accuracy?: number;
  name?: string;
}

export interface Attachment {
  id: string;
  type: 'image' | 'audio' | 'file';
  url: string;
  thumbnail?: string;
  size: number;
  mimeType: string;
  metadata?: Record<string, any>;
}

export interface MetricTemplate {
  id: string;
  name: string;
  description: string;
  category: string;
  type: MetricType;
  config: MetricConfig;
  icon: string;
  color: string;
  tags: string[];
  popularity: number;
}

// API types
export interface PaginatedResponse<T> {
  data: T[];
  pagination: {
    page: number;
    limit: number;
    total: number;
    pages: number;
  };
}

export interface ApiError {
  error: string;
  message: string;
  statusCode: number;
  details?: any;
}

// Auth types
export interface AuthState {
  user: User | null;
  accessToken: string | null;
  refreshToken: string | null;
  isAuthenticated: boolean;
}

export interface LoginRequest {
  email: string;
  password: string;
  rememberMe?: boolean;
}

export interface LoginResponse {
  user: User;
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export interface RegisterRequest {
  email: string;
  password: string;
  username: string;
}

// Sync types
export type SyncStatus = 'idle' | 'syncing' | 'error' | 'offline';

export interface SyncQueueItem {
  id?: number;
  entityType: 'metric' | 'entry';
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  data?: any;
  createdAt: Date;
  retryCount: number;
}

export interface SyncDelta {
  changes: SyncChange[];
  syncVersion: number;
  timestamp: Date;
}

export interface SyncChange {
  entityType: 'metric' | 'entry';
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  data: any;
  serverTimestamp: Date;
  syncVersion: number;
}

// App state types
export interface AppStore {
  isOnline: boolean;
  syncStatus: SyncStatus;
  lastSyncAt: Date | null;
  pendingChanges: PendingChange[];
  
  setOnlineStatus: (isOnline: boolean) => void;
  setSyncStatus: (status: SyncStatus) => void;
  setLastSyncAt: (date: Date) => void;
  addPendingChange: (change: PendingChange) => void;
  removePendingChange: (id: string) => void;
  syncPendingChanges: () => Promise<void>;
}

export interface PendingChange {
  id: string;
  type: 'metric' | 'entry';
  action: 'create' | 'update' | 'delete';
  data: any;
  timestamp: Date;
}