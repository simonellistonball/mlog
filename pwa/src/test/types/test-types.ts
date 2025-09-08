// Simplified type definitions for testing
export interface User {
  id: string;
  email: string;
  name?: string;
  isVerified: boolean;
  createdAt: Date;
  updatedAt: Date;
}

export interface Metric {
  id: string;
  userId: string;
  name: string;
  type: 'number' | 'boolean' | 'text' | 'scale';
  category?: string;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date;
}

export interface Entry {
  id: string;
  userId: string;
  metricId: string;
  value: any;
  loggedAt: Date;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date;
  syncVersion?: number;
}

export interface SyncQueueItem {
  id?: number;
  entityType: string;
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  data?: any;
  createdAt: Date;
  retryCount: number;
}

export interface SyncChange {
  entityType: string;
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  data: any;
  serverTimestamp: Date;
}

export interface LoginRequest {
  email: string;
  password: string;
}

export interface LoginResponse {
  accessToken: string;
  refreshToken: string;
  user: User;
}

export interface RegisterRequest {
  email: string;
  password: string;
  name?: string;
}

export interface MetricTemplate {
  id: string;
  name: string;
  type: string;
  category?: string;
}

export interface PaginatedResponse<T> {
  data: T[];
  total: number;
  page: number;
  limit: number;
}