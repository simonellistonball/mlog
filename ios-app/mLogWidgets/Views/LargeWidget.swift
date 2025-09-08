//
//  LargeWidget.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import WidgetKit

/// Large widget view showing recent entries and quick actions
public struct LargeWidgetView: View {
    let entry: ActivityEntry
    
    public var body: some View {
        Group {
            if entry.isPlaceholder {
                placeholderView
            } else {
                mainView
            }
        }
        .containerBackground(for: .widget) {
            backgroundGradient
        }
    }
    
    // MARK: - Main View
    
    private var mainView: some View {
        VStack(spacing: 16) {
            // Header with statistics
            headerView
            
            // Content based on available data
            if !entry.recentEntries.isEmpty {
                VStack(spacing: 12) {
                    recentEntriesSection
                    quickActionsSection
                }
            } else {
                emptyStateView
            }
            
            Spacer()
        }
        .padding(16)
    }
    
    // MARK: - Header View
    
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Activity")
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.bold)
                
                if let statistics = entry.statistics {
                    Text(statistics.primaryStatistic)
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Quick stats
            quickStatsView
        }
    }
    
    private var quickStatsView: some View {
        HStack(spacing: 12) {
            if let statistics = entry.statistics {
                StatPill(
                    icon: "checkmark.circle.fill",
                    value: "\(statistics.todayEntries)",
                    label: "Today",
                    color: .green
                )
                
                if statistics.currentStreak > 0 {
                    StatPill(
                        icon: "flame.fill",
                        value: "\(statistics.currentStreak)",
                        label: "Streak",
                        color: .orange
                    )
                }
            }
        }
    }
    
    // MARK: - Recent Entries Section
    
    private var recentEntriesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent Entries")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
                
                Spacer()
                
                Link(destination: WidgetAction.openApp.url!) {
                    Text("View All")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(.blue)
                }
            }
            
            LazyVStack(spacing: 6) {
                ForEach(displayedEntries, id: \.id) { entry in
                    RecentEntryRowView(entry: entry)
                        .widgetURL(WidgetAction.openMetric(metricId: entry.metricId).url)
                }
            }
        }
    }
    
    private var displayedEntries: [WidgetEntry] {
        Array(entry.recentEntries.prefix(3))
    }
    
    // MARK: - Quick Actions Section
    
    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Actions")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
            
            HStack(spacing: 8) {
                ForEach(quickActionMetrics, id: \.id) { metric in
                    QuickActionButton(metric: metric)
                        .widgetURL(WidgetAction.quickLog(metricId: metric.id).url)
                }
                
                if quickActionMetrics.count < 4 {
                    AddMetricButton()
                        .widgetURL(WidgetAction.openApp.url)
                }
            }
        }
    }
    
    private var quickActionMetrics: [WidgetMetric] {
        Array(entry.favoriteMetrics.prefix(3))
    }
    
    // MARK: - Empty State View
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.6))
            
            VStack(spacing: 4) {
                Text("Start Tracking")
                    .font(.system(.title3, design: .rounded))
                    .fontWeight(.semibold)
                
                Text("Log your first metric to see your activity here")
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            HStack(spacing: 8) {
                ForEach(entry.favoriteMetrics.prefix(2), id: \.id) { metric in
                    QuickActionButton(metric: metric)
                        .widgetURL(WidgetAction.quickLog(metricId: metric.id).url)
                }
            }
        }
    }
    
    // MARK: - Placeholder View
    
    private var placeholderView: some View {
        VStack(spacing: 16) {
            // Header placeholder
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 80, height: 20)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 120, height: 12)
                }
                
                Spacer()
                
                HStack(spacing: 12) {
                    PlaceholderStatPill()
                    PlaceholderStatPill()
                }
            }
            
            // Recent entries placeholder
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 120, height: 16)
                
                LazyVStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { _ in
                        PlaceholderEntryRow()
                    }
                }
            }
            
            // Quick actions placeholder
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 100, height: 16)
                
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { _ in
                        PlaceholderQuickAction()
                    }
                }
            }
            
            Spacer()
        }
        .padding(16)
        .redacted(reason: .placeholder)
    }
    
    // MARK: - Background
    
    private var backgroundGradient: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: Color(.systemBackground), location: 0.0),
                .init(color: Color(.systemBackground).opacity(0.95), location: 0.9),
                .init(color: Color(.systemGray6), location: 1.0)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Supporting Views

