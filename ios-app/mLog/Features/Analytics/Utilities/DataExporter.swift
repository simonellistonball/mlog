//
//  DataExporter.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import Foundation
import UIKit

/// Utility class for exporting guest data in various formats
public struct DataExporter {
    
    // MARK: - Export Options
    
    public enum ExportFormat {
        case csv
        case json
        
        var fileExtension: String {
            switch self {
            case .csv: return "csv"
            case .json: return "json"
            }
        }
        
        var mimeType: String {
            switch self {
            case .csv: return "text/csv"
            case .json: return "application/json"
            }
        }
    }
    
    public enum ExportScope {
        case allData
        case dateRange(DateInterval)
        case specificMetrics([String])
        case recentEntries(Int)
    }
    
    // MARK: - Export Result
    
    public struct ExportResult {
        public let success: Bool
        public let fileURL: URL?
        public let fileName: String
        public let fileSize: Int64
        public let recordCount: Int
        public let error: Error?
        
        public init(
            success: Bool,
            fileURL: URL? = nil,
            fileName: String,
            fileSize: Int64 = 0,
            recordCount: Int = 0,
            error: Error? = nil
        ) {
            self.success = success
            self.fileURL = fileURL
            self.fileName = fileName
            self.fileSize = fileSize
            self.recordCount = recordCount
            self.error = error
        }
    }
    
    // MARK: - Main Export Methods
    
    /// Export data to CSV format
    public static func exportToCSV(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        scope: ExportScope = .allData,
        includeHeaders: Bool = true
    ) async -> ExportResult {
        
        do {
            let filteredData = filterDataByScope(entries: entries, metrics: metrics, scope: scope)
            let csvContent = generateCSVContent(
                entries: filteredData.entries,
                metrics: filteredData.metrics,
                includeHeaders: includeHeaders
            )
            
            let fileName = generateFileName(format: .csv, scope: scope)
            let fileURL = try await writeToFile(content: csvContent, fileName: fileName)
            
            let fileSize = try getFileSize(at: fileURL)
            
            return ExportResult(
                success: true,
                fileURL: fileURL,
                fileName: fileName,
                fileSize: fileSize,
                recordCount: filteredData.entries.count
            )
            
        } catch {
            let fileName = generateFileName(format: .csv, scope: scope)
            return ExportResult(
                success: false,
                fileName: fileName,
                error: error
            )
        }
    }
    
    /// Export data to JSON format
    public static func exportToJSON(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        scope: ExportScope = .allData,
        includeMetadata: Bool = true
    ) async -> ExportResult {
        
        do {
            let filteredData = filterDataByScope(entries: entries, metrics: metrics, scope: scope)
            let jsonContent = try generateJSONContent(
                entries: filteredData.entries,
                metrics: filteredData.metrics,
                includeMetadata: includeMetadata
            )
            
            let fileName = generateFileName(format: .json, scope: scope)
            let fileURL = try await writeToFile(content: jsonContent, fileName: fileName)
            
            let fileSize = try getFileSize(at: fileURL)
            
            return ExportResult(
                success: true,
                fileURL: fileURL,
                fileName: fileName,
                fileSize: fileSize,
                recordCount: filteredData.entries.count
            )
            
        } catch {
            let fileName = generateFileName(format: .json, scope: scope)
            return ExportResult(
                success: false,
                fileName: fileName,
                error: error
            )
        }
    }
    
    /// Export analytics statistics
    public static func exportAnalytics(
        _ analytics: AnalyticsStatistics,
        format: ExportFormat = .csv
    ) async -> ExportResult {
        
        do {
            let content: String
            switch format {
            case .csv:
                content = generateAnalyticsCSV(analytics)
            case .json:
                content = try generateAnalyticsJSON(analytics)
            }
            
            let fileName = "mLog_Analytics_\(Date().timeIntervalSince1970).\(format.fileExtension)"
            let fileURL = try await writeToFile(content: content, fileName: fileName)
            
            let fileSize = try getFileSize(at: fileURL)
            
            return ExportResult(
                success: true,
                fileURL: fileURL,
                fileName: fileName,
                fileSize: fileSize,
                recordCount: analytics.totalEntries
            )
            
        } catch {
            let fileName = "mLog_Analytics_\(Date().timeIntervalSince1970).\(format.fileExtension)"
            return ExportResult(
                success: false,
                fileName: fileName,
                error: error
            )
        }
    }
    
    // MARK: - Data Filtering
    
    private struct FilteredData {
        let entries: [GuestEntry]
        let metrics: [GuestMetric]
    }
    
