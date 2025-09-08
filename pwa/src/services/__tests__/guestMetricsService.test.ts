import { describe, it, expect, vi, beforeEach } from 'vitest';
import { GuestMetricsService, guestMetricsService } from '../guestMetricsService';
import type { GuestMetric, GuestEntry } from '../guestMetricsService';

describe('GuestMetricsService', () => {
  let service: GuestMetricsService;
  const mockLocalStorage = {
    getItem: vi.fn(),
    setItem: vi.fn(),
    removeItem: vi.fn(),
    clear: vi.fn(),
  };

  beforeEach(() => {
    vi.clearAllMocks();
    service = new GuestMetricsService();
    Object.defineProperty(window, 'localStorage', {
      value: mockLocalStorage,
    });
  });

  describe('Guest ID Management', () => {
    it('should generate new guest ID if none exists', () => {
      mockLocalStorage.getItem.mockReturnValue(null);

      const guestId = service.getGuestId();

      expect(guestId).toMatch(/^guest_\d+_[a-z0-9]{9}$/);
      expect(mockLocalStorage.setItem).toHaveBeenCalledWith('guest_id', guestId);
    });

    it('should return existing guest ID', () => {
      const existingId = 'guest_123456789_abcdefghi';
      mockLocalStorage.getItem.mockReturnValue(existingId);

      const guestId = service.getGuestId();

      expect(guestId).toBe(existingId);
      expect(mockLocalStorage.setItem).not.toHaveBeenCalled();
    });
  });

  describe('Guest Metrics Management', () => {
    const mockGuestMetric: Omit<GuestMetric, 'guestId'> = {
      id: 'metric-1',
      name: 'Test Metric',
      type: 'number',
      category: 'health',
      createdAt: new Date('2023-01-01'),
      updatedAt: new Date('2023-01-01'),
    };

    beforeEach(() => {
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_id') return 'guest_123_abc';
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [],
          entries: [],
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });
    });

    it('should save guest metric', async () => {
      const result = await service.saveGuestMetric(mockGuestMetric);

      expect(result).toEqual({
        ...mockGuestMetric,
        guestId: 'guest_123_abc',
      });
      expect(mockLocalStorage.setItem).toHaveBeenCalledWith(
        'guest_metrics_queue',
        expect.stringContaining('"metrics":[{')
      );
    });

    it('should get queued metrics', () => {
      const metrics = [{ ...mockGuestMetric, guestId: 'guest_123_abc' }];
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics,
          entries: [],
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });

      const result = service.getQueuedMetrics();

      expect(result).toHaveLength(1);
      expect(result[0].guestId).toBe('guest_123_abc');
    });
  });

  describe('Guest Entries Management', () => {
    const mockGuestEntry: Omit<GuestEntry, 'guestId'> = {
      id: 'entry-1',
      metricId: 'metric-1',
      value: 100,
      loggedAt: new Date('2023-01-01'),
      createdAt: new Date('2023-01-01'),
      updatedAt: new Date('2023-01-01'),
    };

    beforeEach(() => {
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_id') return 'guest_123_abc';
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [],
          entries: [],
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });
    });

    it('should save guest entry', async () => {
      const result = await service.saveGuestEntry(mockGuestEntry);

      expect(result).toEqual({
        ...mockGuestEntry,
        guestId: 'guest_123_abc',
      });
      expect(mockLocalStorage.setItem).toHaveBeenCalledWith(
        'guest_metrics_queue',
        expect.stringContaining('"entries":[{')
      );
    });

    it('should get queued entries', () => {
      const entries = [{ ...mockGuestEntry, guestId: 'guest_123_abc' }];
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [],
          entries,
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });

      const result = service.getQueuedEntries();

      expect(result).toHaveLength(1);
      expect(result[0].guestId).toBe('guest_123_abc');
    });
  });

  describe('Data Conversion', () => {
    const mockGuestData = {
      guestId: 'guest_123_abc',
      metrics: [{
        id: 'metric-1',
        guestId: 'guest_123_abc',
        name: 'Test Metric',
        type: 'number' as const,
        category: 'health',
        createdAt: new Date('2023-01-01'),
        updatedAt: new Date('2023-01-01'),
      }],
      entries: [{
        id: 'entry-1',
        guestId: 'guest_123_abc',
        metricId: 'metric-1',
        value: 100,
        loggedAt: new Date('2023-01-01'),
        createdAt: new Date('2023-01-01'),
        updatedAt: new Date('2023-01-01'),
      }],
      createdAt: new Date('2023-01-01'),
    };

    beforeEach(() => {
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          ...mockGuestData,
          createdAt: mockGuestData.createdAt.toISOString(),
          metrics: mockGuestData.metrics.map(m => ({
            ...m,
            createdAt: m.createdAt.toISOString(),
            updatedAt: m.updatedAt.toISOString(),
          })),
          entries: mockGuestData.entries.map(e => ({
            ...e,
            loggedAt: e.loggedAt.toISOString(),
            createdAt: e.createdAt.toISOString(),
            updatedAt: e.updatedAt.toISOString(),
          })),
        });
        return null;
      });
    });

    it('should convert guest data to user data', async () => {
      const userId = 'user-123';

      const result = await service.convertGuestDataToUserData(userId);

      expect(result.metrics).toHaveLength(1);
      expect(result.entries).toHaveLength(1);
      expect(result.metrics[0]).not.toHaveProperty('guestId');
      expect(result.metrics[0]).toHaveProperty('userId', userId);
      expect(result.entries[0]).not.toHaveProperty('guestId');
      expect(result.entries[0]).toHaveProperty('userId', userId);
    });
  });

  describe('Data Management', () => {
    it('should clear guest data', () => {
      service.clearGuestData();

      expect(mockLocalStorage.removeItem).toHaveBeenCalledWith('guest_metrics_queue');
      expect(mockLocalStorage.removeItem).toHaveBeenCalledWith('guest_id');
    });

    it('should check if has queued data - with data', () => {
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [{ id: 'metric-1' }],
          entries: [],
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });

      const result = service.hasQueuedData();

      expect(result).toBe(true);
    });

    it('should check if has queued data - without data', () => {
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [],
          entries: [],
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });

      const result = service.hasQueuedData();

      expect(result).toBe(false);
    });

    it('should get queued data summary', () => {
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [{ id: 'metric-1' }, { id: 'metric-2' }],
          entries: [{ id: 'entry-1' }],
          createdAt: '2023-01-01T00:00:00.000Z',
        });
        return null;
      });

      const result = service.getQueuedDataSummary();

      expect(result.metricsCount).toBe(2);
      expect(result.entriesCount).toBe(1);
      expect(result.createdAt).toEqual(new Date('2023-01-01T00:00:00.000Z'));
    });
  });

  describe('Data Parsing', () => {
    it('should handle empty storage gracefully', () => {
      mockLocalStorage.getItem.mockReturnValue(null);

      const result = service.getQueuedData();

      expect(result.metrics).toEqual([]);
      expect(result.entries).toEqual([]);
      expect(result.guestId).toMatch(/^guest_\d+_[a-z0-9]{9}$/);
    });

    it('should parse dates correctly', () => {
      const dateString = '2023-01-01T00:00:00.000Z';
      mockLocalStorage.getItem.mockImplementation((key) => {
        if (key === 'guest_metrics_queue') return JSON.stringify({
          guestId: 'guest_123_abc',
          metrics: [{
            id: 'metric-1',
            name: 'Test',
            createdAt: dateString,
            updatedAt: dateString,
          }],
          entries: [{
            id: 'entry-1',
            metricId: 'metric-1',
            loggedAt: dateString,
            createdAt: dateString,
            updatedAt: dateString,
          }],
          createdAt: dateString,
        });
        return null;
      });

      const result = service.getQueuedData();

      expect(result.createdAt).toBeInstanceOf(Date);
      expect(result.metrics[0].createdAt).toBeInstanceOf(Date);
      expect(result.metrics[0].updatedAt).toBeInstanceOf(Date);
      expect(result.entries[0].loggedAt).toBeInstanceOf(Date);
      expect(result.entries[0].createdAt).toBeInstanceOf(Date);
      expect(result.entries[0].updatedAt).toBeInstanceOf(Date);
    });
  });

  describe('Service Instance', () => {
    it('should export a singleton instance', () => {
      expect(guestMetricsService).toBeInstanceOf(GuestMetricsService);
    });
  });
});