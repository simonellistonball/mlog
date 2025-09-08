//
//  StatisticCardView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// SwiftUI view component for displaying statistics in card format
public struct StatisticCardView: View {
    
    // MARK: - Properties
    
    /// Main statistic value
    let value: String
    
    /// Title/label for the statistic
    let title: String
    
    /// Optional subtitle for additional context
    let subtitle: String?
    
    /// Icon name (SF Symbol)
    let iconName: String?
    
    /// Color theme for the card
    let colorTheme: StatisticColorTheme
    
    /// Card size variant
    let size: CardSize
    
    /// Whether to show trend indicator
    let showTrend: Bool
    
    /// Trend direction and value
    let trendInfo: TrendInfo?
    
    /// Whether the card should be interactive
    let isInteractive: Bool
    
    /// Action to perform when tapped
    let onTap: (() -> Void)?
    
    // MARK: - Private State
    
    @State private var isPressed = false
    
    // MARK: - Initialization
    
    public init(
        value: String,
        title: String,
        subtitle: String? = nil,
        iconName: String? = nil,
        colorTheme: StatisticColorTheme = .blue,
        size: CardSize = .medium,
        showTrend: Bool = false,
        trendInfo: TrendInfo? = nil,
        isInteractive: Bool = false,
        onTap: (() -> Void)? = nil
    ) {
        self.value = value
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.colorTheme = colorTheme
        self.size = size
        self.showTrend = showTrend
        self.trendInfo = trendInfo
        self.isInteractive = isInteractive || onTap != nil
        self.onTap = onTap
    }
    
    // MARK: - Body
    
    public var body: some View {
        cardContent
            .frame(
                minWidth: size.minWidth,
                maxWidth: size.maxWidth,
                minHeight: size.minHeight
            )
            .background(cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: size.cornerRadius))
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowOffset)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
            .onTapGesture {
                if isInteractive {
                    onTap?()
                }
            }
            .onLongPressGesture(minimumDuration: 0) { pressing in
                if isInteractive {
                    isPressed = pressing
                }
            } perform: {}
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint(isInteractive ? "Double-tap for more details" : "")
    }
    
    // MARK: - Card Content
    
    @ViewBuilder
    private var cardContent: some View {
        VStack(alignment: .leading, spacing: size.contentSpacing) {
            // Header with icon and trend
            headerView
            
            // Main value
            valueView
            
            // Title and subtitle
            titleView
        }
        .padding(size.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Header View
    
    @ViewBuilder
    private var headerView: some View {
        HStack(alignment: .top) {
            // Icon
            if let iconName = iconName {
                Image(systemName: iconName)
                    .font(size.iconFont)
                    .foregroundColor(colorTheme.iconColor)
                    .frame(width: size.iconSize, height: size.iconSize)
            }
            
            Spacer()
            
            // Trend indicator
            if showTrend, let trend = trendInfo {
                trendIndicator(trend)
            }
        }
    }
    
    // MARK: - Value View
    
    @ViewBuilder
    private var valueView: some View {
        Text(value)
            .font(size.valueFont)
            .fontWeight(.bold)
            .foregroundColor(colorTheme.primaryColor)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
    
    // MARK: - Title View
    
    @ViewBuilder
    private var titleView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(size.titleFont)
                .fontWeight(.medium)
                .foregroundColor(colorTheme.textColor)
                .lineLimit(2)
            
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(size.subtitleFont)
                    .foregroundColor(colorTheme.subtitleColor)
                    .lineLimit(2)
            }
        }
    }
    
    // MARK: - Trend Indicator
    
    @ViewBuilder
    private func trendIndicator(_ trend: TrendInfo) -> some View {
        HStack(spacing: 4) {
            Image(systemName: trend.direction.iconName)
                .font(.caption2)
                .foregroundColor(trend.direction.swiftUIColor)
            
            Text(trend.displayValue)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(trend.direction.swiftUIColor)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(trend.direction.swiftUIColor.opacity(0.1))
        )
    }
    
    // MARK: - Card Background
    
    @ViewBuilder
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: size.cornerRadius)
            .fill(colorTheme.backgroundColor)
            .overlay(
                RoundedRectangle(cornerRadius: size.cornerRadius)
                    .strokeBorder(colorTheme.borderColor, lineWidth: colorTheme.borderWidth)
            )
    }
    
    // MARK: - Visual Properties
    
    private var shadowColor: Color {
        if isInteractive && isPressed {
            return colorTheme.shadowColor.opacity(0.1)
        } else {
            return colorTheme.shadowColor.opacity(0.2)
        }
    }
    
    private var shadowRadius: CGFloat {
        if isInteractive && isPressed {
            return 2
        } else {
            return size.shadowRadius
        }
    }
    
    private var shadowOffset: CGFloat {
        if isInteractive && isPressed {
            return 1
        } else {
            return size.shadowOffset
        }
    }
    
    // MARK: - Accessibility
    
    private var accessibilityLabel: String {
        var label = "\(title): \(value)"
        
        if let subtitle = subtitle {
            label += ". \(subtitle)"
        }
        
        if showTrend, let trend = trendInfo {
            label += ". Trend: \(trend.direction.displayName) by \(trend.displayValue)"
        }
        
        return label
    }
}

