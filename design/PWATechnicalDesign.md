# PWA Technical Design Document

## Overview

This document outlines the technical implementation for the mLog Progressive Web App (PWA), which serves as the primary web interface and cross-platform client. The PWA provides native-like experience with offline functionality, fast performance, and seamless sync capabilities.

## PWA Architecture

### Technology Stack

**Core Framework:**
- React 19+ with TypeScript
- Vite (build tool and dev server)
- React Router 6 (routing)

**State Management:**
- Zustand (global state)
- React Query/TanStack Query (server state)
- React Hook Form (form state)

**UI & Styling:**
- Radix UI (headless components)
- Tailwind CSS (utility-first styling)
- Framer Motion (animations)
- Lucide React (icons)

**PWA Features:**
- Workbox (service worker)
- IndexedDB via Dexie.js (local storage)
- Web Push API (notifications)
- Web Share API (sharing)
- Cache API (offline support)

**Development Tools:**
- Vitest (testing framework)
- React Testing Library (component testing)
- Playwright (E2E testing)
- Storybook (component development)

## Project Structure

```
pwa/
├── public/
│   ├── icons/
│   ├── manifest.json
│   └── sw.js
├── src/
│   ├── components/
│   │   ├── ui/           # Reusable UI components
│   │   ├── forms/        # Form components
│   │   ├── charts/       # Visualization components
│   │   └── layout/       # Layout components
│   ├── pages/
│   │   ├── auth/         # Authentication pages
│   │   ├── dashboard/    # Dashboard and analytics
│   │   ├── metrics/      # Metric management
│   │   └── logging/      # Quick logging interface
│   ├── hooks/            # Custom React hooks
│   ├── services/         # API and business logic
│   ├── stores/           # Zustand stores
│   ├── utils/            # Utility functions
│   ├── types/            # TypeScript type definitions
│   └── constants/        # App constants
├── tests/
│   ├── components/
│   ├── e2e/
│   └── utils/
└── docs/
```

## Core Components

### App Shell

```typescript
// src/App.tsx
import React from 'react';
import { BrowserRouter } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { Toaster } from 'sonner';
import { AppRoutes } from './routes/AppRoutes';
import { AuthProvider } from './providers/AuthProvider';
import { OfflineProvider } from './providers/OfflineProvider';
import { PWAProvider } from './providers/PWAProvider';

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 5 * 60 * 1000, // 5 minutes
      cacheTime: 10 * 60 * 1000, // 10 minutes
      retry: (failureCount, error) => {
        if (error?.status === 401) return false;
        return failureCount < 3;
      },
    },
  },
});

export default function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <BrowserRouter>
        <AuthProvider>
          <OfflineProvider>
            <PWAProvider>
              <div className="min-h-screen bg-background font-sans antialiased">
                <AppRoutes />
                <Toaster position="top-right" />
              </div>
            </PWAProvider>
          </OfflineProvider>
        </AuthProvider>
      </BrowserRouter>
    </QueryClientProvider>
  );
}
```

### State Management

```typescript
// src/stores/authStore.ts
import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import type { User, AuthState } from '../types/auth';

interface AuthStore extends AuthState {
  login: (email: string, password: string) => Promise<void>;
  logout: () => void;
  refreshToken: () => Promise<void>;
  setUser: (user: User | null) => void;
}

export const useAuthStore = create<AuthStore>()(
  persist(
    (set, get) => ({
      user: null,
      accessToken: null,
      refreshToken: null,
      isAuthenticated: false,

      login: async (email: string, password: string) => {
        try {
          const response = await authService.login(email, password);
          set({
            user: response.user,
            accessToken: response.accessToken,
            refreshToken: response.refreshToken,
            isAuthenticated: true,
          });
        } catch (error) {
          throw error;
        }
      },

      logout: () => {
        authService.logout();
        set({
          user: null,
          accessToken: null,
          refreshToken: null,
          isAuthenticated: false,
        });
      },

      refreshToken: async () => {
        const { refreshToken } = get();
        if (!refreshToken) {
          throw new Error('No refresh token available');
        }

        try {
          const response = await authService.refreshToken(refreshToken);
          set({
            user: response.user,
            accessToken: response.accessToken,
            refreshToken: response.refreshToken,
          });
        } catch (error) {
          get().logout();
          throw error;
        }
      },

      setUser: (user: User | null) => {
        set({ user });
      },
    }),
    {
      name: 'mlog-auth',
      partialize: (state) => ({
        refreshToken: state.refreshToken,
        user: state.user,
      }),
    }
  )
);

// src/stores/appStore.ts
export const useAppStore = create<AppStore>((set, get) => ({
  isOnline: navigator.onLine,
  syncStatus: 'idle',
  lastSyncAt: null,
  pendingChanges: [],

  setOnlineStatus: (isOnline: boolean) => {
    set({ isOnline });
    if (isOnline) {
      get().syncPendingChanges();
    }
  },

  setSyncStatus: (status: SyncStatus) => {
    set({ syncStatus });
  },

  addPendingChange: (change: PendingChange) => {
    set((state) => ({
      pendingChanges: [...state.pendingChanges, change],
    }));
  },

  syncPendingChanges: async () => {
    const { pendingChanges, isOnline } = get();
    if (!isOnline || pendingChanges.length === 0) return;

    set({ syncStatus: 'syncing' });
    
    try {
      await syncService.uploadChanges(pendingChanges);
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
```

