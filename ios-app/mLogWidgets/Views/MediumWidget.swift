//
//  MediumWidget.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import WidgetKit
import AppIntents

/// Medium widget view displaying a 2x2 grid of favorite metrics
public struct MediumWidgetView: View {
    let entry: MetricsGridEntry
    
    public var body: some View {
        Group {
            if entry.isPlaceholder {
                placeholderView
            } else if !entry.metrics.isEmpty {
                metricsGridView
            } else {
                noMetricsView
            }
        }
        .containerBackground(for: .widget) {
            backgroundGradient
        }
    }
    
    // MARK: - Metrics Grid View
    
    private var metricsGridView: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Text("Quick Log")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.bold)
                
                Spacer()
                
                todayBadge
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            // 2x2 Grid
            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(displayMetrics, id: \.id) { metric in
                    MetricGridItemView(metric: metric)
                        .widgetURL(WidgetAction.quickLog(metricId: metric.id).url)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Grid Configuration
    
    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
    }
    
    private var displayMetrics: [WidgetMetric] {
        let availableMetrics = entry.metrics
        let maxMetrics = 4
        
        if availableMetrics.count <= maxMetrics {
            return availableMetrics
        }
        
        // Prioritize metrics that haven't been logged today
        let unloggedToday = availableMetrics.filter { !$0.loggedToday }
        let loggedToday = availableMetrics.filter { $0.loggedToday }
        
        var displayMetrics: [WidgetMetric] = []
        
        // Add unlogged metrics first
        displayMetrics.append(contentsOf: Array(unloggedToday.prefix(maxMetrics)))
        
        // Fill remaining slots with logged metrics if needed
        let remainingSlots = maxMetrics - displayMetrics.count
        if remainingSlots > 0 {
            displayMetrics.append(contentsOf: Array(loggedToday.prefix(remainingSlots)))
        }
        
        return Array(displayMetrics.prefix(maxMetrics))
    }
    
    // MARK: - Today Badge
    
    private var todayBadge: some View {
        let todayCount = entry.metrics.filter { $0.loggedToday }.count
        let totalCount = entry.metrics.count
        
        return HStack(spacing: 4) {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption2)
                .foregroundColor(.green)
            
            Text("\(todayCount)/\(totalCount)")
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
    
    // MARK: - Placeholder View
    
    private var placeholderView: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Quick Log")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.bold)
                    .redacted(reason: .placeholder)
                
                Spacer()
                
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 40, height: 16)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(0..<4, id: \.self) { index in
                    PlaceholderMetricItemView()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - No Metrics View
    
    private var noMetricsView: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.grid.2x2")
                .font(.title2)
                .foregroundColor(.secondary)
            
            Text("No Metrics")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
            
            Text("Add favorite metrics to see them here")
                .font(.system(.caption, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .widgetURL(WidgetAction.openApp.url)
    }
    
    // MARK: - Background
    
    private var backgroundGradient: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: Color(.systemBackground), location: 0.0),
                .init(color: Color(.systemBackground).opacity(0.98), location: 0.8),
                .init(color: Color(.systemGray6), location: 1.0)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Metric Grid Item View

struct MetricGridItemView: View {
    let metric: WidgetMetric
    
    var body: some View {
        VStack(spacing: 6) {
            // Header with icon and status
            HStack {
                metricIcon
                    .font(.title3)
                    .foregroundColor(Color(hex: metric.colorHex))
                
                Spacer()
                
                if metric.loggedToday {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.green)
                }
            }
            
            // Metric name
            Text(metric.name)
                .font(.system(.caption, design: .rounded))
                .fontWeight(.semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            // Value or prompt
            HStack {
                if let lastValue = metric.lastValue {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(metric.displayText)
                            .font(.system(.caption2, design: .rounded))
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        
                        if let timeSince = metric.timeSinceLastLog {
                            Text(timeSince)
                                .font(.system(.caption2, design: .rounded))
                                .foregroundColor(Color.secondary.opacity(0.6))
                        }
                    }
                } else {
                    Text("Tap to log")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundColor(Color.secondary.opacity(0.6))
                }
                
                Spacer()
                
                // Quick action indicator
                quickActionIndicator
            }
        }
        .padding(12)
        .background(itemBackground)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: metric.colorHex).opacity(0.3), lineWidth: 1)
        )
    }
    
    @ViewBuilder
    private var metricIcon: some View {
        if metric.iconName.isEmpty {
            Image(systemName: metric.type.defaultIcon)
        } else {
            Image(systemName: metric.iconName)
        }
    }
    
    private var itemBackground: some View {
        Color(hex: metric.colorHex)
            .opacity(0.05)
            .background(Color(.systemBackground))
    }
    
    @ViewBuilder
    private var quickActionIndicator: some View {
        switch metric.type {
        case .boolean:
            Image(systemName: "checkmark.circle")
                .font(.caption)
                .foregroundColor(.secondary)
        case .numeric:
            Image(systemName: "plus.circle")
                .font(.caption)
                .foregroundColor(.secondary)
        case .scale:
            HStack(spacing: 1) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(Color.secondary.opacity(0.4))
                        .frame(width: 3, height: 3)
                }
            }
        default:
            Image(systemName: "pencil.circle")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Placeholder Metric Item View

struct PlaceholderMetricItemView: View {
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Circle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 20, height: 20)
                
                Spacer()
                
                Circle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 12, height: 12)
            }
            
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.3))
                .frame(height: 12)
            
            HStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(height: 10)
                
                Spacer()
                
                Circle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 12, height: 12)
            }
        }
        .padding(12)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(12)
        .redacted(reason: .placeholder)
    }
}

// MARK: - Advanced Features

