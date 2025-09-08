//
//  WidgetDataManager.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import WidgetKit

/// Manager class for sharing data between the main app and widgets using App Groups
public final class WidgetDataManager {
    
    // MARK: - Constants
    
    /// App Group identifier for sharing data between app and widget
    private static let appGroupIdentifier = "group.com.mlog.app.shared"
    
    /// File names for shared data
    private enum SharedDataFile: String {
        case widgetData = "widget_data.json"
        case lastRefresh = "last_refresh.json"
        case userDefaults = "widget_preferences"
        
        var fileName: String { rawValue }
    }
    
    // MARK: - Properties
    
    /// Shared instance
    public static let shared = WidgetDataManager()
    
    /// App Group container URL
    private let containerURL: URL?
    
    /// User defaults for the app group
    private let sharedUserDefaults: UserDefaults?
    
    /// Queue for file operations
    private let fileQueue = DispatchQueue(label: "com.mlog.widget.filequeue", qos: .utility)
    
    // MARK: - Initialization
    
    private init() {
        self.containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier)
        self.sharedUserDefaults = UserDefaults(suiteName: Self.appGroupIdentifier)
        
        Logger.shared.info("WidgetDataManager initialized with container: \(String(describing: containerURL?.path))")
    }
    
    // MARK: - Public Methods
    
    /// Save widget data to shared storage
    public func saveWidgetData(_ data: SharedWidgetData) {
        fileQueue.async { [weak self] in
            self?._saveWidgetData(data)
        }
    }
    
    /// Load widget data from shared storage
    public func loadWidgetData() -> SharedWidgetData? {
        return fileQueue.sync { [weak self] in
            return self?._loadWidgetData()
        }
    }
    
    /// Load widget data asynchronously
    public func loadWidgetData(completion: @escaping (SharedWidgetData?) -> Void) {
        fileQueue.async { [weak self] in
            let data = self?._loadWidgetData()
            DispatchQueue.main.async {
                completion(data)
            }
        }
    }
    
    /// Update widget data from guest repository
    public func updateFromGuestData(
        metrics: [GuestMetric],
        entries: [GuestEntry],
        favoriteMetricIds: Set<String> = []
    ) {
        let widgetData = SharedWidgetData.from(
            guestMetrics: metrics,
            guestEntries: entries,
            favoriteMetricIds: favoriteMetricIds
        )
        
        saveWidgetData(widgetData)
        requestWidgetRefresh()
    }
    
    /// Request all widgets to refresh their timelines
    public func requestWidgetRefresh() {
        Logger.shared.info("Requesting widget timeline refresh")
        
        WidgetCenter.shared.reloadAllTimelines()
        recordLastRefresh()
    }
    
    /// Request specific widget kind to refresh
    public func requestWidgetRefresh(for kind: String) {
        Logger.shared.info("Requesting widget refresh for kind: \(kind)")
        
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
        recordLastRefresh()
    }
    
    /// Get the last refresh timestamp
    public func getLastRefreshDate() -> Date? {
        return fileQueue.sync { [weak self] in
            return self?._getLastRefreshDate()
        }
    }
    
    /// Check if data is stale and needs refresh
    public func isDataStale() -> Bool {
        guard let data = loadWidgetData() else { return true }
        return data.isStale
    }
    
    // MARK: - Preferences Management
    
    /// Save favorite metric IDs
    public func saveFavoriteMetrics(_ metricIds: Set<String>) {
        sharedUserDefaults?.set(Array(metricIds), forKey: "favoriteMetrics")
    }
    
    /// Load favorite metric IDs
    public func loadFavoriteMetrics() -> Set<String> {
        guard let array = sharedUserDefaults?.array(forKey: "favoriteMetrics") as? [String] else {
            return Set()
        }
        return Set(array)
    }
    
    /// Save widget configuration preferences
    public func saveWidgetPreferences(_ preferences: WidgetPreferences) {
        do {
            let data = try JSONEncoder().encode(preferences)
            sharedUserDefaults?.set(data, forKey: "widgetPreferences")
        } catch {
            Logger.shared.error("Failed to save widget preferences: \(error)")
        }
    }
    
    /// Load widget configuration preferences
    public func loadWidgetPreferences() -> WidgetPreferences? {
        guard let data = sharedUserDefaults?.data(forKey: "widgetPreferences") else {
            return nil
        }
        
        do {
            return try JSONDecoder().decode(WidgetPreferences.self, from: data)
        } catch {
            Logger.shared.error("Failed to load widget preferences: \(error)")
            return nil
        }
    }
    
    /// Clear all shared data (useful for logout/reset)
    public func clearAllData() {
        fileQueue.async { [weak self] in
            self?._clearAllData()
        }
    }
    
    // MARK: - Private File Operations
    
    private func _saveWidgetData(_ data: SharedWidgetData) {
        guard let containerURL = containerURL else {
            Logger.shared.error("App Group container URL not available")
            return
        }
        
        let fileURL = containerURL.appendingPathComponent(SharedDataFile.widgetData.fileName)
        
        do {
            let jsonData = try JSONEncoder().encode(data)
            try jsonData.write(to: fileURL)
            Logger.shared.info("Widget data saved successfully")
        } catch {
            Logger.shared.error("Failed to save widget data: \(error)")
        }
    }
    
    private func _loadWidgetData() -> SharedWidgetData? {
        guard let containerURL = containerURL else {
            Logger.shared.error("App Group container URL not available")
            return nil
        }
        
        let fileURL = containerURL.appendingPathComponent(SharedDataFile.widgetData.fileName)
        
        do {
            let jsonData = try Data(contentsOf: fileURL)
            let data = try JSONDecoder().decode(SharedWidgetData.self, from: jsonData)
            Logger.shared.info("Widget data loaded successfully")
            return data
        } catch {
            Logger.shared.error("Failed to load widget data: \(error)")
            return nil
        }
    }
    
    private func recordLastRefresh() {
        fileQueue.async { [weak self] in
            self?._recordLastRefresh()
        }
    }
    
    private func _recordLastRefresh() {
        guard let containerURL = containerURL else { return }
        
        let fileURL = containerURL.appendingPathComponent(SharedDataFile.lastRefresh.fileName)
        let refreshData = LastRefreshData(timestamp: Date())
        
        do {
            let jsonData = try JSONEncoder().encode(refreshData)
            try jsonData.write(to: fileURL)
        } catch {
            Logger.shared.error("Failed to record last refresh: \(error)")
        }
    }
    
    private func _getLastRefreshDate() -> Date? {
        guard let containerURL = containerURL else { return nil }
        
        let fileURL = containerURL.appendingPathComponent(SharedDataFile.lastRefresh.fileName)
        
        do {
            let jsonData = try Data(contentsOf: fileURL)
            let refreshData = try JSONDecoder().decode(LastRefreshData.self, from: jsonData)
            return refreshData.timestamp
        } catch {
            Logger.shared.error("Failed to load last refresh date: \(error)")
            return nil
        }
    }
    
    private func _clearAllData() {
        guard let containerURL = containerURL else { return }
        
        let fileManager = FileManager.default
        let filesToClear = [
            SharedDataFile.widgetData.fileName,
            SharedDataFile.lastRefresh.fileName
        ]
        
        for fileName in filesToClear {
            let fileURL = containerURL.appendingPathComponent(fileName)
            try? fileManager.removeItem(at: fileURL)
        }
        
        // Clear shared user defaults
        sharedUserDefaults?.removeObject(forKey: "favoriteMetrics")
        sharedUserDefaults?.removeObject(forKey: "widgetPreferences")
        
        Logger.shared.info("All widget data cleared")
    }
}