### Service Worker Implementation

```typescript
// public/sw.js
import { precacheAndRoute, cleanupOutdatedCaches } from 'workbox-precaching';
import { registerRoute, NavigationRoute } from 'workbox-routing';
import { NetworkFirst, CacheFirst, StaleWhileRevalidate } from 'workbox-strategies';
import { BackgroundSync } from 'workbox-background-sync';

// Precache static assets
precacheAndRoute(self.__WB_MANIFEST);
cleanupOutdatedCaches();

// Network-first strategy for API calls
registerRoute(
  ({ url }) => url.pathname.startsWith('/api/'),
  new NetworkFirst({
    cacheName: 'api-cache',
    networkTimeoutSeconds: 5,
    plugins: [
      {
        cacheKeyWillBeUsed: async ({ request }) => {
          // Remove query parameters for caching
          const url = new URL(request.url);
          url.search = '';
          return url.href;
        },
      },
    ],
  })
);

// Cache-first for static assets
registerRoute(
  ({ request }) => 
    request.destination === 'image' || 
    request.destination === 'script' || 
    request.destination === 'style',
  new CacheFirst({
    cacheName: 'static-assets',
    plugins: [
      {
        cacheWillUpdate: async ({ response }) => {
          return response.status === 200 ? response : null;
        },
      },
    ],
  })
);

// Stale-while-revalidate for navigation
const navigationRoute = new NavigationRoute(
  new StaleWhileRevalidate({
    cacheName: 'navigations',
  })
);
registerRoute(navigationRoute);

// Background sync for failed requests
const bgSync = new BackgroundSync('api-queue', {
  maxRetentionTime: 24 * 60, // 24 hours
});

registerRoute(
  ({ url, request }) => 
    url.pathname.startsWith('/api/') && 
    (request.method === 'POST' || request.method === 'PUT' || request.method === 'DELETE'),
  new NetworkFirst({
    cacheName: 'api-mutations',
    plugins: [bgSync],
  })
);

// Handle push notifications
self.addEventListener('push', (event) => {
  const data = event.data?.json() || {};
  
  const options = {
    body: data.body,
    icon: '/icons/icon-192x192.png',
    badge: '/icons/badge-72x72.png',
    tag: data.tag || 'default',
    data: data.data,
    actions: data.actions || [],
  };

  event.waitUntil(
    self.registration.showNotification(data.title || 'mLog', options)
  );
});

// Handle notification clicks
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  
  const url = event.notification.data?.url || '/';
  
  event.waitUntil(
    clients.matchAll({ type: 'window' }).then((clientList) => {
      // Check if app is already open
      for (const client of clientList) {
        if (client.url === url && 'focus' in client) {
          return client.focus();
        }
      }
      
      // Open new window
      if (clients.openWindow) {
        return clients.openWindow(url);
      }
    })
  );
});
```

### Local Storage & Offline Support

