import axios, { type AxiosInstance, type InternalAxiosRequestConfig } from 'axios';
import { useAuthStore } from '@/stores/authStore';
import { config } from '@/constants/config';
import type { 
  LoginRequest, 
  LoginResponse, 
  RegisterRequest,
  Metric,
  Entry,
  MetricTemplate,
  PaginatedResponse
} from '@/types';

class ApiService {
  private client: AxiosInstance;

  constructor() {
    this.client = axios.create({
      baseURL: config.API_BASE_URL,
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
      (requestConfig: InternalAxiosRequestConfig) => {
        const { accessToken } = useAuthStore.getState();
        if (accessToken && requestConfig.headers) {
          requestConfig.headers.Authorization = `Bearer ${accessToken}`;
        }
        return requestConfig;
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
            await useAuthStore.getState().refreshAuthToken();
            const { accessToken } = useAuthStore.getState();
            if (originalRequest.headers) {
              originalRequest.headers.Authorization = `Bearer ${accessToken}`;
            }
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
  async postBatch<T>(url: string, items: any[]): Promise<T[]> {
    // Split large batches into smaller chunks
    const chunkSize = config.SYNC_BATCH_SIZE;
    const chunks = [];
    
    for (let i = 0; i < items.length; i += chunkSize) {
      chunks.push(items.slice(i, i + chunkSize));
    }

    const results = await Promise.all(
      chunks.map(chunk => this.post<T>(url, chunk))
    );

    return results.flat() as T[];
  }
}

export const apiService = new ApiService();

// Auth API service
export class AuthApiService {
  async login(request: LoginRequest): Promise<LoginResponse> {
    return apiService.post<LoginResponse>('/auth/login', request);
  }

  async register(request: RegisterRequest): Promise<LoginResponse> {
    return apiService.post<LoginResponse>('/auth/register', request);
  }

  async refreshToken(refreshToken: string): Promise<LoginResponse> {
    return apiService.post<LoginResponse>('/auth/refresh', { refreshToken });
  }

  async logout(): Promise<void> {
    return apiService.post<void>('/auth/logout');
  }

  async verifyEmail(token: string): Promise<void> {
    return apiService.post<void>('/auth/verify-email', { token });
  }

  async resendVerification(email: string): Promise<void> {
    return apiService.post<void>('/auth/resend-verification', { email });
  }

  async requestPasswordReset(email: string): Promise<void> {
    return apiService.post<void>('/auth/request-password-reset', { email });
  }

  async resetPassword(token: string, newPassword: string): Promise<void> {
    return apiService.post<void>('/auth/reset-password', { token, newPassword });
  }

  async checkEmailAvailability(email: string): Promise<{ available: boolean }> {
    return apiService.get<{ available: boolean }>(`/auth/check-email?email=${encodeURIComponent(email)}`);
  }
}

// Metrics API service
export class MetricsApiService {
  async getMetrics(): Promise<Metric[]> {
    return apiService.get<Metric[]>('/metrics');
  }

  async getMetric(id: string): Promise<Metric> {
    return apiService.get<Metric>(`/metrics/${id}`);
  }

  async createMetric(metric: Partial<Metric>): Promise<Metric> {
    return apiService.post<Metric>('/metrics', metric);
  }

  async updateMetric(id: string, updates: Partial<Metric>): Promise<Metric> {
    return apiService.put<Metric>(`/metrics/${id}`, updates);
  }

  async deleteMetric(id: string): Promise<void> {
    return apiService.delete<void>(`/metrics/${id}`);
  }

  async getTemplates(): Promise<MetricTemplate[]> {
    return apiService.get<MetricTemplate[]>('/metrics/templates');
  }

  async createFromTemplate(templateId: string, customizations?: Partial<Metric>): Promise<Metric> {
    return apiService.post<Metric>(`/metrics/templates/${templateId}/create`, customizations);
  }
}

// Entries API service
export class EntriesApiService {
  async getEntries(params?: {
    metricId?: string;
    startDate?: string;
    endDate?: string;
    page?: number;
    limit?: number;
  }): Promise<PaginatedResponse<Entry>> {
    return apiService.get<PaginatedResponse<Entry>>('/entries', params);
  }

  async getEntry(id: string): Promise<Entry> {
    return apiService.get<Entry>(`/entries/${id}`);
  }

  async createEntry(entry: Partial<Entry>): Promise<Entry> {
    return apiService.post<Entry>('/entries', entry);
  }

  async createBatchEntries(entries: Partial<Entry>[]): Promise<Entry[]> {
    return apiService.postBatch<Entry>('/entries/batch', entries);
  }

  async updateEntry(id: string, updates: Partial<Entry>): Promise<Entry> {
    return apiService.put<Entry>(`/entries/${id}`, updates);
  }

  async deleteEntry(id: string): Promise<void> {
    return apiService.delete<void>(`/entries/${id}`);
  }

  async getEntriesByDateRange(
    startDate: string,
    endDate: string,
    metricId?: string
  ): Promise<Entry[]> {
    return apiService.get<Entry[]>('/entries/date-range', {
      startDate,
      endDate,
      metricId,
    });
  }
}

// Sync API service
export class SyncApiService {
  async getDelta(since: number): Promise<{
    changes: any[];
    syncVersion: number;
    timestamp: Date;
  }> {
    return apiService.get('/sync/delta', { since });
  }

  async uploadChanges(changes: any[]): Promise<void> {
    return apiService.post('/sync/upload', { changes });
  }

  async getLastSyncVersion(): Promise<{ version: number }> {
    return apiService.get('/sync/version');
  }
}

// Export service instances
export const authApi = new AuthApiService();
export const metricsApi = new MetricsApiService();
export const entriesApi = new EntriesApiService();
export const syncApi = new SyncApiService();