/// Statistics pill display
struct StatPill: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(color)
            
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.semibold)
                
                Text(label)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}

/// Recent entry row
struct RecentEntryRowView: View {
    let entry: WidgetEntry
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: entry.iconName)
                .font(.title3)
                .foregroundColor(Color(hex: entry.colorHex))
                .frame(width: 24, height: 24)
            
            // Content
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.metricName)
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.medium)
                    .lineLimit(1)
                
                Text(entry.value)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            // Time
            Text(entry.timeDescription)
                .font(.system(.caption2, design: .rounded))
                .foregroundColor(Color.secondary.opacity(0.6))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(10)
    }
}

/// Quick action button
struct QuickActionButton: View {
    let metric: WidgetMetric
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: metric.iconName.isEmpty ? metric.type.defaultIcon : metric.iconName)
                .font(.title3)
                .foregroundColor(Color(hex: metric.colorHex))
                .frame(width: 24, height: 24)
            
            Text(metric.name)
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.medium)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(hex: metric.colorHex).opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: metric.colorHex).opacity(0.3), lineWidth: 1)
        )
    }
}

/// Add metric button
struct AddMetricButton: View {
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "plus.circle.dashed")
                .font(.title3)
                .foregroundColor(.secondary)
                .frame(width: 24, height: 24)
            
            Text("Add")
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.medium)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        )
    }
}

// MARK: - Placeholder Views

struct PlaceholderStatPill: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.secondary.opacity(0.3))
            .frame(width: 50, height: 24)
    }
}

struct PlaceholderEntryRow: View {
    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 80, height: 12)
                
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 60, height: 10)
            }
            
            Spacer()
            
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 40, height: 10)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(10)
    }
}

struct PlaceholderQuickAction: View {
    var body: some View {
        VStack(spacing: 4) {
            Circle()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 24, height: 24)
            
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 40, height: 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(12)
    }
}

// MARK: - Advanced Features

/// Enhanced large widget with insights
struct EnhancedLargeWidgetView: View {
    let entry: ActivityEntry
    let showInsights: Bool
    
    init(entry: ActivityEntry, showInsights: Bool = true) {
        self.entry = entry
        self.showInsights = showInsights
    }
    
    var body: some View {
        VStack(spacing: 12) {
            headerWithInsights
            
            if !entry.recentEntries.isEmpty {
                recentEntriesWithTrends
                insightsSection
            } else {
                motivationalEmptyState
            }
            
            Spacer()
        }
        .padding(16)
        .containerBackground(for: .widget) {
            dynamicBackground
        }
    }
    