```typescript
// src/services/localStorageService.ts
import Dexie, { Table } from 'dexie';
import type { Metric, Entry, User } from '../types';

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

export class LocalStorageService {
  // User data
  async saveUser(user: User): Promise<void> {
    await db.users.put(user);
  }

  async getUser(userId: string): Promise<User | undefined> {
    return db.users.get(userId);
  }

  // Metrics
  async saveMetrics(metrics: Metric[]): Promise<void> {
    await db.metrics.bulkPut(metrics);
  }

  async getMetrics(userId: string): Promise<Metric[]> {
    return db.metrics
      .where('userId')
      .equals(userId)
      .and(metric => !metric.deletedAt)
      .orderBy('createdAt')
      .toArray();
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

    return query
      .orderBy('loggedAt')
      .reverse()
      .limit(options.limit || 50)
      .toArray();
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
    return db.syncQueue.orderBy('createdAt').toArray();
  }

  async clearSyncQueue(): Promise<void> {
    await db.syncQueue.clear();
  }

  async removeSyncQueueItem(id: number): Promise<void> {
    await db.syncQueue.delete(id);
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
```

### API Service Layer

```typescript
// src/services/apiService.ts
import axios, { AxiosInstance, AxiosResponse } from 'axios';
import { useAuthStore } from '../stores/authStore';

class ApiService {
  private client: AxiosInstance;

  constructor() {
    this.client = axios.create({
      baseURL: import.meta.env.VITE_API_BASE_URL || 'http://localhost:3001/api/v1',
      timeout: 10000,
      headers: {
        'Content-Type': 'application/json',
      },
    });

    this.setupInterceptors();
  }

  private setupInterceptors(): void {
    // Request interceptor for auth token
    this.client.interceptors.request.use(
      (config) => {
        const { accessToken } = useAuthStore.getState();
        if (accessToken) {
          config.headers.Authorization = `Bearer ${accessToken}`;
        }
        return config;
      },
      (error) => Promise.reject(error)
    );

    // Response interceptor for token refresh
    this.client.interceptors.response.use(
      (response) => response,
      async (error) => {
        const originalRequest = error.config;

        if (error.response?.status === 401 && !originalRequest._retry) {
          originalRequest._retry = true;

          try {
            await useAuthStore.getState().refreshToken();
            const { accessToken } = useAuthStore.getState();
            originalRequest.headers.Authorization = `Bearer ${accessToken}`;
            return this.client(originalRequest);
          } catch (refreshError) {
            useAuthStore.getState().logout();
            window.location.href = '/login';
            return Promise.reject(refreshError);
          }
        }

        return Promise.reject(error);
      }
    );
  }

  // Generic HTTP methods
  async get<T>(url: string, params?: any): Promise<T> {
    const response = await this.client.get<T>(url, { params });
    return response.data;
  }

  async post<T>(url: string, data?: any): Promise<T> {
    const response = await this.client.post<T>(url, data);
    return response.data;
  }

  async put<T>(url: string, data?: any): Promise<T> {
    const response = await this.client.put<T>(url, data);
    return response.data;
  }

  async delete<T>(url: string): Promise<T> {
    const response = await this.client.delete<T>(url);
    return response.data;
  }

  // Batch operations
  async postBatch<T>(url: string, items: any[]): Promise<T> {
    // Split large batches into smaller chunks
    const chunkSize = 50;
    const chunks = [];
    
    for (let i = 0; i < items.length; i += chunkSize) {
      chunks.push(items.slice(i, i + chunkSize));
    }

    const results = await Promise.all(
      chunks.map(chunk => this.post<T>(url, chunk))
    );

    return results.flat() as T;
  }
}

export const apiService = new ApiService();

// Specific API services
export class MetricsApiService {
  async getMetrics(): Promise<Metric[]> {
    return apiService.get<Metric[]>('/metrics');
  }

  async createMetric(metric: CreateMetricRequest): Promise<Metric> {
    return apiService.post<Metric>('/metrics', metric);
  }

  async updateMetric(id: string, updates: UpdateMetricRequest): Promise<Metric> {
    return apiService.put<Metric>(`/metrics/${id}`, updates);
  }

  async deleteMetric(id: string): Promise<void> {
    return apiService.delete<void>(`/metrics/${id}`);
  }

  async getTemplates(): Promise<MetricTemplate[]> {
    return apiService.get<MetricTemplate[]>('/metrics/templates');
  }
}

export class EntriesApiService {
  async getEntries(options: GetEntriesOptions = {}): Promise<PaginatedEntries> {
    return apiService.get<PaginatedEntries>('/entries', options);
  }

  async createEntry(entry: CreateEntryRequest): Promise<Entry> {
    return apiService.post<Entry>('/entries', entry);
  }

  async createBatchEntries(entries: CreateEntryRequest[]): Promise<Entry[]> {
    return apiService.postBatch<Entry[]>('/entries/batch', entries);
  }

  async updateEntry(id: string, updates: UpdateEntryRequest): Promise<Entry> {
    return apiService.put<Entry>(`/entries/${id}`, updates);
  }

  async deleteEntry(id: string): Promise<void> {
    return apiService.delete<void>(`/entries/${id}`);
  }
}

export const metricsApi = new MetricsApiService();
export const entriesApi = new EntriesApiService();
```

