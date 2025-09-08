import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { metricsApi } from '@/services/apiService';
import { localStorageService } from '@/services/localStorageService';
import { guestMetricsService } from '@/services/guestMetricsService';
import { useAuth } from '@/providers/AuthProvider';
import { useOffline } from '@/providers/OfflineProvider';
import type { Metric } from '@/types';

export function useMetrics() {
  const { user } = useAuth();
  const { isOnline } = useOffline();

  return useQuery({
    queryKey: ['metrics', user?.id || 'guest'],
    queryFn: async () => {
      if (!user) {
        // Return guest metrics when not authenticated
        return guestMetricsService.getQueuedMetrics();
      }
      
      if (isOnline) {
        const metrics = await metricsApi.getMetrics();
        // Save to local storage for offline access
        await localStorageService.saveMetrics(metrics);
        return metrics;
      } else {
        // Return from local storage when offline
        return localStorageService.getMetrics(user.id);
      }
    },
    staleTime: 5 * 60 * 1000, // 5 minutes
  });
}

export function useMetric(metricId: string) {
  const { user } = useAuth();

  return useQuery({
    queryKey: ['metric', metricId],
    queryFn: () => metricsApi.getMetric(metricId),
    enabled: !!user && !!metricId,
  });
}

export function useCreateMetric() {
  const queryClient = useQueryClient();
  const { user } = useAuth();
  const { isOnline } = useOffline();

  return useMutation({
    mutationFn: async (metric: Partial<Metric>) => {
      const baseMetric = {
        ...metric,
        id: `metric-${Date.now()}`,
        isArchived: false,
        isFavorite: false,
        createdAt: new Date(),
        updatedAt: new Date(),
      };

      if (!user) {
        // Save as guest metric when not authenticated
        return guestMetricsService.saveGuestMetric(baseMetric as Omit<Metric, 'userId'>);
      }

      const newMetric: Metric = {
        ...baseMetric,
        userId: user.id,
      } as Metric;

      if (isOnline) {
        return metricsApi.createMetric(newMetric);
      } else {
        await localStorageService.saveMetric(newMetric);
        return newMetric;
      }
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['metrics'] });
    },
  });
}

export function useUpdateMetric() {
  const queryClient = useQueryClient();
  const { user } = useAuth();
  const { isOnline } = useOffline();

  return useMutation({
    mutationFn: async ({ id, updates }: { id: string; updates: Partial<Metric> }) => {
      if (isOnline) {
        return metricsApi.updateMetric(id, updates);
      } else {
        // For offline mode, we need to get the metric from local storage first
        const userId = user?.id;
        if (!userId) throw new Error('User not found');
        
        const metrics = await localStorageService.getMetrics(userId);
        const metric = metrics.find(m => m.id === id);
        if (!metric) throw new Error('Metric not found');
        
        const updatedMetric = { ...metric, ...updates, updatedAt: new Date() };
        await localStorageService.saveMetric(updatedMetric);
        return updatedMetric;
      }
    },
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: ['metrics'] });
      queryClient.invalidateQueries({ queryKey: ['metric', id] });
    },
  });
}

export function useDeleteMetric() {
  const queryClient = useQueryClient();
  const { isOnline } = useOffline();

  return useMutation({
    mutationFn: async (metricId: string) => {
      if (isOnline) {
        return metricsApi.deleteMetric(metricId);
      } else {
        await localStorageService.deleteMetric(metricId);
      }
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['metrics'] });
    },
  });
}

export function useMetricTemplates() {
  return useQuery({
    queryKey: ['metricTemplates'],
    queryFn: () => metricsApi.getTemplates(),
    staleTime: 24 * 60 * 60 * 1000, // 24 hours
  });
}