// MARK: - Supporting Types

/// Stores the last refresh timestamp
private struct LastRefreshData: Codable {
    let timestamp: Date
}

/// Widget configuration preferences
public struct WidgetPreferences: Codable {
    /// Whether to show metric values in widgets
    public let showValues: Bool
    
    /// Whether to show time since last log
    public let showTimeSince: Bool
    
    /// Maximum number of recent entries to show
    public let maxRecentEntries: Int
    
    /// Default metric for small widget (if not configured via intent)
    public let defaultSmallWidgetMetric: String?
    
    /// Widget refresh interval preference
    public let preferredRefreshInterval: TimeInterval
    
    /// Privacy mode (hide sensitive values on lock screen)
    public let privacyMode: Bool
    
    public init(
        showValues: Bool = true,
        showTimeSince: Bool = true,
        maxRecentEntries: Int = 5,
        defaultSmallWidgetMetric: String? = nil,
        preferredRefreshInterval: TimeInterval = 15 * 60, // 15 minutes
        privacyMode: Bool = false
    ) {
        self.showValues = showValues
        self.showTimeSince = showTimeSince
        self.maxRecentEntries = maxRecentEntries
        self.defaultSmallWidgetMetric = defaultSmallWidgetMetric
        self.preferredRefreshInterval = preferredRefreshInterval
        self.privacyMode = privacyMode
    }
    
