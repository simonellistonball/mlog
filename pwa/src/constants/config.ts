export const config = {
  API_BASE_URL: import.meta.env.VITE_API_BASE_URL || 'http://localhost:3000/api/v1',
  APP_NAME: 'mLog',
  APP_VERSION: '1.0.0',
  
  // Auth
  TOKEN_KEY: 'mlog-auth-token',
  REFRESH_TOKEN_KEY: 'mlog-refresh-token',
  
  // Storage
  DB_NAME: 'MLogDatabase',
  DB_VERSION: 1,
  
  // Sync
  SYNC_INTERVAL: 5 * 60 * 1000, // 5 minutes
  SYNC_BATCH_SIZE: 50,
  
  // Cache
  CACHE_TTL: 5 * 60 * 1000, // 5 minutes
  STALE_TIME: 5 * 60 * 1000, // 5 minutes
  
  // UI
  DEFAULT_PAGE_SIZE: 20,
  MAX_ATTACHMENT_SIZE: 10 * 1024 * 1024, // 10MB
  
  // PWA
  ENABLE_PWA: true,
  ENABLE_OFFLINE: true,
} as const;