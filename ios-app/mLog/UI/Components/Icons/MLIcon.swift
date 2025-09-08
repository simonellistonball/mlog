//
//  MLIcon.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Icon component for the mLog design system
public struct MLIcon: View {
    
    // MARK: - Icon Style
    
    public enum Style {
        case filled
        case outlined
        case rounded
        case circle
        case square
        
        var background: Color? {
            switch self {
            case .filled, .circle, .square:
                return Colors.primary
            default:
                return nil
            }
        }
        
        var foregroundColor: Color {
            switch self {
            case .filled, .circle, .square:
                return Colors.onPrimary
            default:
                return Colors.textPrimary
            }
        }
        
        var cornerRadius: CGFloat {
            switch self {
            case .square:
                return Spacing.radiusSM
            case .rounded:
                return Spacing.radiusMD
            case .circle:
                return Spacing.radiusCircular
            default:
                return 0
            }
        }
    }
    
    // MARK: - Icon Size
    
    public enum Size {
        case tiny       // 12pt
        case small      // 16pt
        case medium     // 20pt
        case large      // 24pt
        case xlarge     // 32pt
        case xxlarge    // 40pt
        case custom(CGFloat)
        
        var points: CGFloat {
            switch self {
            case .tiny: return 12
            case .small: return 16
            case .medium: return 20
            case .large: return 24
            case .xlarge: return 32
            case .xxlarge: return 40
            case .custom(let size): return size
            }
        }
        
        var containerSize: CGFloat {
            switch self {
            case .tiny: return 20
            case .small: return 24
            case .medium: return 32
            case .large: return 40
            case .xlarge: return 48
            case .xxlarge: return 56
            case .custom(let size): return size + 8
            }
        }
    }
    
    // MARK: - Properties
    
    private let name: String
    private let style: Style
    private let size: Size
    private let color: Color?
    private let backgroundColor: Color?
    private let accessibilityLabel: String?
    
    // MARK: - Initialization
    
    public init(
        _ name: String,
        style: Style = .outlined,
        size: Size = .medium,
        color: Color? = nil,
        backgroundColor: Color? = nil,
        accessibilityLabel: String? = nil
    ) {
        self.name = name
        self.style = style
        self.size = size
        self.color = color
        self.backgroundColor = backgroundColor
        self.accessibilityLabel = accessibilityLabel
    }
    
    // MARK: - Body
    
    public var body: some View {
        Image(systemName: name)
            .font(.system(size: size.points, weight: .medium))
            .foregroundColor(effectiveColor)
            .frame(width: containerWidth, height: containerHeight)
            .background(effectiveBackgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: style.cornerRadius))
            .accessibilityLabel(effectiveAccessibilityLabel)
    }
    
    // MARK: - Computed Properties
    
    private var effectiveColor: Color {
        if let color = color {
            return color
        }
        return style.foregroundColor
    }
    
    private var effectiveBackgroundColor: Color {
        if let backgroundColor = backgroundColor {
            return backgroundColor
        }
        return style.background ?? .clear
    }
    
    private var containerWidth: CGFloat {
        switch style {
        case .filled, .circle, .square, .rounded:
            return size.containerSize
        default:
            return size.points
        }
    }
    
    private var containerHeight: CGFloat {
        switch style {
        case .filled, .circle, .square, .rounded:
            return size.containerSize
        default:
            return size.points
        }
    }
    
    private var effectiveAccessibilityLabel: String {
        if let accessibilityLabel = accessibilityLabel {
            return accessibilityLabel
        }
        return name.replacingOccurrences(of: ".", with: " ")
    }
}

// MARK: - Predefined Icons

public extension MLIcon {
    
    // MARK: - Navigation Icons
    
    static func back(
        size: Size = .medium,
        color: Color = Colors.textPrimary
    ) -> MLIcon {
        MLIcon(
            "chevron.left",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Back"
        )
    }
    
    static func close(
        size: Size = .medium,
        color: Color = Colors.textPrimary
    ) -> MLIcon {
        MLIcon(
            "xmark",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Close"
        )
    }
    
    static func menu(
        size: Size = .medium,
        color: Color = Colors.textPrimary
    ) -> MLIcon {
        MLIcon(
            "line.3.horizontal",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Menu"
        )
    }
    
    static func more(
        size: Size = .medium,
        color: Color = Colors.textPrimary
    ) -> MLIcon {
        MLIcon(
            "ellipsis",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "More options"
        )
    }
    
    // MARK: - Action Icons
    
    static func add(
        style: Style = .circle,
        size: Size = .medium,
        color: Color = Colors.onPrimary,
        backgroundColor: Color = Colors.primary
    ) -> MLIcon {
        MLIcon(
            "plus",
            style: style,
            size: size,
            color: color,
            backgroundColor: backgroundColor,
            accessibilityLabel: "Add"
        )
    }
    