    /// Default preferences
    public static let `default` = WidgetPreferences()
}

// MARK: - Widget Data Manager Extensions

extension WidgetDataManager {
    
    /// Convenience method to get widget data or fallback to empty
    public func getWidgetDataOrEmpty() -> SharedWidgetData {
        return loadWidgetData() ?? .empty
    }
    
    /// Get recent entries limited by preferences
    public func getRecentEntries(limit: Int? = nil) -> [WidgetEntry] {
        let data = getWidgetDataOrEmpty()
        let preferences = loadWidgetPreferences() ?? .default
        let maxEntries = limit ?? preferences.maxRecentEntries
        
        return Array(data.recentEntries.prefix(maxEntries))
    }
    
    /// Get favorite metrics or fall back to most used
    public func getFavoriteMetrics(limit: Int = 4) -> [WidgetMetric] {
        let data = getWidgetDataOrEmpty()
        
        // First try to get explicitly marked favorites
        let favorites = data.favoriteMetrics
        if favorites.count >= limit {
            return Array(favorites.prefix(limit))
        }
        
        // Fall back to most recently used metrics
        let recentlyUsed = data.metricsByRecentActivity
        let combined = favorites + recentlyUsed.filter { !favorites.contains($0) }
        
        return Array(combined.prefix(limit))
    }
    
    /// Get metric by ID
    public func getMetric(by id: String) -> WidgetMetric? {
        let data = getWidgetDataOrEmpty()
        return data.metrics.first { $0.id == id }
    }
    
    /// Update metric as favorite
    public func toggleMetricFavorite(_ metricId: String) {
        var favorites = loadFavoriteMetrics()
        
        if favorites.contains(metricId) {
            favorites.remove(metricId)
        } else {
            favorites.insert(metricId)
        }
        
        saveFavoriteMetrics(favorites)
        requestWidgetRefresh()
    }
    
    /// Log a quick entry (for widget quick actions)
    public func logQuickEntry(metricId: String, value: Any) -> Bool {
        // This would integrate with the main app's logging system
        // For now, we'll just trigger a refresh
        Logger.shared.info("Quick log entry for metric: \(metricId), value: \(value)")
        
        // In a real implementation, this would:
        // 1. Validate the value
        // 2. Create a new entry in the database
        // 3. Update the widget data
        // 4. Trigger widget refresh
        
        requestWidgetRefresh()
        return true
    }
}

// MARK: - Logger Extension

/// Simple logger for widget operations
private extension WidgetDataManager {
    struct Logger {
        static let shared = Logger()
        
        func info(_ message: String) {
            print("[WidgetDataManager] INFO: \(message)")
        }
        
        func error(_ message: String) {
            print("[WidgetDataManager] ERROR: \(message)")
        }
    }
}