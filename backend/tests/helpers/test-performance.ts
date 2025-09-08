/**
 * Test performance monitoring and verification utilities
 */

interface TestMetrics {
  testName: string;
  duration: number;
  workerId: string;
  isolationStrategy: 'transaction' | 'cleanup';
  dbOperations: number;
  redisOperations: number;
  timestamp: number;
}

export class TestPerformanceMonitor {
  private static metrics: TestMetrics[] = [];
  private static testStartTime: number = 0;
  private static dbOpCount: number = 0;
  private static redisOpCount: number = 0;

  /**
   * Start monitoring a test
   */
  static startTest(testName: string): void {
    TestPerformanceMonitor.testStartTime = Date.now();
    TestPerformanceMonitor.dbOpCount = 0;
    TestPerformanceMonitor.redisOpCount = 0;
  }

  /**
   * End monitoring a test and record metrics
   */
  static endTest(testName: string, isolationStrategy: 'transaction' | 'cleanup' = 'transaction'): void {
    const duration = Date.now() - TestPerformanceMonitor.testStartTime;
    const workerId = process.env.JEST_WORKER_ID || '1';

    const metric: TestMetrics = {
      testName,
      duration,
      workerId,
      isolationStrategy,
      dbOperations: TestPerformanceMonitor.dbOpCount,
      redisOperations: TestPerformanceMonitor.redisOpCount,
      timestamp: Date.now(),
    };

    TestPerformanceMonitor.metrics.push(metric);

    // Log slow tests (over 5 seconds)
    if (duration > 5000) {
      console.warn(`⚠️  Slow test detected: ${testName} took ${duration}ms (worker ${workerId})`);
    }
  }

  /**
   * Increment database operation counter
   */
  static recordDbOperation(): void {
    TestPerformanceMonitor.dbOpCount++;
  }

  /**
   * Increment Redis operation counter
   */
  static recordRedisOperation(): void {
    TestPerformanceMonitor.redisOpCount++;
  }

  /**
   * Get performance summary
   */
  static getSummary(): {
    totalTests: number;
    averageDuration: number;
    transactionTests: number;
    cleanupTests: number;
    workerDistribution: Record<string, number>;
    slowTests: TestMetrics[];
  } {
    const totalTests = TestPerformanceMonitor.metrics.length;
    const averageDuration = totalTests > 0 
      ? TestPerformanceMonitor.metrics.reduce((sum, m) => sum + m.duration, 0) / totalTests 
      : 0;

    const transactionTests = TestPerformanceMonitor.metrics.filter(m => m.isolationStrategy === 'transaction').length;
    const cleanupTests = TestPerformanceMonitor.metrics.filter(m => m.isolationStrategy === 'cleanup').length;

    const workerDistribution = TestPerformanceMonitor.metrics.reduce((acc, m) => {
      acc[m.workerId] = (acc[m.workerId] || 0) + 1;
      return acc;
    }, {} as Record<string, number>);

    const slowTests = TestPerformanceMonitor.metrics
      .filter(m => m.duration > 3000)
      .sort((a, b) => b.duration - a.duration);

    return {
      totalTests,
      averageDuration,
      transactionTests,
      cleanupTests,
      workerDistribution,
      slowTests,
    };
  }

  /**
   * Print performance report
   */
  static printReport(): void {
    const summary = TestPerformanceMonitor.getSummary();
    
    console.log('\n📊 Test Performance Report');
    console.log('=' .repeat(50));
    console.log(`Total Tests: ${summary.totalTests}`);
    console.log(`Average Duration: ${summary.averageDuration.toFixed(2)}ms`);
    console.log(`Transaction Strategy: ${summary.transactionTests} tests`);
    console.log(`Cleanup Strategy: ${summary.cleanupTests} tests`);
    
    console.log('\nWorker Distribution:');
    Object.entries(summary.workerDistribution).forEach(([workerId, count]) => {
      console.log(`  Worker ${workerId}: ${count} tests`);
    });

    if (summary.slowTests.length > 0) {
      console.log('\n🐌 Slow Tests (>3s):');
      summary.slowTests.slice(0, 5).forEach(test => {
        console.log(`  ${test.testName}: ${test.duration}ms (worker ${test.workerId})`);
      });
    }

    // Performance insights
    const transactionAvg = TestPerformanceMonitor.metrics
      .filter(m => m.isolationStrategy === 'transaction')
      .reduce((sum, m, _, arr) => sum + m.duration / arr.length, 0);
    
    const cleanupAvg = TestPerformanceMonitor.metrics
      .filter(m => m.isolationStrategy === 'cleanup')
      .reduce((sum, m, _, arr) => sum + m.duration / arr.length, 0);

    if (transactionAvg > 0 && cleanupAvg > 0) {
      const improvement = ((cleanupAvg - transactionAvg) / cleanupAvg * 100).toFixed(1);
      console.log(`\n⚡ Transaction strategy is ${improvement}% faster than cleanup strategy`);
    }

    console.log('=' .repeat(50));
  }

  /**
   * Clear all metrics
   */
  static clear(): void {
    TestPerformanceMonitor.metrics = [];
  }

  /**
   * Get all metrics (for analysis)
   */
  static getMetrics(): TestMetrics[] {
    return [...TestPerformanceMonitor.metrics];
  }

  /**
   * Verify test isolation (check for data leakage between tests)
   */
  static async verifyTestIsolation(): Promise<{
    isolated: boolean;
    issues: string[];
  }> {
    const { DatabaseTestHelper } = await import('./database-helpers');
    const issues: string[] = [];

    try {
      // Check if database is clean
      const isClean = await DatabaseTestHelper.isDatabaseClean();
      if (!isClean) {
        issues.push('Database contains residual data between tests');
      }

      // Check table counts
      const counts = await DatabaseTestHelper.getTableCounts();
      const nonEmptyTables = Object.entries(counts).filter(([_, count]) => count > 0);
      
      if (nonEmptyTables.length > 0) {
        issues.push(`Non-empty tables: ${nonEmptyTables.map(([table, count]) => `${table}(${count})`).join(', ')}`);
      }

      return {
        isolated: issues.length === 0,
        issues,
      };
    } catch (error) {
      issues.push(`Isolation verification failed: ${error}`);
      return {
        isolated: false,
        issues,
      };
    }
  }
}

/**
 * Jest test hook for automatic performance monitoring
 */
export function usePerformanceMonitoring() {
  beforeEach(() => {
    const testName = expect.getState().currentTestName || 'unknown';
    TestPerformanceMonitor.startTest(testName);
  });

  afterEach(() => {
    const testName = expect.getState().currentTestName || 'unknown';
    TestPerformanceMonitor.endTest(testName);
  });

  afterAll(() => {
    TestPerformanceMonitor.printReport();
  });
}

/**
 * Decorator for monitoring individual test functions
 */
export function monitorPerformance(target: any, propertyName: string, descriptor: PropertyDescriptor) {
  const method = descriptor.value;

  descriptor.value = async function (...args: any[]) {
    TestPerformanceMonitor.startTest(propertyName);
    try {
      const result = await method.apply(this, args);
      TestPerformanceMonitor.endTest(propertyName);
      return result;
    } catch (error) {
      TestPerformanceMonitor.endTest(propertyName);
      throw error;
    }
  };

  return descriptor;
}