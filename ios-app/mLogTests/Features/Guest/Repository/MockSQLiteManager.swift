//
//  MockSQLiteManager.swift
//  mLogTests
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
@testable import mLog

/// Mock implementation of SQLiteManager for testing
class MockSQLiteManager: SQLiteManager {
    
    // MARK: - Mock State
    
    var executeInTransactionCalled = false
    var shouldThrowError = false
    var errorToThrow: Error = NSError(domain: "MockError", code: 1, userInfo: nil)
    
    // Mock data
    var mockSessionData: [[String: Any]] = []
    var mockMetricData: [[String: Any]] = []
    var mockEntryData: [[String: Any]] = []
    
    // Mock return values
    var mockUpdateChanges = 1
    var mockScalarResult: Any = 0
    var mockDatabaseFileSize: Int64 = 0
    
    // MARK: - Initialization
    
    override init() {
        // Don't call super.init() to avoid actual database operations
    }
    
    // MARK: - Overridden Methods
    
    override func executeInTransaction<T>(_ block: @escaping (Connection) throws -> T) async throws -> T {
        executeInTransactionCalled = true
        
        if shouldThrowError {
            throw errorToThrow
        }
        
        // Create a mock connection and execute the block
        let mockConnection = MockConnection(
            sessionData: mockSessionData,
            metricData: mockMetricData,
            entryData: mockEntryData,
            updateChanges: mockUpdateChanges,
            scalarResult: mockScalarResult
        )
        
        return try block(mockConnection as! Connection) // Force cast for testing
    }
    
    override func getDatabaseURL() throws -> URL {
        return URL(fileURLWithPath: "/tmp/test.db")
    }
}

// MARK: - Mock Connection

class MockConnection {
    let sessionData: [[String: Any]]
    let metricData: [[String: Any]]
    let entryData: [[String: Any]]
    let updateChanges: Int
    let scalarResult: Any
    
    init(
        sessionData: [[String: Any]] = [],
        metricData: [[String: Any]] = [],
        entryData: [[String: Any]] = [],
        updateChanges: Int = 1,
        scalarResult: Any = 0
    ) {
        self.sessionData = sessionData
        self.metricData = metricData
        self.entryData = entryData
        self.updateChanges = updateChanges
        self.scalarResult = scalarResult
    }
}

// MARK: - Mock Logger

class MockLogger: Logger {
    var loggedMessages: [String] = []
    
    override func debug(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        loggedMessages.append("[DEBUG] \(message)")
    }
    
    override func info(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        loggedMessages.append("[INFO] \(message)")
    }
    
    override func warning(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        loggedMessages.append("[WARNING] \(message)")
    }
    
    override func error(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        loggedMessages.append("[ERROR] \(message)")
    }
}

// MARK: - SQLite Mock Extensions

extension MockConnection {
    
    func run(_ statement: Any) throws -> Int {
        return updateChanges
    }
    
    func prepare(_ statement: Any) throws -> MockRowSequence {
        // Determine which data to return based on the statement
        // This is a simplified mock - in a real implementation you'd parse the SQL
        if sessionData.isEmpty && metricData.isEmpty && entryData.isEmpty {
            return MockRowSequence(data: [])
        } else if !sessionData.isEmpty {
            return MockRowSequence(data: sessionData)
        } else if !metricData.isEmpty {
            return MockRowSequence(data: metricData)
        } else {
            return MockRowSequence(data: entryData)
        }
    }
    
    func scalar(_ statement: Any) throws -> Any {
        return scalarResult
    }
}

class MockRowSequence: Sequence {
    let data: [[String: Any]]
    
    init(data: [[String: Any]]) {
        self.data = data
    }
    
    func makeIterator() -> MockRowIterator {
        return MockRowIterator(data: data)
    }
}

class MockRowIterator: IteratorProtocol {
    private let data: [[String: Any]]
    private var currentIndex = 0
    
    init(data: [[String: Any]]) {
        self.data = data
    }
    
    func next() -> MockRow? {
        guard currentIndex < data.count else { return nil }
        let row = MockRow(values: data[currentIndex])
        currentIndex += 1
        return row
    }
}

class MockRow {
    let values: [String: Any]
    
    init(values: [String: Any]) {
        self.values = values
    }
    
    subscript(_ key: String) -> Any? {
        return values[key]
    }
    
    subscript<T>(_ expression: Expression<T>) -> T? {
        // This is simplified - in reality we'd need to handle Expression properly
        return values[expression.template] as? T
    }
    
    var columnNames: [String] {
        return Array(values.keys)
    }
}

// Mock Expression for testing
struct Expression<T> {
    let template: String
    
    init(_ template: String) {
        self.template = template
    }
    
    var desc: Expression<T> {
        return self
    }
    
    var asc: Expression<T> {
        return self
    }
}

// Mock Table for testing
struct Table {
    let name: String
    
    init(_ name: String) {
        self.name = name
    }
    
    func insert(or: ConflictResolution = .abort, _ values: [String: Any]) -> Insert {
        return Insert(table: self, values: values)
    }
    
    func filter(_ expression: Any) -> Table {
        return self
    }
    
    func order(_ expression: Any) -> Table {
        return self
    }
    
    func limit(_ limit: Int, offset: Int = 0) -> Table {
        return self
    }
    
    func update(_ values: [String: Any]) -> Update {
        return Update(table: self, values: values)
    }
    
    func delete() -> Delete {
        return Delete(table: self)
    }
    
    var count: Expression<Int> {
        return Expression<Int>("count(*)")
    }
}

enum ConflictResolution {
    case abort
    case replace
}

struct Insert {
    let table: Table
    let values: [String: Any]
}

struct Update {
    let table: Table
    let values: [String: Any]
}

struct Delete {
    let table: Table
}