### Sync Service

```typescript
// src/services/syncService.ts
import { localStorageService } from './localStorageService';
import { apiService } from './apiService';
import { useAppStore } from '../stores/appStore';

export class SyncService {
  private syncInProgress = false;
  private lastSyncVersion = 0;

  async syncData(): Promise<void> {
    if (this.syncInProgress || !navigator.onLine) {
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
    }, {} as Record<string, any[]>);

    // Upload changes
    for (const [entityType, changes] of Object.entries(groupedChanges)) {
      try {
        await this.uploadEntityChanges(entityType, changes);
        
        // Remove successful items from queue
        for (const change of changes) {
          await localStorageService.removeSyncQueueItem(change.id);
        }
      } catch (error) {
        console.error(`Failed to upload ${entityType} changes:`, error);
        
        // Increment retry count for failed items
        for (const change of changes) {
          if (change.retryCount < 3) {
            await localStorageService.updateSyncQueueItem(change.id, {
              retryCount: change.retryCount + 1,
            });
          }
        }
      }
    }
  }

  private async uploadEntityChanges(entityType: string, changes: any[]): Promise<void> {
    const syncData = changes.map(change => ({
      entityType: change.entityType,
      entityId: change.entityId,
      operation: change.operation,
      data: change.data,
      clientTimestamp: change.createdAt,
    }));

    await apiService.post('/sync/upload', { changes: syncData });
  }

  private async downloadServerChanges(): Promise<void> {
    const { user } = useAuthStore.getState();
    if (!user) return;

    // Get delta changes from server
    const deltaResponse = await apiService.get<SyncDelta>('/sync/delta', {
      since: this.lastSyncVersion,
    });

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
        await localStorageService.saveMetric(change.data as Metric);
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
        await localStorageService.saveEntry(change.data as Entry);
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
}

export const syncService = new SyncService();
```

### Quick Logging Components

