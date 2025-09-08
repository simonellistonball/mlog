import { vi } from 'vitest';

export const mockTable = {
  put: vi.fn(),
  get: vi.fn(),
  add: vi.fn(),
  update: vi.fn(),
  delete: vi.fn(),
  where: vi.fn().mockReturnThis(),
  equals: vi.fn().mockReturnThis(),
  and: vi.fn().mockReturnThis(),
  toArray: vi.fn(),
  bulkPut: vi.fn(),
  clear: vi.fn(),
};

export const mockDb = {
  users: mockTable,
  metrics: mockTable,
  entries: mockTable,
  syncQueue: mockTable,
  version: vi.fn().mockReturnThis(),
  stores: vi.fn().mockReturnThis(),
  transaction: vi.fn(),
};

vi.mock('dexie', () => ({
  default: class MockDexie {
    users = mockTable;
    metrics = mockTable;
    entries = mockTable;
    syncQueue = mockTable;
    
    constructor(name: string) {
      this.name = name;
    }
    
    version() {
      return {
        stores: vi.fn().mockReturnThis(),
      };
    }
  },
}));