    private static func filterDataByScope(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        scope: ExportScope
    ) -> FilteredData {
        
        switch scope {
        case .allData:
            return FilteredData(entries: entries, metrics: metrics)
            
        case .dateRange(let dateInterval):
            let filteredEntries = entries.filter { dateInterval.contains($0.recordedAt) }
            let relevantMetricIds = Set(filteredEntries.map { $0.metricId })
            let relevantMetrics = metrics.filter { relevantMetricIds.contains($0.id) }
            return FilteredData(entries: filteredEntries, metrics: relevantMetrics)
            
        case .specificMetrics(let metricIds):
            let metricIdSet = Set(metricIds)
            let filteredEntries = entries.filter { metricIdSet.contains($0.metricId) }
            let filteredMetrics = metrics.filter { metricIdSet.contains($0.id) }
            return FilteredData(entries: filteredEntries, metrics: filteredMetrics)
            
        case .recentEntries(let count):
            let recentEntries = Array(entries.sorted { $0.recordedAt > $1.recordedAt }.prefix(count))
            let relevantMetricIds = Set(recentEntries.map { $0.metricId })
            let relevantMetrics = metrics.filter { relevantMetricIds.contains($0.id) }
            return FilteredData(entries: recentEntries, metrics: relevantMetrics)
        }
    }
    
    // MARK: - CSV Generation
    
    private static func generateCSVContent(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        includeHeaders: Bool
    ) -> String {
        
        var csvLines: [String] = []
        
        // Add headers
        if includeHeaders {
            let headers = [
                "Entry ID",
                "Metric Name",
                "Metric Type",
                "Value",
                "Display Value",
                "Recorded Date",
                "Recorded Time",
                "Notes",
                "Location",
                "Created Date"
            ]
            csvLines.append(headers.joined(separator: ","))
        }
        
        // Create metric lookup dictionary
        let metricLookup = Dictionary(uniqueKeysWithValues: metrics.map { ($0.id, $0) })
        
        // Add data rows
        for entry in entries.sorted(by: { $0.recordedAt < $1.recordedAt }) {
            guard let metric = metricLookup[entry.metricId] else { continue }
            
            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .short
            
            let timeFormatter = DateFormatter()
            timeFormatter.timeStyle = .short
            
            let createdFormatter = DateFormatter()
            createdFormatter.dateStyle = .short
            createdFormatter.timeStyle = .short
            
            let row = [
                escapeCSVField(entry.id),
                escapeCSVField(metric.name),
                escapeCSVField(metric.type.displayName),
                escapeCSVField(entry.value.stringValue),
                escapeCSVField(entry.displayString(using: metric)),
                escapeCSVField(dateFormatter.string(from: entry.recordedAt)),
                escapeCSVField(timeFormatter.string(from: entry.recordedAt)),
                escapeCSVField(entry.notes ?? ""),
                escapeCSVField(entry.location?.displayString ?? ""),
                escapeCSVField(createdFormatter.string(from: entry.createdAt))
            ]
            
            csvLines.append(row.joined(separator: ","))
        }
        
        return csvLines.joined(separator: "\n")
    }
    
    private static func escapeCSVField(_ field: String) -> String {
        // Escape fields containing commas, quotes, or newlines
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return field
    }
    
    private static func generateAnalyticsCSV(_ analytics: AnalyticsStatistics) -> String {
        var csvLines: [String] = []
        
        // Summary section
        csvLines.append("mLog Analytics Export")
        csvLines.append("Generated,\(DateFormatter.exportTimestamp.string(from: analytics.generatedAt))")
        csvLines.append("Period,\(analytics.periodSummary)")
        csvLines.append("")
        
        // Overall statistics
        csvLines.append("Overall Statistics")
        csvLines.append("Total Entries,\(analytics.totalEntries)")
        csvLines.append("Active Metrics,\(analytics.activeMetrics)")
        csvLines.append("Days with Entries,\(analytics.uniqueDaysWithEntries)")
        csvLines.append("Average Entries/Day,\(String(format: "%.1f", analytics.averageEntriesPerDay))")
        csvLines.append("Current Streak,\(analytics.overallCurrentStreakDisplay)")
        csvLines.append("Longest Streak,\(analytics.overallLongestStreakDisplay)")
        csvLines.append("")
        
        // Metric statistics
        csvLines.append("Metric Statistics")
        csvLines.append("Metric Name,Type,Total Entries,Average Value,Min Value,Max Value,Current Streak,Longest Streak,Trend")
        
        for metric in analytics.metricStatistics.filter({ $0.hasData }) {
            let row = [
                escapeCSVField(metric.metricName),
                escapeCSVField(metric.metricType.displayName),
                String(metric.totalEntries),
                metric.averageValueDisplay,
                String(metric.minimumValue ?? 0),
                String(metric.maximumValue ?? 0),
                metric.streakInfo.currentStreakDisplay,
                metric.streakInfo.longestStreakDisplay,
                escapeCSVField(metric.trendDirection.displayName)
            ]
            csvLines.append(row.joined(separator: ","))
        }
        
        return csvLines.joined(separator: "\n")
    }
    
    // MARK: - JSON Generation
    