// MARK: - Card Size

/// Size variants for statistic cards
public enum CardSize {
    case small
    case medium
    case large
    
    var minWidth: CGFloat {
        switch self {
        case .small: return 100
        case .medium: return 140
        case .large: return 180
        }
    }
    
    var maxWidth: CGFloat {
        switch self {
        case .small: return 140
        case .medium: return 200
        case .large: return .infinity
        }
    }
    
    var minHeight: CGFloat {
        switch self {
        case .small: return 80
        case .medium: return 100
        case .large: return 120
        }
    }
    
    var padding: CGFloat {
        switch self {
        case .small: return 12
        case .medium: return 16
        case .large: return 20
        }
    }
    
    var cornerRadius: CGFloat {
        switch self {
        case .small: return 8
        case .medium: return 12
        case .large: return 16
        }
    }
    
    var contentSpacing: CGFloat {
        switch self {
        case .small: return 6
        case .medium: return 8
        case .large: return 10
        }
    }
    
    var valueFont: Font {
        switch self {
        case .small: return .title3
        case .medium: return .title2
        case .large: return .title
        }
    }
    
    var titleFont: Font {
        switch self {
        case .small: return .caption
        case .medium: return .subheadline
        case .large: return .callout
        }
    }
    
    var subtitleFont: Font {
        switch self {
        case .small: return .caption2
        case .medium: return .caption
        case .large: return .caption
        }
    }
    
    var iconFont: Font {
        switch self {
        case .small: return .callout
        case .medium: return .title3
        case .large: return .title2
        }
    }
    
    var iconSize: CGFloat {
        switch self {
        case .small: return 16
        case .medium: return 20
        case .large: return 24
        }
    }
    
    var shadowRadius: CGFloat {
        switch self {
        case .small: return 2
        case .medium: return 4
        case .large: return 6
        }
    }
    
    var shadowOffset: CGFloat {
        switch self {
        case .small: return 1
        case .medium: return 2
        case .large: return 3
        }
    }
}

// MARK: - Color Theme

/// Color theme for statistic cards
public struct StatisticColorTheme {
    let primaryColor: Color
    let textColor: Color
    let subtitleColor: Color
    let iconColor: Color
    let backgroundColor: Color
    let borderColor: Color
    let borderWidth: CGFloat
    let shadowColor: Color
    
    public init(
        primary: Color,
        text: Color = .primary,
        subtitle: Color = .secondary,
        icon: Color? = nil,
        background: Color = .clear,
        border: Color = Color.secondary.opacity(0.2),
        borderWidth: CGFloat = 1,
        shadow: Color = .black
    ) {
        self.primaryColor = primary
        self.textColor = text
        self.subtitleColor = subtitle
        self.iconColor = icon ?? primary
        self.backgroundColor = background
        self.borderColor = border
        self.borderWidth = borderWidth
        self.shadowColor = shadow
    }
    
    // Predefined themes
    public static let blue = StatisticColorTheme(
        primary: .blue,
        background: Color.blue.opacity(0.05),
        border: Color.blue.opacity(0.2)
    )
    
    public static let green = StatisticColorTheme(
        primary: .green,
        background: Color.green.opacity(0.05),
        border: Color.green.opacity(0.2)
    )
    
    public static let orange = StatisticColorTheme(
        primary: .orange,
        background: Color.orange.opacity(0.05),
        border: Color.orange.opacity(0.2)
    )
    
    public static let red = StatisticColorTheme(
        primary: .red,
        background: Color.red.opacity(0.05),
        border: Color.red.opacity(0.2)
    )
    
    public static let purple = StatisticColorTheme(
        primary: .purple,
        background: Color.purple.opacity(0.05),
        border: Color.purple.opacity(0.2)
    )
    
