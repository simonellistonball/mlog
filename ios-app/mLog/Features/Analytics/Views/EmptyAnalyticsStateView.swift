//
//  EmptyAnalyticsStateView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for displaying empty state when no analytics data is available
public struct EmptyAnalyticsStateView: View {
    
    // MARK: - Properties
    
    /// Icon name (SF Symbol) to display
    let icon: String
    
    /// Main title text
    let title: String
    
    /// Descriptive message
    let message: String
    
    /// Optional action button title
    let actionTitle: String?
    
    /// Optional action to perform when button is tapped
    let action: (() -> Void)?
    
    /// Color theme for the empty state
    let colorTheme: EmptyStateColorTheme
    
    /// Size variant
    let size: EmptyStateSize
    
    /// Whether to show animated elements
    let animated: Bool
    
    // MARK: - Animation State
    
    @State private var isAnimating = false
    @State private var pulseScale: CGFloat = 1.0
    
    // MARK: - Initialization
    
    public init(
        icon: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        colorTheme: EmptyStateColorTheme = .default,
        size: EmptyStateSize = .medium,
        animated: Bool = true
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
        self.colorTheme = colorTheme
        self.size = size
        self.animated = animated
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(spacing: size.contentSpacing) {
            // Icon
            iconView
            
            // Text Content
            textContent
            
            // Action Button
            if let actionTitle = actionTitle, let action = action {
                actionButton(title: actionTitle, action: action)
            }
        }
        .frame(maxWidth: size.maxWidth)
        .padding(size.padding)
        .multilineTextAlignment(.center)
        .onAppear {
            startAnimations()
        }
    }
    
    // MARK: - Icon View
    
    @ViewBuilder
    private var iconView: some View {
        ZStack {
            // Background circle
            Circle()
                .fill(colorTheme.backgroundColor)
                .frame(width: size.iconBackgroundSize, height: size.iconBackgroundSize)
                .scaleEffect(animated ? pulseScale : 1.0)
                .animation(
                    animated ? Animation.easeInOut(duration: 2.0).repeatForever(autoreverses: true) : nil,
                    value: pulseScale
                )
            
            // Icon
            Image(systemName: icon)
                .font(size.iconFont)
                .foregroundColor(colorTheme.iconColor)
                .scaleEffect(animated && isAnimating ? 1.1 : 1.0)
                .animation(
                    animated ? Animation.easeInOut(duration: 1.5).repeatForever(autoreverses: true) : nil,
                    value: isAnimating
                )
        }
    }
    
    // MARK: - Text Content
    
    @ViewBuilder
    private var textContent: some View {
        VStack(spacing: size.textSpacing) {
            Text(title)
                .font(size.titleFont)
                .fontWeight(.semibold)
                .foregroundColor(colorTheme.titleColor)
                .multilineTextAlignment(.center)
            
            Text(message)
                .font(size.messageFont)
                .foregroundColor(colorTheme.messageColor)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
        }
    }
    
    // MARK: - Action Button
    
    @ViewBuilder
    private func actionButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(size.buttonFont)
                .fontWeight(.medium)
                .foregroundColor(colorTheme.buttonTextColor)
                .padding(.horizontal, size.buttonPadding.horizontal)
                .padding(.vertical, size.buttonPadding.vertical)
                .background(
                    RoundedRectangle(cornerRadius: size.buttonCornerRadius)
                        .fill(colorTheme.buttonBackgroundColor)
                )
        }
        .buttonStyle(ScaleButtonStyle())
    }
    
    // MARK: - Animation Methods
    
    private func startAnimations() {
        guard animated else { return }
        
        // Icon animation
        withAnimation(.easeInOut(duration: 1.0).delay(0.3)) {
            isAnimating = true
        }
        
        // Pulse animation
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
            pulseScale = 1.05
        }
    }
}

// MARK: - Empty State Size

/// Size variants for empty states
public enum EmptyStateSize {
    case small
    case medium
    case large
    
    var maxWidth: CGFloat {
        switch self {
        case .small: return 200
        case .medium: return 280
        case .large: return 320
        }
    }
    
    var padding: CGFloat {
        switch self {
        case .small: return 16
        case .medium: return 24
        case .large: return 32
        }
    }
    
    var contentSpacing: CGFloat {
        switch self {
        case .small: return 12
        case .medium: return 16
        case .large: return 20
        }
    }
    
    var textSpacing: CGFloat {
        switch self {
        case .small: return 4
        case .medium: return 6
        case .large: return 8
        }
    }
    
    var iconBackgroundSize: CGFloat {
        switch self {
        case .small: return 60
        case .medium: return 80
        case .large: return 100
        }
    }
    
    var iconFont: Font {
        switch self {
        case .small: return .title2
        case .medium: return .largeTitle
        case .large: return .system(size: 36)
        }
    }
    
    var titleFont: Font {
        switch self {
        case .small: return .subheadline
        case .medium: return .headline
        case .large: return .title2
        }
    }
    
    var messageFont: Font {
        switch self {
        case .small: return .caption
        case .medium: return .subheadline
        case .large: return .callout
        }
    }
    
    var buttonFont: Font {
        switch self {
        case .small: return .caption
        case .medium: return .subheadline
        case .large: return .callout
        }
    }
    
    var buttonPadding: (horizontal: CGFloat, vertical: CGFloat) {
        switch self {
        case .small: return (12, 6)
        case .medium: return (16, 8)
        case .large: return (20, 10)
        }
    }
    