    static func edit(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "pencil",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Edit"
        )
    }
    
    static func delete(
        size: Size = .medium,
        color: Color = Colors.error
    ) -> MLIcon {
        MLIcon(
            "trash",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Delete"
        )
    }
    
    static func share(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "square.and.arrow.up",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Share"
        )
    }
    
    // MARK: - Status Icons
    
    static func success(
        style: Style = .circle,
        size: Size = .medium,
        color: Color = Colors.onSuccess,
        backgroundColor: Color = Colors.success
    ) -> MLIcon {
        MLIcon(
            "checkmark",
            style: style,
            size: size,
            color: color,
            backgroundColor: backgroundColor,
            accessibilityLabel: "Success"
        )
    }
    
    static func warning(
        style: Style = .circle,
        size: Size = .medium,
        color: Color = Colors.onWarning,
        backgroundColor: Color = Colors.warning
    ) -> MLIcon {
        MLIcon(
            "exclamationmark",
            style: style,
            size: size,
            color: color,
            backgroundColor: backgroundColor,
            accessibilityLabel: "Warning"
        )
    }
    
    static func error(
        style: Style = .circle,
        size: Size = .medium,
        color: Color = Colors.onError,
        backgroundColor: Color = Colors.error
    ) -> MLIcon {
        MLIcon(
            "xmark",
            style: style,
            size: size,
            color: color,
            backgroundColor: backgroundColor,
            accessibilityLabel: "Error"
        )
    }
    
    static func info(
        style: Style = .circle,
        size: Size = .medium,
        color: Color = Colors.onInfo,
        backgroundColor: Color = Colors.info
    ) -> MLIcon {
        MLIcon(
            "info",
            style: style,
            size: size,
            color: color,
            backgroundColor: backgroundColor,
            accessibilityLabel: "Information"
        )
    }
    
    // MARK: - Metric Type Icons
    
    static func metricIcon(
        for type: MetricType,
        style: Style = .circle,
        size: Size = .medium
    ) -> MLIcon {
        let (iconName, color) = iconInfo(for: type)
        return MLIcon(
            iconName,
            style: style,
            size: size,
            color: Colors.onPrimary,
            backgroundColor: color,
            accessibilityLabel: type.displayName
        )
    }
    
    private static func iconInfo(for type: MetricType) -> (String, Color) {
        switch type {
        case .numeric:
            return ("number.circle.fill", Colors.metricNumeric)
        case .scale:
            return ("slider.horizontal.3", Colors.metricScale)
        case .boolean:
            return ("checkmark.circle.fill", Colors.metricBoolean)
        case .text:
            return ("text.alignleft", Colors.metricText)
        case .duration:
            return ("stopwatch.fill", Colors.metricDuration)
        case .photo:
            return ("camera.fill", Colors.metricPhoto)
        }
    }
    
    // MARK: - Common UI Icons
    
    static func search(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "magnifyingglass",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Search"
        )
    }
    
    static func filter(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "line.3.horizontal.decrease.circle",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Filter"
        )
    }
    
    static func sort(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "arrow.up.arrow.down",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Sort"
        )
    }
    
    static func settings(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "gearshape",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Settings"
        )
    }
    
    static func profile(
        size: Size = .medium,
        color: Color = Colors.textSecondary
    ) -> MLIcon {
        MLIcon(
            "person.circle",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Profile"
        )
    }
    
    // MARK: - Chevron Icons
    
    static func chevronRight(
        size: Size = .small,
        color: Color = Colors.textTertiary
    ) -> MLIcon {
        MLIcon(
            "chevron.right",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Next"
        )
    }
    
    static func chevronDown(
        size: Size = .small,
        color: Color = Colors.textTertiary
    ) -> MLIcon {
        MLIcon(
            "chevron.down",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Expand"
        )
    }
    
    static func chevronUp(
        size: Size = .small,
        color: Color = Colors.textTertiary
    ) -> MLIcon {
        MLIcon(
            "chevron.up",
            style: .outlined,
            size: size,
            color: color,
            accessibilityLabel: "Collapse"
        )
    }
}

// MARK: - Icon Button Component

public struct MLIconButton: View {
    
    private let icon: MLIcon
    private let action: () -> Void
    private let isDisabled: Bool
    
    @State private var isPressed = false
    
    public init(
        icon: MLIcon,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.isDisabled = isDisabled
        self.action = action
    }
    
    public var body: some View {
        Button(action: {
            if !isDisabled {
                action()
            }
        }) {
            icon
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.6 : 1.0)
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .animation(.easeInOut(duration: 0.1), value: isPressed)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
            if !isDisabled {
                isPressed = pressing
            }
        }, perform: {})
        .accessibilityAddTraits(.isButton)
        .accessibilityRemoveTraits(isDisabled ? .isButton : [])
    }
}

// MARK: - Preview Support

#if DEBUG
struct MLIcon_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: Spacing.xl) {
            // Icon styles
            HStack(spacing: Spacing.lg) {
                MLIcon("heart", style: .outlined)
                MLIcon("heart", style: .filled)
                MLIcon("heart", style: .circle)
                MLIcon("heart", style: .square)
                MLIcon("heart", style: .rounded)
            }
            
            // Icon sizes
            HStack(spacing: Spacing.md) {
                MLIcon.add(size: .tiny)
                MLIcon.add(size: .small)
                MLIcon.add(size: .medium)
                MLIcon.add(size: .large)
                MLIcon.add(size: .xlarge)
            }
            
            // Navigation icons
            HStack(spacing: Spacing.lg) {
                MLIcon.back()
                MLIcon.close()
                MLIcon.menu()
                MLIcon.more()
            }
            
            // Status icons
            HStack(spacing: Spacing.lg) {
                MLIcon.success()
                MLIcon.warning()
                MLIcon.error()
                MLIcon.info()
            }
            
            // Metric type icons
            HStack(spacing: Spacing.md) {
                MLIcon.metricIcon(for: .numeric, size: .small)
                MLIcon.metricIcon(for: .scale, size: .small)
                MLIcon.metricIcon(for: .boolean, size: .small)
                MLIcon.metricIcon(for: .text, size: .small)
                MLIcon.metricIcon(for: .duration, size: .small)
                MLIcon.metricIcon(for: .photo, size: .small)
            }
            
            // Icon buttons
            HStack(spacing: Spacing.lg) {
                MLIconButton(icon: .edit()) { }
                MLIconButton(icon: .delete()) { }
                MLIconButton(icon: .share()) { }
            }
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Icon Components")
    }
}
#endif