    private static func generateJSONContent(
        entries: [GuestEntry],
        metrics: [GuestMetric],
        includeMetadata: Bool
    ) throws -> String {
        
        var exportData: [String: Any] = [:]
        
        if includeMetadata {
            exportData["metadata"] = [
                "exportedAt": Date().timeIntervalSince1970,
                "exportedBy": "mLog iOS",
                "version": "1.0",
                "totalEntries": entries.count,
                "totalMetrics": metrics.count
            ]
        }
        
        // Export metrics
        let metricsData = try metrics.map { metric in
            return [
                "id": metric.id,
                "name": metric.name,
                "description": metric.description ?? "",
                "type": metric.type.rawValue,
                "createdAt": metric.createdAt.timeIntervalSince1970,
                "isActive": metric.isActive,
                "displayOrder": metric.displayOrder,
                "colorHex": metric.colorHex ?? "",
                "iconName": metric.iconName ?? ""
            ]
        }
        
        // Export entries
        let entriesData = try entries.map { entry in
            var entryData: [String: Any] = [
                "id": entry.id,
                "metricId": entry.metricId,
                "value": entry.value.stringValue,
                "recordedAt": entry.recordedAt.timeIntervalSince1970,
                "createdAt": entry.createdAt.timeIntervalSince1970
            ]
            
            if let notes = entry.notes {
                entryData["notes"] = notes
            }
            
            if let location = entry.location {
                entryData["location"] = [
                    "latitude": location.latitude,
                    "longitude": location.longitude,
                    "accuracy": location.accuracy ?? 0,
                    "altitude": location.altitude ?? 0,
                    "name": location.name ?? "",
                    "address": location.address ?? ""
                ]
            }
            
            return entryData
        }
        
        exportData["metrics"] = metricsData
        exportData["entries"] = entriesData
        
        let jsonData = try JSONSerialization.data(withJSONObject: exportData, options: .prettyPrinted)
        return String(data: jsonData, encoding: .utf8) ?? ""
    }
    
    private static func generateAnalyticsJSON(_ analytics: AnalyticsStatistics) throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .prettyPrinted
        
        let jsonData = try encoder.encode(analytics)
        return String(data: jsonData, encoding: .utf8) ?? ""
    }
    
    // MARK: - File Operations
    
    private static func writeToFile(content: String, fileName: String) async throws -> URL {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsPath.appendingPathComponent(fileName)
        
        try content.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }
    
    private static func getFileSize(at url: URL) throws -> Int64 {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return attributes[.size] as? Int64 ?? 0
    }
    
    private static func generateFileName(format: ExportFormat, scope: ExportScope) -> String {
        let timestamp = Int(Date().timeIntervalSince1970)
        let scopeString: String
        
        switch scope {
        case .allData:
            scopeString = "AllData"
        case .dateRange:
            scopeString = "DateRange"
        case .specificMetrics:
            scopeString = "SelectedMetrics"
        case .recentEntries(let count):
            scopeString = "Recent\(count)"
        }
        
        return "mLog_\(scopeString)_\(timestamp).\(format.fileExtension)"
    }
    
    // MARK: - Sharing
    
    /// Present share sheet for exported file
    public static func shareExportedFile(
        _ result: ExportResult,
        from viewController: UIViewController,
        sourceView: UIView? = nil,
        completion: ((Bool) -> Void)? = nil
    ) {
        guard result.success, let fileURL = result.fileURL else {
            completion?(false)
            return
        }
        
        let activityViewController = UIActivityViewController(
            activityItems: [fileURL],
            applicationActivities: nil
        )
        
        // Configure for iPad
        if let popover = activityViewController.popoverPresentationController {
            if let sourceView = sourceView {
                popover.sourceView = sourceView
                popover.sourceRect = sourceView.bounds
            } else {
                popover.sourceView = viewController.view
                popover.sourceRect = CGRect(x: viewController.view.bounds.midX, y: viewController.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
        }
        
        activityViewController.completionWithItemsHandler = { _, completed, _, _ in
            completion?(completed)
        }
        
        viewController.present(activityViewController, animated: true)
    }
    
    /// Get formatted file size string
    public static func formatFileSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
    
    /// Clean up temporary export files
    public static func cleanupTempFiles() {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        
        do {
            let files = try FileManager.default.contentsOfDirectory(at: documentsPath, includingPropertiesForKeys: nil)
            let exportFiles = files.filter { $0.lastPathComponent.hasPrefix("mLog_") }
            
            for file in exportFiles {
                // Delete files older than 24 hours
                let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
                if let creationDate = attributes[.creationDate] as? Date,
                   Date().timeIntervalSince(creationDate) > 24 * 60 * 60 {
                    try FileManager.default.removeItem(at: file)
                }
            }
        } catch {
            // Silently fail cleanup
        }
    }
}

// MARK: - Extensions

private extension DateFormatter {
    static let exportTimestamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}