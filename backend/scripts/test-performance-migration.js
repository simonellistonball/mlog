#!/usr/bin/env node

/**
 * Script to help migrate existing tests to use the new performance-optimized setup
 * and verify the improvements
 */

const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

class TestMigrationHelper {
  constructor() {
    this.testDir = path.join(__dirname, '../tests');
  }

  /**
   * Find all test files that need migration
   */
  findTestFiles() {
    const testFiles = [];
    
    const scanDirectory = (dir) => {
      const files = fs.readdirSync(dir);
      
      for (const file of files) {
        const filePath = path.join(dir, file);
        const stat = fs.statSync(filePath);
        
        if (stat.isDirectory()) {
          scanDirectory(filePath);
        } else if (file.endsWith('.test.ts') || file.endsWith('.spec.ts')) {
          testFiles.push(filePath);
        }
      }
    };
    
    scanDirectory(this.testDir);
    return testFiles;
  }

  /**
   * Check if a test file needs migration
   */
  needsMigration(filePath) {
    const content = fs.readFileSync(filePath, 'utf8');
    
    // Check for patterns that indicate old cleanup strategy
    const oldPatterns = [
      'DatabaseTestHelper.fullCleanup()',
      'DatabaseTestHelper.cleanup()',
      'await db.query(\'DELETE FROM',
      'beforeEach(async () => {\\s*await DatabaseTestHelper',
    ];
    
    return oldPatterns.some(pattern => {
      const regex = new RegExp(pattern);
      return regex.test(content);
    });
  }

  /**
   * Migrate a test file to use the new strategy
   */
  migrateTestFile(filePath) {
    let content = fs.readFileSync(filePath, 'utf8');
    let modified = false;

    // Remove explicit cleanup calls in beforeEach
    const beforeEachPattern = /beforeEach\(async \(\) => \{[\s\S]*?await DatabaseTestHelper\.(fullCleanup|cleanup)\(\);[\s\S]*?\}\);/g;
    if (beforeEachPattern.test(content)) {
      content = content.replace(beforeEachPattern, (match) => {
        // Keep other operations but remove cleanup
        const lines = match.split('\\n');
        const filteredLines = lines.filter(line => 
          !line.includes('DatabaseTestHelper.fullCleanup()') &&
          !line.includes('DatabaseTestHelper.cleanup()')
        );
        
        // If only cleanup was in beforeEach, simplify it
        if (filteredLines.length <= 3) { // just beforeEach wrapper
          return `beforeEach(async () => {
    // Database isolation is now handled globally in setup.ts
    // Add test-specific setup here if needed
  });`;
        }
        
        return filteredLines.join('\\n');
      });
      modified = true;
    }

    // Remove explicit cleanup calls in afterAll
    const afterAllPattern = /await DatabaseTestHelper\.(fullCleanup|cleanup)\(\);/g;
    if (afterAllPattern.test(content)) {
      content = content.replace(afterAllPattern, '// Database cleanup is handled globally in setup.ts');
      modified = true;
    }

    // Add performance monitoring import if not present
    if (!content.includes('test-performance') && content.includes('describe(')) {
      const importSection = content.match(/^(import[\s\S]*?;)\\n/m);
      if (importSection) {
        content = content.replace(importSection[0], 
          importSection[0] + "import { usePerformanceMonitoring } from '../../helpers/test-performance';\\n"
        );
        
        // Add performance monitoring hook
        const describePattern = /(describe\\([^{]+\\{)/;
        content = content.replace(describePattern, 
          '$1\\n  usePerformanceMonitoring();\\n'
        );
        modified = true;
      }
    }

    if (modified) {
      // Create backup
      fs.writeFileSync(filePath + '.backup', fs.readFileSync(filePath));
      
      // Write migrated content
      fs.writeFileSync(filePath, content);
      
      console.log(`✅ Migrated: ${path.relative(this.testDir, filePath)}`);
      return true;
    }

    return false;
  }

  /**
   * Run performance comparison
   */
  async runPerformanceComparison() {
    console.log('🔬 Running performance comparison...');
    
    try {
      // Run a subset of tests with timing
      const startTime = Date.now();
      
      execSync('npm test -- --testPathPattern="integration/auth" --maxWorkers=1 --verbose', {
        cwd: path.join(__dirname, '..'),
        stdio: 'inherit'
      });
      
      const singleWorkerTime = Date.now() - startTime;
      
      console.log(`\\n⏱️  Single worker time: ${singleWorkerTime}ms`);
      
      // Run with parallel workers
      const parallelStartTime = Date.now();
      
      execSync('npm test -- --testPathPattern="integration/auth" --verbose', {
        cwd: path.join(__dirname, '..'),
        stdio: 'inherit'
      });
      
      const parallelTime = Date.now() - parallelStartTime;
      
      console.log(`⏱️  Parallel execution time: ${parallelTime}ms`);
      
      const improvement = ((singleWorkerTime - parallelTime) / singleWorkerTime * 100).toFixed(1);
      console.log(`\\n🚀 Performance improvement: ${improvement}%`);
      
    } catch (error) {
      console.error('❌ Performance comparison failed:', error.message);
    }
  }

  /**
   * Verify database isolation
   */
  async verifyIsolation() {
    console.log('🔍 Verifying test isolation...');
    
    try {
      // Run a test that should leave no trace
      execSync('npm test -- tests/integration/auth/registration.test.ts --testNamePattern="should register a new user with valid data"', {
        cwd: path.join(__dirname, '..'),
        stdio: 'pipe'
      });
      
      // Import and use the verification utility
      const { TestPerformanceMonitor } = require('../tests/helpers/test-performance');
      const isolation = await TestPerformanceMonitor.verifyTestIsolation();
      
      if (isolation.isolated) {
        console.log('✅ Test isolation verified - no data leakage detected');
      } else {
        console.log('❌ Test isolation issues detected:');
        isolation.issues.forEach(issue => console.log(`  - ${issue}`));
      }
      
    } catch (error) {
      console.error('❌ Isolation verification failed:', error.message);
    }
  }

  /**
   * Main migration process
   */
  async migrate() {
    console.log('🚀 Starting test performance migration...');
    console.log('=' .repeat(50));
    
    const testFiles = this.findTestFiles();
    console.log(`Found ${testFiles.length} test files`);
    
    let migratedCount = 0;
    
    for (const filePath of testFiles) {
      if (this.needsMigration(filePath)) {
        if (this.migrateTestFile(filePath)) {
          migratedCount++;
        }
      }
    }
    
    console.log(`\\n📊 Migration Summary:`);
    console.log(`- Total files scanned: ${testFiles.length}`);
    console.log(`- Files migrated: ${migratedCount}`);
    console.log(`- Files already optimized: ${testFiles.length - migratedCount}`);
    
    if (migratedCount > 0) {
      console.log('\\n⚠️  Backup files created with .backup extension');
      console.log('Review changes and remove backups when satisfied');
    }
    
    console.log('\\n🔬 Running verification tests...');
    await this.verifyIsolation();
    
    console.log('\\n✅ Migration completed successfully!');
    console.log('\\nNext steps:');
    console.log('1. Review migrated test files');
    console.log('2. Run npm test to verify everything works');
    console.log('3. Remove .backup files when satisfied');
    console.log('4. Enjoy faster test execution! 🚀');
  }
}

// Run if called directly
if (require.main === module) {
  const migrator = new TestMigrationHelper();
  migrator.migrate().catch(console.error);
}

module.exports = TestMigrationHelper;