    public static let neutral = StatisticColorTheme(
        primary: .primary,
        background: Color.secondary.opacity(0.05),
        border: Color.secondary.opacity(0.2)
    )
    
    public static let minimal = StatisticColorTheme(
        primary: .primary,
        background: .clear,
        border: Color.secondary.opacity(0.1),
        borderWidth: 0.5
    )
}

// MARK: - Trend Info

/// Information about trend direction and change
public struct TrendInfo {
    let direction: TrendDirection
    let value: Double
    let displayValue: String
    
    public init(direction: TrendDirection, value: Double, displayValue: String? = nil) {
        self.direction = direction
        self.value = value
        self.displayValue = displayValue ?? String(format: "%.1f%%", abs(value))
    }
    
    public init(direction: TrendDirection, percentageChange: Double) {
        self.direction = direction
        self.value = percentageChange
        self.displayValue = String(format: "%.1f%%", abs(percentageChange))
    }
}

// MARK: - Trend Direction Extensions

extension TrendDirection {
    var swiftUIColor: Color {
        switch self {
        case .increasing:
            return .green
        case .decreasing:
            return .red
        case .stable:
            return .blue
        case .insufficient_data:
            return .gray
        }
    }
}

// MARK: - Convenience Initializers

extension StatisticCardView {
    /// Create a card for displaying entry count
    public static func entryCount(
        _ count: Int,
        period: String = "entries",
        colorTheme: StatisticColorTheme = .blue,
        onTap: (() -> Void)? = nil
    ) -> StatisticCardView {
        StatisticCardView(
            value: "\(count)",
            title: "Total Entries",
            subtitle: period,
            iconName: "list.bullet",
            colorTheme: colorTheme,
            isInteractive: onTap != nil,
            onTap: onTap
        )
    }
    
    /// Create a card for displaying streak information
    public static func streak(
        _ days: Int,
        isActive: Bool = true,
        colorTheme: StatisticColorTheme = .green,
        onTap: (() -> Void)? = nil
    ) -> StatisticCardView {
        let subtitle = isActive ? "Current streak" : "Longest streak"
        let displayValue = days == 0 ? "No streak" : days == 1 ? "1 day" : "\(days) days"
        
        return StatisticCardView(
            value: displayValue,
            title: "Streak",
            subtitle: subtitle,
            iconName: isActive ? "flame.fill" : "flame",
            colorTheme: days > 0 ? colorTheme : .neutral,
            onTap: onTap
        )
    }
    
    /// Create a card for displaying average values
    public static func average(
        _ value: Double,
        title: String = "Average",
        unit: String = "",
        colorTheme: StatisticColorTheme = .orange,
        onTap: (() -> Void)? = nil
    ) -> StatisticCardView {
        let displayValue = unit.isEmpty ? 
            String(format: "%.1f", value) : 
            "\(String(format: "%.1f", value)) \(unit)"
        
        return StatisticCardView(
            value: displayValue,
            title: title,
            iconName: "chart.line.uptrend.xyaxis",
            colorTheme: colorTheme,
            onTap: onTap
        )
    }
    
    /// Create a card for displaying metric with trend
    public static func metricWithTrend(
        value: String,
        title: String,
        trend: TrendInfo,
        iconName: String? = nil,
        colorTheme: StatisticColorTheme = .blue,
        onTap: (() -> Void)? = nil
    ) -> StatisticCardView {
        StatisticCardView(
            value: value,
            title: title,
            iconName: iconName,
            colorTheme: colorTheme,
            showTrend: true,
            trendInfo: trend,
            onTap: onTap
        )
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 16) {
            StatisticCardView.entryCount(
                42,
                period: "this week",
                colorTheme: .blue
            )
            
            StatisticCardView.streak(
                7,
                isActive: true,
                colorTheme: .green
            )
            
            StatisticCardView.average(
                6.8,
                title: "Avg Mood",
                unit: "/10",
                colorTheme: .orange
            )
            
            StatisticCardView.metricWithTrend(
                value: "8.2",
                title: "Energy Level",
                trend: TrendInfo(direction: .increasing, percentageChange: 15.3),
                iconName: "bolt.fill",
                colorTheme: .purple
            )
            
            StatisticCardView(
                value: "3",
                title: "Active Metrics",
                subtitle: "tracking daily",
                iconName: "chart.bar",
                colorTheme: .minimal,
                size: .small
            )
            
            StatisticCardView(
                value: "N/A",
                title: "No Data",
                subtitle: "insufficient entries",
                iconName: "questionmark.circle",
                colorTheme: .neutral
            )
        }
        .padding()
    }
}