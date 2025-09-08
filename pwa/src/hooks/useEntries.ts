import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { entriesApi } from '@/services/apiService';
import { localStorageService } from '@/services/localStorageService';
import { guestMetricsService } from '@/services/guestMetricsService';
import { useAuth } from '@/providers/AuthProvider';
import { useOffline } from '@/providers/OfflineProvider';
import { useAppStore } from '@/stores/appStore';
import type { Entry } from '@/types';
import { getDeviceId } from '@/utils/device';

interface UseEntriesOptions {
  metricId?: string;
  startDate?: Date;
  endDate?: Date;
  limit?: number;
}

export function useEntries(options: UseEntriesOptions = {}) {
  const { user } = useAuth();
  const { isOnline } = useOffline();

  return useQuery({
    queryKey: ['entries', user?.id || 'guest', options],
    queryFn: async () => {
      if (!user) {
        // Return guest entries when not authenticated
        const guestEntries = guestMetricsService.getQueuedEntries();
        // Filter guest entries by metricId if specified
        if (options.metricId) {
          return guestEntries.filter(entry => entry.metricId === options.metricId);
        }
        return guestEntries;
      }

      if (isOnline) {
        const response = await entriesApi.getEntries({
          metricId: options.metricId,
          startDate: options.startDate?.toISOString(),
          endDate: options.endDate?.toISOString(),
          limit: options.limit,
        });
        
        // Save to local storage for offline access
        await localStorageService.saveEntries(response.data);
        return response.data;
      } else {
        // Return from local storage when offline
        return localStorageService.getEntries(user.id, options);
      }
    },
    staleTime: 2 * 60 * 1000, // 2 minutes
  });
}

export function useCreateEntry() {
  const queryClient = useQueryClient();
  const { user } = useAuth();
  const { isOnline } = useOffline();
  const addPendingChange = useAppStore((state) => state.addPendingChange);

  return useMutation({
    mutationFn: async (entry: Partial<Entry>) => {
      const baseEntry = {
        ...entry,
        id: `entry-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`,
        deviceId: entry.deviceId || getDeviceId(),
        createdAt: new Date(),
        updatedAt: new Date(),
        loggedAt: entry.loggedAt || new Date(),
      };

      if (!user) {
        // Save as guest entry when not authenticated
        return guestMetricsService.saveGuestEntry(baseEntry as Omit<Entry, 'userId'>);
      }

      const newEntry: Entry = {
        ...baseEntry,
        userId: user.id,
      } as Entry;

      if (isOnline) {
        return entriesApi.createEntry(newEntry);
      } else {
        await localStorageService.saveEntry(newEntry);
        
        // Add to pending changes
        addPendingChange({
          id: newEntry.id,
          type: 'entry',
          action: 'create',
          data: newEntry,
          timestamp: new Date(),
        });
        
        return newEntry;
      }
    },
    onSuccess: (_, variables) => {
      queryClient.invalidateQueries({ queryKey: ['entries'] });
      if (variables.metricId) {
        queryClient.invalidateQueries({ 
          queryKey: ['entries', undefined, { metricId: variables.metricId }] 
        });
      }
    },
  });
}

export function useUpdateEntry() {
  const queryClient = useQueryClient();
  const { isOnline } = useOffline();
  const addPendingChange = useAppStore((state) => state.addPendingChange);

  return useMutation({
    mutationFn: async ({ id, updates }: { id: string; updates: Partial<Entry> }) => {
      if (isOnline) {
        return entriesApi.updateEntry(id, updates);
      } else {
        await localStorageService.updateEntry(id, updates);
        
        // Add to pending changes
        addPendingChange({
          id: `update-${id}-${Date.now()}`,
          type: 'entry',
          action: 'update',
          data: { id, updates },
          timestamp: new Date(),
        });
        
        return { ...updates, id };
      }
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['entries'] });
    },
  });
}

export function useDeleteEntry() {
  const queryClient = useQueryClient();
  const { isOnline } = useOffline();
  const addPendingChange = useAppStore((state) => state.addPendingChange);

  return useMutation({
    mutationFn: async (entryId: string) => {
      if (isOnline) {
        return entriesApi.deleteEntry(entryId);
      } else {
        await localStorageService.deleteEntry(entryId);
        
        // Add to pending changes
        addPendingChange({
          id: `delete-${entryId}-${Date.now()}`,
          type: 'entry',
          action: 'delete',
          data: { id: entryId },
          timestamp: new Date(),
        });
      }
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['entries'] });
    },
  });
}

export function useBatchCreateEntries() {
  const queryClient = useQueryClient();
  const { user } = useAuth();
  const { isOnline } = useOffline();
  const addPendingChange = useAppStore((state) => state.addPendingChange);

  return useMutation({
    mutationFn: async (entries: Partial<Entry>[]) => {
      if (!user) throw new Error('User not authenticated');

      const newEntries = entries.map(entry => ({
        ...entry,
        id: `entry-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`,
        userId: user.id,
        deviceId: entry.deviceId || getDeviceId(),
        createdAt: new Date(),
        updatedAt: new Date(),
        loggedAt: entry.loggedAt || new Date(),
      } as Entry));

      if (isOnline) {
        return entriesApi.createBatchEntries(newEntries);
      } else {
        await localStorageService.saveEntries(newEntries);
        
        // Add each entry to pending changes
        newEntries.forEach(entry => {
          addPendingChange({
            id: entry.id,
            type: 'entry',
            action: 'create',
            data: entry,
            timestamp: new Date(),
          });
        });
        
        return newEntries;
      }
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['entries'] });
    },
  });
}