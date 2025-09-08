const { default: DefaultSequencer } = require('@jest/test-sequencer');

/**
 * Custom test sequencer to optimize parallel execution
 * Groups tests by type and estimated execution time
 */
class TestSequencer extends DefaultSequencer {
  sort(tests) {
    console.log(`\n🔍 TestSequencer: Processing ${tests.length} tests`);
    
    // Categorize tests by type and estimated complexity
    const categorized = tests.map(test => {
      const testPath = test.path;
      
      // Determine test category and estimated duration
      let category = 'unit';
      let estimatedDuration = 1000; // Default 1 second
      
      if (testPath.includes('/integration/')) {
        category = 'integration';
        estimatedDuration = 5000; // 5 seconds for integration tests
        
        // Further categorize integration tests
        if (testPath.includes('/auth/')) {
          if (testPath.includes('complete-flows') || testPath.includes('session-management')) {
            estimatedDuration = 8000; // Complex auth flows
          } else if (testPath.includes('rate-limiting')) {
            estimatedDuration = 12000; // Rate limiting tests are slower
          }
        } else if (testPath.includes('/metrics/')) {
          if (testPath.includes('performance') || testPath.includes('sync')) {
            estimatedDuration = 10000; // Performance tests are slower
          }
        }
      }
      
      return {
        test,
        category,
        estimatedDuration,
      };
    });
    
    // Sort by category and estimated duration
    // Run longer tests first to maximize parallel efficiency
    categorized.sort((a, b) => {
      // First priority: category (integration tests first)
      if (a.category !== b.category) {
        const categoryOrder = { integration: 0, unit: 1 };
        return categoryOrder[a.category] - categoryOrder[b.category];
      }
      
      // Second priority: duration (longer tests first within category)
      return b.estimatedDuration - a.estimatedDuration;
    });
    
    const sortedTests = categorized.map(item => item.test);
    console.log(`🔄 TestSequencer: Sorted tests by category - ${categorized.filter(t => t.category === 'integration').length} integration, ${categorized.filter(t => t.category === 'unit').length} unit`);
    
    return sortedTests;
  }
}

module.exports = TestSequencer;