/// Enhanced metric item with trend indicator
struct EnhancedMetricGridItemView: View {
    let metric: WidgetMetric
    let showTrend: Bool
    
    init(metric: WidgetMetric, showTrend: Bool = false) {
        self.metric = metric
        self.showTrend = showTrend
    }
    
    var body: some View {
        VStack(spacing: 6) {
            // Header with icon, status, and trend
            HStack {
                metricIcon
                    .font(.title3)
                    .foregroundColor(Color(hex: metric.colorHex))
                
                Spacer()
                
                HStack(spacing: 4) {
                    if showTrend {
                        trendIndicator
                    }
                    
                    if metric.loggedToday {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundColor(.green)
                    }
                }
            }
            
            // Metric name with priority indicator
            HStack {
                Text(metric.name)
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                
                Spacer()
                
                if isPriorityMetric {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.orange)
                }
            }
            
            // Value with context
            valueWithContext
        }
        .padding(12)
        .background(itemBackground)
        .cornerRadius(12)
        .overlay(borderOverlay)
    }
    
    @ViewBuilder
    private var metricIcon: some View {
        if metric.iconName.isEmpty {
            Image(systemName: metric.type.defaultIcon)
        } else {
            Image(systemName: metric.iconName)
        }
    }
    
    @ViewBuilder
    private var trendIndicator: some View {
        // Placeholder for trend calculation
        // In a real implementation, this would show trend based on recent values
        Image(systemName: "arrow.up.right")
            .font(.caption2)
            .foregroundColor(.green)
    }
    
    private var isPriorityMetric: Bool {
        // Logic to determine if metric needs attention
        guard let lastLoggedAt = metric.lastLoggedAt else { return true }
        let daysSinceLastLog = Calendar.current.dateComponents([.day], from: lastLoggedAt, to: Date()).day ?? 0
        return daysSinceLastLog >= 2
    }
    
    @ViewBuilder
    private var valueWithContext: some View {
        HStack {
            if let lastValue = metric.lastValue {
                VStack(alignment: .leading, spacing: 1) {
                    Text(metric.displayText)
                        .font(.system(.caption2, design: .rounded))
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    
                    contextualTimeLabel
                }
            } else {
                Text("Not logged")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(Color.secondary.opacity(0.6))
            }
            
            Spacer()
            
            quickActionButton
        }
    }
    
    @ViewBuilder
    private var contextualTimeLabel: some View {
        if let timeSince = metric.timeSinceLastLog {
            Text(timeSince)
                .font(.system(.caption2, design: .rounded))
                .foregroundColor(timeLabelColor)
        }
    }
    
    private var timeLabelColor: Color {
        guard let lastLoggedAt = metric.lastLoggedAt else { return Color.secondary.opacity(0.6) }
        let hoursAgo = Calendar.current.dateComponents([.hour], from: lastLoggedAt, to: Date()).hour ?? 0
        
        if hoursAgo < 6 {
            return .green
        } else if hoursAgo < 24 {
            return .secondary
        } else {
            return .orange
        }
    }
    
    @ViewBuilder
    private var quickActionButton: some View {
        Button(intent: QuickLogIntent(metricId: metric.id)) {
            Image(systemName: "plus.circle.fill")
                .font(.caption)
                .foregroundColor(Color(hex: metric.colorHex))
        }
        .buttonStyle(.plain)
    }
    
    private var itemBackground: some View {
        Color(hex: metric.colorHex)
            .opacity(metric.loggedToday ? 0.08 : 0.03)
            .background(Color(.systemBackground))
    }
    
    private var borderOverlay: some View {
        RoundedRectangle(cornerRadius: 12)
            .stroke(
                Color(hex: metric.colorHex).opacity(metric.loggedToday ? 0.5 : 0.2),
                lineWidth: metric.loggedToday ? 1.5 : 1
            )
    }
}

// MARK: - Intent for Quick Actions

struct QuickLogIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Log Metric"
    
    @Parameter(title: "Metric ID")
    var metricId: String
    
    init(metricId: String) {
        self.metricId = metricId
    }
    
    init() {
        self.metricId = ""
    }
    
    func perform() async throws -> some IntentResult {
        // This would integrate with the app's logging system
        // For now, just open the deep link
        guard let url = WidgetAction.quickLog(metricId: metricId).url else {
            throw IntentError.invalidMetric
        }
        
        // In iOS 17+, you could use OpenURLIntent
        return .result()
    }
}

enum IntentError: Error {
    case invalidMetric
}

// MARK: - Preview

struct MediumWidget_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // With metrics
            MediumWidgetView(entry: MetricsGridEntry(
                date: Date(),
                metrics: Array(SharedWidgetData.sample.favoriteMetrics.prefix(4)),
                configuration: MetricsGridConfigurationIntent()
            ))
            .previewContext(WidgetPreviewContext(family: .systemMedium))
            .previewDisplayName("With Metrics")
            
            // Placeholder
            MediumWidgetView(entry: MetricsGridEntry(
                date: Date(),
                configuration: MetricsGridConfigurationIntent(),
                isPlaceholder: true
            ))
            .previewContext(WidgetPreviewContext(family: .systemMedium))
            .previewDisplayName("Placeholder")
            
            // No metrics
            MediumWidgetView(entry: MetricsGridEntry(
                date: Date(),
                configuration: MetricsGridConfigurationIntent()
            ))
            .previewContext(WidgetPreviewContext(family: .systemMedium))
            .previewDisplayName("No Metrics")
            
            // Enhanced view
            MetricGridItemView(metric: SharedWidgetData.sample.favoriteMetrics.first!)
                .frame(width: 150, height: 100)
                .previewDisplayName("Grid Item")
        }
    }
}