```typescript
// src/components/QuickLogging/QuickLogInterface.tsx
import React, { useState, useEffect } from 'react';
import { Button } from '../ui/button';
import { Card } from '../ui/card';
import { useMetrics } from '../../hooks/useMetrics';
import { useCreateEntry } from '../../hooks/useEntries';
import { QuickActionGrid } from './QuickActionGrid';
import { VoiceInput } from './VoiceInput';
import { ManualEntry } from './ManualEntry';

interface QuickLogInterfaceProps {
  onEntryCreated?: (entry: Entry) => void;
}

export function QuickLogInterface({ onEntryCreated }: QuickLogInterfaceProps) {
  const [activeMode, setActiveMode] = useState<'grid' | 'voice' | 'manual'>('grid');
  const { data: metrics = [] } = useMetrics();
  const createEntryMutation = useCreateEntry();

  const handleQuickLog = async (metricId: string, value: any) => {
    try {
      const entry = await createEntryMutation.mutateAsync({
        metricId,
        value,
        loggedAt: new Date(),
        deviceId: getDeviceId(),
      });
      
      onEntryCreated?.(entry);
      
      // Show success feedback
      showToast('Entry logged successfully!', 'success');
      
      // Haptic feedback if available
      if ('vibrate' in navigator) {
        navigator.vibrate(50);
      }
    } catch (error) {
      showToast('Failed to log entry', 'error');
    }
  };

  return (
    <Card className="p-6">
      <div className="flex gap-2 mb-6">
        <Button
          variant={activeMode === 'grid' ? 'default' : 'outline'}
          onClick={() => setActiveMode('grid')}
          className="flex-1"
        >
          Quick Actions
        </Button>
        <Button
          variant={activeMode === 'voice' ? 'default' : 'outline'}
          onClick={() => setActiveMode('voice')}
          className="flex-1"
        >
          Voice
        </Button>
        <Button
          variant={activeMode === 'manual' ? 'default' : 'outline'}
          onClick={() => setActiveMode('manual')}
          className="flex-1"
        >
          Manual
        </Button>
      </div>

      {activeMode === 'grid' && (
        <QuickActionGrid metrics={metrics} onQuickLog={handleQuickLog} />
      )}
      
      {activeMode === 'voice' && (
        <VoiceInput onEntryParsed={handleQuickLog} />
      )}
      
      {activeMode === 'manual' && (
        <ManualEntry metrics={metrics} onEntryCreated={handleQuickLog} />
      )}
    </Card>
  );
}

// src/components/QuickLogging/QuickActionGrid.tsx
export function QuickActionGrid({ metrics, onQuickLog }: QuickActionGridProps) {
  const [favoriteMetrics, setFavoriteMetrics] = useState<string[]>([]);

  const quickActions = useMemo(() => {
    return metrics
      .filter(metric => favoriteMetrics.includes(metric.id))
      .slice(0, 6)
      .map(metric => ({
        id: metric.id,
        name: metric.name,
        icon: metric.icon,
        color: metric.color,
        defaultValue: getDefaultValue(metric),
      }));
  }, [metrics, favoriteMetrics]);

  return (
    <div className="grid grid-cols-2 gap-3">
      {quickActions.map((action) => (
        <Button
          key={action.id}
          variant="outline"
          className="h-20 flex flex-col gap-2 border-2 hover:border-primary transition-colors"
          style={{ borderColor: action.color }}
          onClick={() => onQuickLog(action.id, action.defaultValue)}
        >
          <span className="text-2xl">{action.icon}</span>
          <span className="text-sm font-medium">{action.name}</span>
        </Button>
      ))}
      
      {quickActions.length < 6 && (
        <Button
          variant="dashed"
          className="h-20 flex flex-col gap-2"
          onClick={() => setShowCustomizeModal(true)}
        >
          <Plus className="w-6 h-6" />
          <span className="text-sm">Add Action</span>
        </Button>
      )}
    </div>
  );
}

// src/components/QuickLogging/VoiceInput.tsx
export function VoiceInput({ onEntryParsed }: VoiceInputProps) {
  const [isListening, setIsListening] = useState(false);
  const [transcript, setTranscript] = useState('');
  const [isProcessing, setIsProcessing] = useState(false);

  const startListening = () => {
    if (!('webkitSpeechRecognition' in window)) {
      showToast('Speech recognition not supported', 'error');
      return;
    }

    const recognition = new webkitSpeechRecognition();
    recognition.continuous = false;
    recognition.interimResults = true;
    recognition.lang = 'en-US';

    recognition.onstart = () => {
      setIsListening(true);
      setTranscript('');
    };

    recognition.onresult = (event) => {
      const result = event.results[event.results.length - 1];
      setTranscript(result[0].transcript);
    };

    recognition.onend = () => {
      setIsListening(false);
      if (transcript.trim()) {
        processVoiceInput(transcript);
      }
    };

    recognition.onerror = (event) => {
      setIsListening(false);
      showToast('Speech recognition error', 'error');
    };

    recognition.start();
  };

  const processVoiceInput = async (text: string) => {
    setIsProcessing(true);
    
    try {
      // Parse voice input using AI service
      const parsed = await aiService.parseVoiceInput(text);
      
      for (const entry of parsed.entries) {
        await onEntryParsed(entry.metricId, entry.value);
      }
      
      setTranscript('');
      showToast(`Logged ${parsed.entries.length} entries`, 'success');
    } catch (error) {
      showToast('Failed to process voice input', 'error');
    } finally {
      setIsProcessing(false);
    }
  };

  return (
    <div className="text-center space-y-4">
      <Button
        size="lg"
        variant={isListening ? 'destructive' : 'default'}
        onClick={isListening ? () => {} : startListening}
        disabled={isProcessing}
        className="w-32 h-32 rounded-full"
      >
        {isListening ? (
          <MicOff className="w-8 h-8" />
        ) : (
          <Mic className="w-8 h-8" />
        )}
      </Button>
      
      <div className="space-y-2">
        <p className="text-sm text-muted-foreground">
          {isListening ? 'Listening...' : 'Tap to speak'}
        </p>
        
        {transcript && (
          <p className="text-sm p-3 bg-muted rounded-lg">
            "{transcript}"
          </p>
        )}
        
        {isProcessing && (
          <p className="text-sm text-muted-foreground">
            Processing...
          </p>
        )}
      </div>
      
      <div className="text-xs text-muted-foreground space-y-1">
        <p>Try saying:</p>
        <p>"I slept 8 hours and feel great"</p>
        <p>"Had coffee at 9am, mood is 7 out of 10"</p>
        <p>"Ran 5 miles in 45 minutes"</p>
      </div>
    </div>
  );
}
```