    private var headerWithInsights: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your Progress")
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.bold)
                
                if let insight = dailyInsight {
                    Text(insight)
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            
            Spacer()
            
            progressRing
        }
    }
    
    private var dailyInsight: String? {
        guard let statistics = entry.statistics else { return nil }
        
        if statistics.todayEntries == 0 {
            return "Start your day by logging a metric"
        } else if statistics.todayEntries >= 3 {
            return "Great job! You're on track today"
        } else {
            return "Keep going - \(3 - statistics.todayEntries) more to go"
        }
    }
    
    private var progressRing: some View {
        ZStack {
            Circle()
                .stroke(Color(.systemGray5), lineWidth: 4)
            
            Circle()
                .trim(from: 0, to: progressPercentage)
                .stroke(
                    LinearGradient(
                        colors: [.blue, .green],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            
            Text("\(Int(progressPercentage * 100))%")
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.bold)
        }
        .frame(width: 40, height: 40)
    }
    
    private var progressPercentage: Double {
        guard let statistics = entry.statistics else { return 0.0 }
        let target = 5 // Daily target
        return min(Double(statistics.todayEntries) / Double(target), 1.0)
    }
    
    private var recentEntriesWithTrends: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Activity Timeline")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
                
                Spacer()
                
                trendIndicator
            }
            
            // Timeline view of entries
            TimelineView(entries: Array(entry.recentEntries.prefix(3)))
        }
    }
    
    private var trendIndicator: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.up.right")
                .font(.caption2)
                .foregroundColor(.green)
            
            Text("+2 this week")
                .font(.system(.caption2, design: .rounded))
                .foregroundColor(.secondary)
        }
    }
    
    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Insights")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
            
            HStack {
                InsightCard(
                    title: "Most Active",
                    value: "Water",
                    icon: "drop.fill",
                    color: .blue
                )
                
                InsightCard(
                    title: "Streak",
                    value: "\(entry.statistics?.currentStreak ?? 0) days",
                    icon: "flame.fill",
                    color: .orange
                )
            }
        }
    }
    
    private var motivationalEmptyState: some View {
        VStack(spacing: 12) {
            Text("🎯")
                .font(.system(size: 30))
            
            Text("Ready to start tracking?")
                .font(.system(.title3, design: .rounded))
                .fontWeight(.semibold)
            
            Text("Your journey to better habits begins with the first log")
                .font(.system(.caption, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
    
    private var dynamicBackground: some View {
        let timeOfDay = Calendar.current.component(.hour, from: Date())
        let colors: [Color]
        
        switch timeOfDay {
        case 6..<12:
            colors = [Color(.systemBackground), Color.yellow.opacity(0.1)]
        case 12..<18:
            colors = [Color(.systemBackground), Color.blue.opacity(0.1)]
        case 18..<22:
            colors = [Color(.systemBackground), Color.orange.opacity(0.1)]
        default:
            colors = [Color(.systemBackground), Color.purple.opacity(0.1)]
        }
        
        return LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct TimelineView: View {
    let entries: [WidgetEntry]
    
    var body: some View {
        VStack(spacing: 4) {
            ForEach(entries.indices, id: \.self) { index in
                HStack {
                    // Timeline connector
                    VStack {
                        Circle()
                            .fill(Color(hex: entries[index].colorHex))
                            .frame(width: 8, height: 8)
                        
                        if index < entries.count - 1 {
                            Rectangle()
                                .fill(Color(.systemGray4))
                                .frame(width: 2, height: 20)
                        }
                    }
                    
                    // Entry content
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(entries[index].metricName)
                                .font(.system(.caption, design: .rounded))
                                .fontWeight(.medium)
                            
                            Spacer()
                            
                            Text(entries[index].timeDescription)
                                .font(.system(.caption2, design: .rounded))
                                .foregroundColor(Color.secondary.opacity(0.6))
                        }
                        
                        Text(entries[index].value)
                            .font(.system(.caption2, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
            }
        }
    }
}

struct InsightCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(color)
                .frame(width: 16)
            
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.semibold)
            }
            
            Spacer()
        }
        .padding(8)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}

// MARK: - Preview

struct LargeWidget_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // With data
            LargeWidgetView(entry: ActivityEntry(
                date: Date(),
                recentEntries: Array(SharedWidgetData.sample.recentEntries.prefix(3)),
                favoriteMetrics: Array(SharedWidgetData.sample.favoriteMetrics.prefix(3)),
                statistics: SharedWidgetData.sample.statistics
            ))
            .previewContext(WidgetPreviewContext(family: .systemLarge))
            .previewDisplayName("With Data")
            
            // Empty state
            LargeWidgetView(entry: ActivityEntry(
                date: Date(),
                favoriteMetrics: Array(SharedWidgetData.sample.favoriteMetrics.prefix(2))
            ))
            .previewContext(WidgetPreviewContext(family: .systemLarge))
            .previewDisplayName("Empty State")
            
            // Placeholder
            LargeWidgetView(entry: ActivityEntry(
                date: Date(),
                isPlaceholder: true
            ))
            .previewContext(WidgetPreviewContext(family: .systemLarge))
            .previewDisplayName("Placeholder")
            
            // Enhanced view
            EnhancedLargeWidgetView(entry: ActivityEntry(
                date: Date(),
                recentEntries: Array(SharedWidgetData.sample.recentEntries.prefix(3)),
                favoriteMetrics: Array(SharedWidgetData.sample.favoriteMetrics.prefix(2)),
                statistics: SharedWidgetData.sample.statistics
            ))
            .previewContext(WidgetPreviewContext(family: .systemLarge))
            .previewDisplayName("Enhanced")
        }
    }
}