    var buttonCornerRadius: CGFloat {
        switch self {
        case .small: return 6
        case .medium: return 8
        case .large: return 10
        }
    }
}

// MARK: - Empty State Color Theme

/// Color theme for empty states
public struct EmptyStateColorTheme {
    let iconColor: Color
    let backgroundColor: Color
    let titleColor: Color
    let messageColor: Color
    let buttonTextColor: Color
    let buttonBackgroundColor: Color
    
    public init(
        icon: Color,
        background: Color,
        title: Color,
        message: Color,
        buttonText: Color,
        buttonBackground: Color
    ) {
        self.iconColor = icon
        self.backgroundColor = background
        self.titleColor = title
        self.messageColor = message
        self.buttonTextColor = buttonText
        self.buttonBackgroundColor = buttonBackground
    }
    
    // Predefined themes
    public static let `default` = EmptyStateColorTheme(
        icon: .secondary,
        background: Color.secondary.opacity(0.1),
        title: .primary,
        message: .secondary,
        buttonText: .white,
        buttonBackground: .blue
    )
    
    public static let blue = EmptyStateColorTheme(
        icon: .blue,
        background: Color.blue.opacity(0.1),
        title: .primary,
        message: .secondary,
        buttonText: .white,
        buttonBackground: .blue
    )
    
    public static let green = EmptyStateColorTheme(
        icon: .green,
        background: Color.green.opacity(0.1),
        title: .primary,
        message: .secondary,
        buttonText: .white,
        buttonBackground: .green
    )
    
    public static let orange = EmptyStateColorTheme(
        icon: .orange,
        background: Color.orange.opacity(0.1),
        title: .primary,
        message: .secondary,
        buttonText: .white,
        buttonBackground: .orange
    )
    
    public static let neutral = EmptyStateColorTheme(
        icon: .secondary,
        background: Color.secondary.opacity(0.05),
        title: .primary,
        message: .secondary,
        buttonText: .primary,
        buttonBackground: Color.secondary.opacity(0.2)
    )
}

// MARK: - Scale Button Style

/// Button style with scale animation
private struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Convenience Initializers

extension EmptyAnalyticsStateView {
    
    /// Create an empty state for no data
    public static func noData(
        title: String = "No Data Available",
        message: String = "Start logging entries to see analytics",
        actionTitle: String? = "Start Logging",
        action: (() -> Void)? = nil
    ) -> EmptyAnalyticsStateView {
        EmptyAnalyticsStateView(
            icon: "chart.bar.doc.horizontal",
            title: title,
            message: message,
            actionTitle: actionTitle,
            action: action,
            colorTheme: .default
        )
    }
    
    /// Create an empty state for no metrics
    public static func noMetrics(
        title: String = "No Metrics Found",
        message: String = "Create metrics to start tracking your data",
        actionTitle: String? = "Create Metric",
        action: (() -> Void)? = nil
    ) -> EmptyAnalyticsStateView {
        EmptyAnalyticsStateView(
            icon: "plus.circle",
            title: title,
            message: message,
            actionTitle: actionTitle,
            action: action,
            colorTheme: .blue
        )
    }
    
    /// Create an empty state for no entries
    public static func noEntries(
        title: String = "No Entries Yet",
        message: String = "Log your first entry to begin tracking",
        actionTitle: String? = "Log Entry",
        action: (() -> Void)? = nil
    ) -> EmptyAnalyticsStateView {
        EmptyAnalyticsStateView(
            icon: "plus.square",
            title: title,
            message: message,
            actionTitle: actionTitle,
            action: action,
            colorTheme: .green
        )
    }
    
    /// Create an empty state for no charts
    public static func noCharts(
        title: String = "No Chart Data",
        message: String = "Need more data points to generate meaningful charts",
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) -> EmptyAnalyticsStateView {
        EmptyAnalyticsStateView(
            icon: "chart.xyaxis.line",
            title: title,
            message: message,
            actionTitle: actionTitle,
            action: action,
            colorTheme: .orange
        )
    }
    
    /// Create an empty state for filtered results
    public static func noResults(
        title: String = "No Results Found",
        message: String = "Try adjusting your filters or date range",
        actionTitle: String? = "Clear Filters",
        action: (() -> Void)? = nil
    ) -> EmptyAnalyticsStateView {
        EmptyAnalyticsStateView(
            icon: "magnifyingglass",
            title: title,
            message: message,
            actionTitle: actionTitle,
            action: action,
            colorTheme: .neutral
        )
    }
    
    /// Create an empty state for loading/processing
    public static func processing(
        title: String = "Processing Data",
        message: String = "Analyzing your entries and generating insights"
    ) -> EmptyAnalyticsStateView {
        EmptyAnalyticsStateView(
            icon: "gearshape.2",
            title: title,
            message: message,
            colorTheme: .blue,
            animated: true
        )
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        VStack(spacing: 40) {
            EmptyAnalyticsStateView.noData()
            
            EmptyAnalyticsStateView.noMetrics(
                actionTitle: "Create Metric"
            ) {
                print("Create metric tapped")
            }
            
            EmptyAnalyticsStateView.noEntries(
                actionTitle: "Log Entry"
            ) {
                print("Log entry tapped")
            }
            
            EmptyAnalyticsStateView.noCharts()
            
            EmptyAnalyticsStateView(
                icon: "heart.fill",
                title: "Custom Empty State",
                message: "This is a custom empty state with different styling",
                actionTitle: "Take Action",
                action: { print("Custom action") },
                colorTheme: .green,
                size: .large
            )
        }
        .padding()
    }
}