### PWA Manifest & Installation

```json
// public/manifest.json
{
  "name": "mLog - Universal Life Logging",
  "short_name": "mLog",
  "description": "Track any aspect of your life with minimal friction",
  "start_url": "/",
  "display": "standalone",
  "display_override": ["window-controls-overlay"],
  "background_color": "#ffffff",
  "theme_color": "#3b82f6",
  "orientation": "portrait-primary",
  "categories": ["health", "lifestyle", "productivity"],
  "lang": "en",
  "dir": "ltr",
  "scope": "/",
  
  "icons": [
    {
      "src": "/icons/icon-72x72.png",
      "sizes": "72x72",
      "type": "image/png"
    },
    {
      "src": "/icons/icon-96x96.png",
      "sizes": "96x96",
      "type": "image/png"
    },
    {
      "src": "/icons/icon-128x128.png",
      "sizes": "128x128",
      "type": "image/png"
    },
    {
      "src": "/icons/icon-144x144.png",
      "sizes": "144x144",
      "type": "image/png"
    },
    {
      "src": "/icons/icon-152x152.png",
      "sizes": "152x152",
      "type": "image/png"
    },
    {
      "src": "/icons/icon-192x192.png",
      "sizes": "192x192",
      "type": "image/png",
      "purpose": "any maskable"
    },
    {
      "src": "/icons/icon-384x384.png",
      "sizes": "384x384",
      "type": "image/png"
    },
    {
      "src": "/icons/icon-512x512.png",
      "sizes": "512x512",
      "type": "image/png"
    }
  ],
  
  "screenshots": [
    {
      "src": "/screenshots/desktop-dashboard.png",
      "sizes": "1280x720",
      "type": "image/png",
      "form_factor": "wide",
      "label": "Dashboard view on desktop"
    },
    {
      "src": "/screenshots/mobile-logging.png",
      "sizes": "375x812",
      "type": "image/png",
      "form_factor": "narrow",
      "label": "Quick logging on mobile"
    }
  ],
  
  "shortcuts": [
    {
      "name": "Quick Log",
      "short_name": "Log",
      "description": "Open quick logging interface",
      "url": "/log",
      "icons": [
        {
          "src": "/icons/shortcut-log.png",
          "sizes": "192x192"
        }
      ]
    },
    {
      "name": "Dashboard",
      "short_name": "Dashboard",
      "description": "View your analytics dashboard",
      "url": "/dashboard",
      "icons": [
        {
          "src": "/icons/shortcut-dashboard.png",
          "sizes": "192x192"
        }
      ]
    }
  ],
  
  "share_target": {
    "action": "/share",
    "method": "GET",
    "params": {
      "title": "title",
      "text": "text",
      "url": "url"
    }
  },
  
  "protocol_handlers": [
    {
      "protocol": "mlog",
      "url": "/app?action=%s"
    }
  ]
}
```

### Performance Optimization

