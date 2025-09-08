import { useQuery } from '@tanstack/react-query';
import { guestMetricsService } from '@/services/guestMetricsService';
import { useAuth } from '@/providers/AuthProvider';

export function useGuestMetrics() {
  const { user } = useAuth();

  return useQuery({
    queryKey: ['guest-metrics-summary'],
    queryFn: () => {
      if (user) return null; // Only show for non-authenticated users
      
      const hasData = guestMetricsService.hasQueuedData();
      if (!hasData) return null;
      
      return guestMetricsService.getQueuedDataSummary();
    },
    enabled: !user,
    staleTime: 30 * 1000, // 30 seconds
  });
}

export function useGuestMetricsActions() {
  return {
    clearGuestData: () => guestMetricsService.clearGuestData(),
    hasQueuedData: () => guestMetricsService.hasQueuedData(),
    getQueuedSummary: () => guestMetricsService.getQueuedDataSummary(),
  };
}