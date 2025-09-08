//
//  MLCard.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Card component for the mLog design system
public struct MLCard<Content: View>: View {
    
    // MARK: - Card Style
    
    public enum Style {
        case elevated
        case outlined
        case filled
        case flat
        
        var backgroundColor: Color {
            switch self {
            case .elevated:
                return Colors.surface
            case .outlined:
                return Colors.surface
            case .filled:
                return Colors.surfaceSecondary
            case .flat:
                return .clear
            }
        }
        
        var borderColor: Color? {
            switch self {
            case .outlined:
                return Colors.border
            default:
                return nil
            }
        }
        
        var elevation: Spacing.Elevation {
            switch self {
            case .elevated:
                return .medium
            default:
                return .none
            }
        }
    }
    
    // MARK: - Card Size
    
    public enum Size {
        case small
        case medium
        case large
        case custom(padding: EdgeInsets)
        
        var padding: EdgeInsets {
            switch self {
            case .small:
                return EdgeInsets(
                    top: Spacing.md,
                    leading: Spacing.md,
                    bottom: Spacing.md,
                    trailing: Spacing.md
                )
            case .medium:
                return EdgeInsets(
                    top: Spacing.lg,
                    leading: Spacing.lg,
                    bottom: Spacing.lg,
                    trailing: Spacing.lg
                )
            case .large:
                return EdgeInsets(
                    top: Spacing.xl,
                    leading: Spacing.xl,
                    bottom: Spacing.xl,
                    trailing: Spacing.xl
                )
            case .custom(let padding):
                return padding
            }
        }
        
        var cornerRadius: CGFloat {
            switch self {
            case .small:
                return Spacing.radiusSM
            case .medium:
                return Spacing.radiusMD
            case .large:
                return Spacing.radiusLG
            case .custom:
                return Spacing.radiusMD
            }
        }
    }
    
    // MARK: - Properties
    
    private let style: Style
    private let size: Size
    private let contentBuilder: () -> Content
    private let onTap: (() -> Void)?
    
    @State private var isPressed = false
    
    // MARK: - Initialization
    
    public init(
        style: Style = .elevated,
        size: Size = .medium,
        onTap: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.style = style
        self.size = size
        self.onTap = onTap
        self.contentBuilder = content
    }
    
    // MARK: - Body
    
    public var body: some View {
        if let onTap = onTap {
            Button(action: onTap) {
                cardContent
            }
            .buttonStyle(PlainButtonStyle())
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
            .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
                isPressed = pressing
            }, perform: {})
            .accessibilityAddTraits(.isButton)
        } else {
            cardContent
        }
    }
    
    // MARK: - Card Content
    
    @ViewBuilder
    private var cardContent: some View {
        contentBuilder()
            .padding(size.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundView)
            .clipShape(RoundedRectangle(cornerRadius: size.cornerRadius))
            .overlay(borderOverlay)
            .shadow(style.elevation)
    }
    
    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: size.cornerRadius)
            .fill(style.backgroundColor)
    }
    
    @ViewBuilder
    private var borderOverlay: some View {
        if let borderColor = style.borderColor {
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .strokeBorder(borderColor, lineWidth: 1)
        }
    }
}

// MARK: - Convenience Initializers
// Note: Use MLCard(style: .elevated), MLCard(style: .outlined), etc.

// MARK: - Specialized Card Components

/// Metric card for displaying metric information
public struct MLMetricCard: View {
    
    private let metric: GuestMetric
    private let latestEntry: GuestEntry?
    private let onTap: (() -> Void)?
    
    public init(
        metric: GuestMetric,
        latestEntry: GuestEntry? = nil,
        onTap: (() -> Void)? = nil
    ) {
        self.metric = metric
        self.latestEntry = latestEntry
        self.onTap = onTap
    }
    
