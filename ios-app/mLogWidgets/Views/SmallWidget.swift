//
//  SmallWidget.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import WidgetKit

/// Small widget view for quick logging a single metric
public struct SmallWidgetView: View {
    let entry: QuickLogEntry
    
    public var body: some View {
        Group {
            if entry.isPlaceholder {
                placeholderView
            } else if let metric = entry.metric {
                metricView(for: metric)
            } else {
                noMetricView
            }
        }
        .containerBackground(for: .widget) {
            backgroundGradient
        }
    }
    
    // MARK: - Metric View
    
    @ViewBuilder
    private func metricView(for metric: WidgetMetric) -> some View {
        VStack(spacing: 8) {
            // Header with icon and name
            HStack {
                metricIcon(for: metric)
                    .font(.title2)
                    .foregroundColor(Color(hex: metric.colorHex))
                
                Spacer()
                
                if metric.loggedToday {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
            
            Spacer()
            
            // Metric name
            Text(metric.name)
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            
            // Last value or prompt
            if let lastValue = metric.lastValue {
                VStack(spacing: 2) {
                    Text(metric.displayText)
                        .font(.system(.caption, design: .rounded))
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
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding()
        .widgetURL(WidgetAction.quickLog(metricId: metric.id).url)
    }
    
    // MARK: - Icon Helper
    
    @ViewBuilder
    private func metricIcon(for metric: WidgetMetric) -> some View {
        if metric.iconName.isEmpty {
            Image(systemName: metric.type.defaultIcon)
        } else {
            Image(systemName: metric.iconName)
        }
    }
    
    // MARK: - Placeholder View
    
    private var placeholderView: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "drop.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Spacer()
                
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 12, height: 12)
            }
            
            Spacer()
            
            Text("Water Intake")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
                .redacted(reason: .placeholder)
            
            Text("8 glasses")
                .font(.system(.caption, design: .rounded))
                .fontWeight(.medium)
                .foregroundColor(.secondary)
                .redacted(reason: .placeholder)
            
            Text("2h ago")
                .font(.system(.caption2, design: .rounded))
                .foregroundColor(Color.secondary.opacity(0.6))
                .redacted(reason: .placeholder)
            
            Spacer()
        }
        .padding()
    }
    
    // MARK: - No Metric View
    
    private var noMetricView: some View {
        VStack(spacing: 8) {
            Image(systemName: "plus.circle")
                .font(.title)
                .foregroundColor(.secondary)
            
            Text("No Metric")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
            
            Text("Configure in widget settings")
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
                .init(color: Color(.systemBackground).opacity(0.95), location: 0.7),
                .init(color: Color(.systemGray6), location: 1.0)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Supporting Extensions

extension WidgetMetricType {
    /// Default icon for each metric type
    var defaultIcon: String {
        switch self {
        case .numeric:
            return "number.circle"
        case .scale:
            return "slider.horizontal.3"
        case .boolean:
            return "checkmark.circle"
        case .text:
            return "text.alignleft"
        case .duration:
            return "stopwatch"
        case .photo:
            return "camera"
        }
    }
}

extension Color {
    /// Initialize color from hex string
    init(hex: String) {
        let scanner = Scanner(string: hex.replacingOccurrences(of: "#", with: ""))
        var hexNumber: UInt64 = 0
        
        if scanner.scanHexInt64(&hexNumber) {
            let red = Double((hexNumber & 0xFF0000) >> 16) / 255.0
            let green = Double((hexNumber & 0x00FF00) >> 8) / 255.0
            let blue = Double(hexNumber & 0x0000FF) / 255.0
            
            self.init(red: red, green: green, blue: blue)
        } else {
            self.init(.blue) // Fallback color
        }
    }
}

// MARK: - Quick Actions for Different Metric Types

/// Helper view for displaying type-specific quick actions
struct QuickActionView: View {
    let metric: WidgetMetric
    
    var body: some View {
        switch metric.type {
        case .boolean:
            booleanQuickAction
        case .numeric:
            numericQuickAction
        case .scale:
            scaleQuickAction
        default:
            defaultQuickAction
        }
    }
    
    private var booleanQuickAction: some View {
        HStack {
            Link(destination: WidgetAction.quickLog(metricId: metric.id).url!) {
                Label("Toggle", systemImage: "checkmark.circle")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(hex: metric.colorHex).opacity(0.2))
                    .cornerRadius(8)
            }
        }
    }
    
    private var numericQuickAction: some View {
        HStack(spacing: 4) {
            Link(destination: WidgetAction.quickDecrement(metricId: metric.id).url!) {
                Image(systemName: "minus.circle.fill")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Link(destination: WidgetAction.quickIncrement(metricId: metric.id).url!) {
                Image(systemName: "plus.circle.fill")
                    .font(.caption)
                    .foregroundColor(Color(hex: metric.colorHex))
            }
        }
    }
    
    private var scaleQuickAction: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { value in
                Link(destination: WidgetAction.quickLog(metricId: metric.id).url!) {
                    Circle()
                        .fill(Color(hex: metric.colorHex).opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
        }
    }
    
    private var defaultQuickAction: some View {
        Link(destination: WidgetAction.quickLog(metricId: metric.id).url!) {
            Text("Log")
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(hex: metric.colorHex).opacity(0.2))
                .cornerRadius(8)
        }
    }
}

// MARK: - Privacy-Aware Value Display

/// Helper for displaying values with privacy considerations
struct PrivacyAwareValueView: View {
    let metric: WidgetMetric
    let showValue: Bool
    
    var body: some View {
        AnyView(Group {
            if showValue {
                if let lastValue = metric.lastValue {
                    Text(metric.displayText)
                        .font(.system(.caption, design: .rounded))
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                } else {
                    Text("Not logged")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(Color.secondary.opacity(0.6))
                }
            } else {
                // Privacy mode - show generic indicator
                HStack {
                    Image(systemName: "eye.slash")
                        .font(.caption2)
                    Text("Value hidden")
                        .font(.caption2)
                }
                .foregroundColor(Color.secondary.opacity(0.6))
            }
        })
    }
}

// MARK: - Accessibility

extension SmallWidgetView {
    private var accessibilityLabel: String {
        guard let metric = entry.metric else {
            return "No metric configured. Tap to open app."
        }
        
        var label = "\(metric.name) widget."
        
        if let lastValue = metric.lastValue {
            label += " Last logged: \(metric.displayText)"
            if let timeSince = metric.timeSinceLastLog {
                label += " \(timeSince)"
            }
        } else {
            label += " No value logged yet."
        }
        
        if metric.loggedToday {
            label += " Logged today."
        }
        
        label += " Tap to quick log."
        
        return label
    }
    
    private var accessibilityHint: String {
        guard let metric = entry.metric else {
            return "Double tap to open the main app"
        }
        
        switch metric.type {
        case .boolean:
            return "Double tap to toggle \(metric.name)"
        case .numeric:
            return "Double tap to log a new \(metric.name) value"
        case .scale:
            return "Double tap to rate \(metric.name)"
        default:
            return "Double tap to log \(metric.name)"
        }
    }
}

// MARK: - Preview

struct SmallWidget_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // With metric
            SmallWidgetView(entry: QuickLogEntry(
                date: Date(),
                metric: SharedWidgetData.sample.favoriteMetrics.first,
                configuration: QuickLogConfigurationIntent()
            ))
            .previewContext(WidgetPreviewContext(family: .systemSmall))
            .previewDisplayName("With Metric")
            
            // Placeholder
            SmallWidgetView(entry: QuickLogEntry(
                date: Date(),
                configuration: QuickLogConfigurationIntent(),
                isPlaceholder: true
            ))
            .previewContext(WidgetPreviewContext(family: .systemSmall))
            .previewDisplayName("Placeholder")
            
            // No metric
            SmallWidgetView(entry: QuickLogEntry(
                date: Date(),
                configuration: QuickLogConfigurationIntent()
            ))
            .previewContext(WidgetPreviewContext(family: .systemSmall))
            .previewDisplayName("No Metric")
        }
    }
}