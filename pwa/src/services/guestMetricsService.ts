import type { Metric, Entry } from '@/types';

export interface GuestMetric extends Omit<Metric, 'userId'> {
  guestId: string;
}

export interface GuestEntry extends Omit<Entry, 'userId'> {
  guestId: string;
}

export interface QueuedMetricsData {
  guestId: string;
  metrics: GuestMetric[];
  entries: GuestEntry[];
  createdAt: Date;
}

export class GuestMetricsService {
  private readonly GUEST_METRICS_KEY = 'guest_metrics_queue';
  private readonly GUEST_ID_KEY = 'guest_id';

  getGuestId(): string {
    let guestId = localStorage.getItem(this.GUEST_ID_KEY);
    if (!guestId) {
      guestId = `guest_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
      localStorage.setItem(this.GUEST_ID_KEY, guestId);
    }
    return guestId;
  }

  async saveGuestMetric(metric: Omit<GuestMetric, 'guestId'>): Promise<GuestMetric> {
    const guestId = this.getGuestId();
    const guestMetric: GuestMetric = {
      ...metric,
      guestId,
    };

    const queuedData = this.getQueuedData();
    queuedData.metrics.push(guestMetric);
    this.saveQueuedData(queuedData);

    return guestMetric;
  }

  async saveGuestEntry(entry: Omit<GuestEntry, 'guestId'>): Promise<GuestEntry> {
    const guestId = this.getGuestId();
    const guestEntry: GuestEntry = {
      ...entry,
      guestId,
    };

    const queuedData = this.getQueuedData();
    queuedData.entries.push(guestEntry);
    this.saveQueuedData(queuedData);

    return guestEntry;
  }

  getQueuedMetrics(): GuestMetric[] {
    return this.getQueuedData().metrics;
  }

  getQueuedEntries(): GuestEntry[] {
    return this.getQueuedData().entries;
  }

  getQueuedData(): QueuedMetricsData {
    const stored = localStorage.getItem(this.GUEST_METRICS_KEY);
    if (stored) {
      const parsed = JSON.parse(stored);
      // Convert date strings back to Date objects
      return {
        ...parsed,
        createdAt: new Date(parsed.createdAt),
        metrics: parsed.metrics.map((m: any) => ({
          ...m,
          createdAt: new Date(m.createdAt),
          updatedAt: new Date(m.updatedAt),
        })),
        entries: parsed.entries.map((e: any) => ({
          ...e,
          loggedAt: new Date(e.loggedAt),
          createdAt: new Date(e.createdAt),
          updatedAt: new Date(e.updatedAt),
        })),
      };
    }

    return {
      guestId: this.getGuestId(),
      metrics: [],
      entries: [],
      createdAt: new Date(),
    };
  }

  private saveQueuedData(data: QueuedMetricsData): void {
    localStorage.setItem(this.GUEST_METRICS_KEY, JSON.stringify(data));
  }

  async convertGuestDataToUserData(userId: string): Promise<{ metrics: Metric[]; entries: Entry[] }> {
    const queuedData = this.getQueuedData();
    
    const metrics: Metric[] = queuedData.metrics.map(guestMetric => {
      const { guestId, ...metricData } = guestMetric;
      return {
        ...metricData,
        userId,
      };
    });

    const entries: Entry[] = queuedData.entries.map(guestEntry => {
      const { guestId, ...entryData } = guestEntry;
      return {
        ...entryData,
        userId,
      };
    });

    return { metrics, entries };
  }

  clearGuestData(): void {
    localStorage.removeItem(this.GUEST_METRICS_KEY);
    localStorage.removeItem(this.GUEST_ID_KEY);
  }

  hasQueuedData(): boolean {
    const queuedData = this.getQueuedData();
    return queuedData.metrics.length > 0 || queuedData.entries.length > 0;
  }

  getQueuedDataSummary(): { metricsCount: number; entriesCount: number; createdAt: Date } {
    const queuedData = this.getQueuedData();
    return {
      metricsCount: queuedData.metrics.length,
      entriesCount: queuedData.entries.length,
      createdAt: queuedData.createdAt,
    };
  }
}

export const guestMetricsService = new GuestMetricsService();