```typescript
// src/utils/performance.ts
import { startTransition } from 'react';

// Code splitting
export const LazyDashboard = lazy(() => import('../pages/Dashboard'));
export const LazyMetrics = lazy(() => import('../pages/Metrics'));
export const LazyAnalytics = lazy(() => import('../pages/Analytics'));

// Image optimization
export const optimizeImage = (file: File, maxWidth = 800, quality = 0.8): Promise<Blob> => {
  return new Promise((resolve) => {
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d')!;
    const img = new Image();

    img.onload = () => {
      const ratio = Math.min(maxWidth / img.width, maxWidth / img.height);
      canvas.width = img.width * ratio;
      canvas.height = img.height * ratio;

      ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
      canvas.toBlob(resolve, 'image/jpeg', quality);
    };

    img.src = URL.createObjectURL(file);
  });
};

// Virtual scrolling for large lists
export const VirtualizedEntryList = ({ entries }: { entries: Entry[] }) => {
  const [visibleRange, setVisibleRange] = useState({ start: 0, end: 50 });
  const containerRef = useRef<HTMLDivElement>(null);

  const handleScroll = useCallback(
    throttle((e: Event) => {
      const container = e.target as HTMLElement;
      const scrollTop = container.scrollTop;
      const itemHeight = 80; // Approximate height per item
      const containerHeight = container.clientHeight;
      
      const start = Math.floor(scrollTop / itemHeight);
      const end = Math.min(
        start + Math.ceil(containerHeight / itemHeight) + 5,
        entries.length
      );
      
      startTransition(() => {
        setVisibleRange({ start, end });
      });
    }, 16),
    [entries.length]
  );

  const visibleEntries = entries.slice(visibleRange.start, visibleRange.end);
  const offsetY = visibleRange.start * 80;

  return (
    <div
      ref={containerRef}
      className="h-96 overflow-auto"
      onScroll={handleScroll}
    >
      <div style={{ height: entries.length * 80, position: 'relative' }}>
        <div style={{ transform: `translateY(${offsetY}px)` }}>
          {visibleEntries.map((entry, index) => (
            <EntryItem key={entry.id} entry={entry} />
          ))}
        </div>
      </div>
    </div>
  );
};

// Bundle size monitoring
if (process.env.NODE_ENV === 'development') {
  import('webpack-bundle-analyzer').then(({ BundleAnalyzerPlugin }) => {
    console.log('Bundle analysis available at http://localhost:8888');
  });
}
```

### Testing Strategy

```typescript
// tests/components/QuickLogInterface.test.tsx
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { QuickLogInterface } from '../../src/components/QuickLogging/QuickLogInterface';

const createTestQueryClient = () => new QueryClient({
  defaultOptions: {
    queries: { retry: false },
    mutations: { retry: false },
  },
});

const Wrapper = ({ children }: { children: React.ReactNode }) => (
  <QueryClientProvider client={createTestQueryClient()}>
    {children}
  </QueryClientProvider>
);

describe('QuickLogInterface', () => {
  it('renders quick action grid by default', () => {
    render(<QuickLogInterface />, { wrapper: Wrapper });
    
    expect(screen.getByText('Quick Actions')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /quick actions/i })).toHaveClass('bg-primary');
  });

  it('switches to voice mode when voice button is clicked', () => {
    render(<QuickLogInterface />, { wrapper: Wrapper });
    
    fireEvent.click(screen.getByRole('button', { name: /voice/i }));
    
    expect(screen.getByText('Tap to speak')).toBeInTheDocument();
  });

  it('creates entry when quick action is clicked', async () => {
    const mockOnEntryCreated = jest.fn();
    
    render(
      <QuickLogInterface onEntryCreated={mockOnEntryCreated} />,
      { wrapper: Wrapper }
    );
    
    // Mock metrics data
    jest.spyOn(require('../../src/hooks/useMetrics'), 'useMetrics')
      .mockReturnValue({
        data: [{ id: '1', name: 'Mood', type: 'SCALE', config: { min: 1, max: 10 } }],
      });
    
    const quickActionButton = screen.getByRole('button', { name: /mood/i });
    fireEvent.click(quickActionButton);
    
    await waitFor(() => {
      expect(mockOnEntryCreated).toHaveBeenCalled();
    });
  });
});

// tests/e2e/logging.spec.ts (Playwright)
import { test, expect } from '@playwright/test';

test.describe('Quick Logging', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/');
    await page.getByRole('button', { name: /log in/i }).click();
    await page.fill('input[type="email"]', 'test@example.com');
    await page.fill('input[type="password"]', 'password123');
    await page.getByRole('button', { name: /log in/i }).click();
  });

  test('can log entry via quick action', async ({ page }) => {
    await page.getByRole('button', { name: /water/i }).click();
    
    await expect(page.getByText('Entry logged successfully!')).toBeVisible();
  });

  test('works offline', async ({ page, context }) => {
    // Simulate offline mode
    await context.setOffline(true);
    
    await page.getByRole('button', { name: /mood/i }).click();
    
    // Should still work offline
    await expect(page.getByText('Entry logged successfully!')).toBeVisible();
    
    // Go back online and verify sync
    await context.setOffline(false);
    await page.reload();
    
    // Entry should be visible after sync
    await expect(page.getByText('Mood: 7')).toBeVisible();
  });
});
```

This PWA technical design provides a comprehensive foundation for building a high-performance, offline-capable web application that delivers native-like experience across all devices while maintaining synchronization with the backend services.