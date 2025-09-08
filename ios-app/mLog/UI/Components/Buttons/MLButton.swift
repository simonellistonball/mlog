//
//  MLButton.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Primary button component for the mLog design system
public struct MLButton: View {
    
    // MARK: - Button Style
    
    public enum Style {
        case primary
        case secondary
        case tertiary
        case destructive
        case ghost
        case link
        
        var backgroundColor: Color {
            switch self {
            case .primary:
                return Colors.primary
            case .secondary:
                return Colors.secondary
            case .tertiary:
                return Colors.surfaceSecondary
            case .destructive:
                return Colors.error
            case .ghost, .link:
                return .clear
            }
        }
        
        var foregroundColor: Color {
            switch self {
            case .primary:
                return Colors.onPrimary
            case .secondary:
                return Colors.onSecondary
            case .tertiary:
                return Colors.textPrimary
            case .destructive:
                return Colors.onError
            case .ghost:
                return Colors.textPrimary
            case .link:
                return Colors.primary
            }
        }
        
        var borderColor: Color? {
            switch self {
            case .tertiary:
                return Colors.border
            case .ghost:
                return Colors.border
            default:
                return nil
            }
        }
        
        var pressedBackgroundColor: Color {
            switch self {
            case .primary:
                return Colors.primary.brightness(0.9)
            case .secondary:
                return Colors.secondary.brightness(0.9)
            case .tertiary:
                return Colors.surfaceTertiary
            case .destructive:
                return Colors.error.brightness(0.9)
            case .ghost:
                return Colors.surfaceSecondary
            case .link:
                return Colors.surfaceSecondary
            }
        }
    }
    
    // MARK: - Button Size
    
    public enum Size {
        case small
        case medium
        case large
        
        var height: CGFloat {
            switch self {
            case .small: return 32
            case .medium: return 44  // Standard touch target
            case .large: return 56
            }
        }
        
        var fontSize: Font {
            switch self {
            case .small: return Typography.footnote(.medium)
            case .medium: return Typography.callout(.semibold)
            case .large: return Typography.body(.semibold)
            }
        }
        
        var horizontalPadding: CGFloat {
            switch self {
            case .small: return Spacing.md
            case .medium: return Spacing.lg
            case .large: return Spacing.xl
            }
        }
        
        var cornerRadius: CGFloat {
            switch self {
            case .small: return Spacing.radiusSM
            case .medium: return Spacing.radiusMD
            case .large: return Spacing.radiusLG
            }
        }
    }
    
    // MARK: - Properties
    
    private let title: String
    private let style: Style
    private let size: Size
    private let icon: String?
    private let iconPosition: IconPosition
    private let isLoading: Bool
    private let isDisabled: Bool
    private let action: () -> Void
    
    @State private var isPressed = false
    
    // MARK: - Icon Position
    
    public enum IconPosition {
        case leading
        case trailing
    }
    
    // MARK: - Initialization
    
    public init(
        _ title: String,
        style: Style = .primary,
        size: Size = .medium,
        icon: String? = nil,
        iconPosition: IconPosition = .leading,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.style = style
        self.size = size
        self.icon = icon
        self.iconPosition = iconPosition
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }
    
    // MARK: - Body
    
    public var body: some View {
        Button(action: {
            if !isDisabled && !isLoading {
                action()
            }
        }) {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    loadingView
                } else {
                    buttonContent
                }
            }
            .frame(height: size.height)
            .frame(maxWidth: style == .link ? nil : .infinity)
            .padding(.horizontal, size.horizontalPadding)
            .background(backgroundView)
            .foregroundColor(foregroundColor)
            .clipShape(RoundedRectangle(cornerRadius: size.cornerRadius))
            .overlay(borderOverlay)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.6 : 1.0)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            isPressed = pressing
        }, perform: {})
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityRemoveTraits(isDisabled ? .isButton : [])
    }
    
    // MARK: - Subviews
    
    @ViewBuilder
    private var buttonContent: some View {
        if iconPosition == .leading {
            leadingIconContent
        } else {
            trailingIconContent
        }
    }
    
    @ViewBuilder
    private var leadingIconContent: some View {
        HStack(spacing: Spacing.xs) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(size.fontSize)
            }
            Text(title)
                .font(size.fontSize)
                .lineLimit(1)
        }
    }
    
    @ViewBuilder
    private var trailingIconContent: some View {
        HStack(spacing: Spacing.xs) {
            Text(title)
                .font(size.fontSize)
                .lineLimit(1)
            if let icon = icon {
                Image(systemName: icon)
                    .font(size.fontSize)
            }
        }
    }
    
    private var loadingView: some View {
        HStack(spacing: Spacing.xs) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: foregroundColor))
                .scaleEffect(0.8)
            Text(title)
                .font(size.fontSize)
                .lineLimit(1)
        }
    }
    
    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: size.cornerRadius)
            .fill(isPressed ? style.pressedBackgroundColor : style.backgroundColor)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
    }
    
    @ViewBuilder
    private var borderOverlay: some View {
        if let borderColor = style.borderColor {
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .strokeBorder(borderColor, lineWidth: 1)
        }
    }
    
    private var foregroundColor: Color {
        if isPressed {
            return style.foregroundColor.opacity(0.8)
        }
        return style.foregroundColor
    }
    
    // MARK: - Accessibility
    
    private var accessibilityLabel: String {
        if isLoading {
            return "\(title), Loading"
        }
        return title
    }
    
    private var accessibilityHint: String {
        if isDisabled {
            return "Button is disabled"
        } else if isLoading {
            return "Button is loading"
        } else {
            return "Double tap to activate"
        }
    }
}