    public var body: some View {
        MLCard(style: .elevated, onTap: onTap) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Image(systemName: metric.displayIcon)
                        .foregroundColor(Colors.color(for: metric.type))
                        .font(Typography.title3(.medium))
                    
                    Spacer()
                    
                    Text(metric.type.displayName)
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.textTertiary)
                }
                
                Text(metric.name)
                    .font(Typography.headline(.semibold))
                    .foregroundColor(Colors.textPrimary)
                    .lineLimit(2)
                
                if let description = metric.description, !description.isEmpty {
                    Text(description)
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .lineLimit(2)
                }
                
                if let entry = latestEntry {
                    HStack {
                        Text("Latest:")
                            .font(Typography.caption2(.medium))
                            .foregroundColor(Colors.textTertiary)
                        
                        Spacer()
                        
                        Text(entry.displayString(using: metric))
                            .font(Typography.caption1(.semibold))
                            .foregroundColor(Colors.textPrimary)
                    }
                    .padding(.top, Spacing.xs)
                }
            }
        }
        .accessibilityLabel("Metric: \(metric.name)")
        .accessibilityValue(latestEntry?.displayString(using: metric) ?? "No entries")
        .accessibilityHint(onTap != nil ? "Double tap to view details" : "")
    }
}

/// Entry card for displaying entry information
public struct MLEntryCard: View {
    
    private let entry: GuestEntry
    private let metric: GuestMetric
    private let onTap: (() -> Void)?
    
    public init(
        entry: GuestEntry,
        metric: GuestMetric,
        onTap: (() -> Void)? = nil
    ) {
        self.entry = entry
        self.metric = metric
        self.onTap = onTap
    }
    
    public var body: some View {
        MLCard(style: .outlined, size: .small, onTap: onTap) {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(metric.name)
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textPrimary)
                        .lineLimit(1)
                    
                    Text(entry.timeDescription)
                        .font(Typography.caption2(.regular))
                        .foregroundColor(Colors.textTertiary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: Spacing.xs) {
                    Text(entry.displayString(using: metric))
                        .font(Typography.callout(.semibold))
                        .foregroundColor(Colors.color(for: metric.type))
                        .lineLimit(1)
                    
                    if entry.hasNotes {
                        Image(systemName: "note.text")
                            .font(Typography.caption2())
                            .foregroundColor(Colors.textTertiary)
                    }
                }
            }
        }
        .accessibilityLabel("Entry for \(metric.name)")
        .accessibilityValue(entry.displayString(using: metric))
        .accessibilityHint(onTap != nil ? "Double tap to edit" : "")
    }
}

// MARK: - Preview Support

#if DEBUG
struct MLCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                MLCard(style: .elevated) {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Elevated Card")
                            .font(Typography.headline(.semibold))
                        Text("This is an elevated card with shadow and rounded corners.")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                
                MLCard(style: .outlined) {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Outlined Card")
                            .font(Typography.headline(.semibold))
                        Text("This is an outlined card with border.")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                
                MLCard(style: .filled) {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Filled Card")
                            .font(Typography.headline(.semibold))
                        Text("This is a filled card with background color.")
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                }
                
                MLCard(style: .elevated, onTap: {}) {
                    HStack {
                        Text("Tappable Card")
                            .font(Typography.headline(.semibold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundColor(Colors.textTertiary)
                    }
                }
                
                // Size variations
                HStack(spacing: Spacing.md) {
                    MLCard(style: .elevated, size: .small) {
                        Text("Small")
                            .font(Typography.caption1(.medium))
                    }
                    MLCard(style: .elevated, size: .medium) {
                        Text("Medium")
                            .font(Typography.callout(.medium))
                    }
                    MLCard(style: .elevated, size: .large) {
                        Text("Large")
                            .font(Typography.body(.medium))
                    }
                }
                
                // Metric card example
                MLMetricCard(
                    metric: GuestMetric(
                        name: "Mood",
                        description: "How are you feeling today?",
                        type: .scale
                    ),
                    latestEntry: GuestEntry(
                        metricId: "mood-id",
                        value: .scale(8),
                        sessionId: "session-id"
                    )
                )
            }
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Card Components")
    }
}
#endif