// MARK: - Convenience Initializers

public extension MLButton {
    
    /// Primary button with icon
    static func primary(
        _ title: String,
        icon: String? = nil,
        size: Size = .medium,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> MLButton {
        MLButton(
            title,
            style: .primary,
            size: size,
            icon: icon,
            isLoading: isLoading,
            isDisabled: isDisabled,
            action: action
        )
    }
    
    /// Secondary button with icon
    static func secondary(
        _ title: String,
        icon: String? = nil,
        size: Size = .medium,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> MLButton {
        MLButton(
            title,
            style: .secondary,
            size: size,
            icon: icon,
            isLoading: isLoading,
            isDisabled: isDisabled,
            action: action
        )
    }
    
    /// Tertiary button with icon
    static func tertiary(
        _ title: String,
        icon: String? = nil,
        size: Size = .medium,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> MLButton {
        MLButton(
            title,
            style: .tertiary,
            size: size,
            icon: icon,
            isLoading: isLoading,
            isDisabled: isDisabled,
            action: action
        )
    }
    
    /// Destructive button for dangerous actions
    static func destructive(
        _ title: String,
        icon: String? = nil,
        size: Size = .medium,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> MLButton {
        MLButton(
            title,
            style: .destructive,
            size: size,
            icon: icon,
            isLoading: isLoading,
            isDisabled: isDisabled,
            action: action
        )
    }
    
    /// Ghost button with subtle styling
    static func ghost(
        _ title: String,
        icon: String? = nil,
        size: Size = .medium,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> MLButton {
        MLButton(
            title,
            style: .ghost,
            size: size,
            icon: icon,
            isLoading: isLoading,
            isDisabled: isDisabled,
            action: action
        )
    }
    
    /// Link button for text-like actions
    static func link(
        _ title: String,
        icon: String? = nil,
        size: Size = .medium,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) -> MLButton {
        MLButton(
            title,
            style: .link,
            size: size,
            icon: icon,
            isLoading: isLoading,
            isDisabled: isDisabled,
            action: action
        )
    }
}

// MARK: - Preview Support

#if DEBUG
struct MLButton_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: Spacing.md) {
            MLButton.primary("Primary Button") { }
            MLButton.secondary("Secondary Button") { }
            MLButton.tertiary("Tertiary Button") { }
            MLButton.destructive("Delete", icon: "trash") { }
            MLButton.ghost("Cancel") { }
            MLButton.link("Learn More", icon: "arrow.right") { }
            
            HStack(spacing: Spacing.md) {
                MLButton.primary("Small", size: .small) { }
                MLButton.primary("Medium", size: .medium) { }
                MLButton.primary("Large", size: .large) { }
            }
            
            MLButton.primary("Loading", isLoading: true) { }
            MLButton.primary("Disabled", isDisabled: true) { }
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Button Styles")
        .preferredColorScheme(.light)
        
        VStack(spacing: Spacing.md) {
            MLButton.primary("Primary Button") { }
            MLButton.secondary("Secondary Button") { }
            MLButton.tertiary("Tertiary Button") { }
            MLButton.destructive("Delete", icon: "trash") { }
            MLButton.ghost("Cancel") { }
            MLButton.link("Learn More", icon: "arrow.right") { }
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Dark Mode")
        .preferredColorScheme(.dark)
    }
}
#endif