//
//  Spacing.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Design system spacing constants and layout utilities
public struct Spacing {
    
    // MARK: - Base Spacing Scale
    
    /// Base spacing unit (4pt)
    public static let unit: CGFloat = 4
    
    // MARK: - Spacing Constants
    
    /// Extra small spacing - 4pt
    public static let xs: CGFloat = unit * 1      // 4pt
    
    /// Small spacing - 8pt
    public static let sm: CGFloat = unit * 2      // 8pt
    
    /// Medium spacing - 12pt
    public static let md: CGFloat = unit * 3      // 12pt
    
    /// Large spacing - 16pt
    public static let lg: CGFloat = unit * 4      // 16pt
    
    /// Extra large spacing - 20pt
    public static let xl: CGFloat = unit * 5      // 20pt
    
    /// Extra extra large spacing - 24pt
    public static let xxl: CGFloat = unit * 6     // 24pt
    
    /// Extra extra extra large spacing - 32pt
    public static let xxxl: CGFloat = unit * 8    // 32pt
    
    // MARK: - Semantic Spacing
    
    /// Minimum touch target size (44pt for accessibility)
    public static let touchTarget: CGFloat = 44
    
    /// Standard padding for content areas
    public static let contentPadding: CGFloat = lg     // 16pt
    
    /// Standard margin for layout elements
    public static let contentMargin: CGFloat = xl      // 20pt
    
    /// Section spacing between major content blocks
    public static let sectionSpacing: CGFloat = xxxl   // 32pt
    
    /// Card padding inside cards and containers
    public static let cardPadding: CGFloat = lg        // 16pt
    
    /// Card spacing between cards
    public static let cardSpacing: CGFloat = md        // 12pt
    
    /// Button padding inside buttons
    public static let buttonPadding: EdgeInsets = EdgeInsets(
        top: sm,      // 8pt
        leading: lg,  // 16pt
        bottom: sm,   // 8pt
        trailing: lg  // 16pt
    )
    
    /// Input field padding
    public static let inputPadding: EdgeInsets = EdgeInsets(
        top: md,      // 12pt
        leading: lg,  // 16pt
        bottom: md,   // 12pt
        trailing: lg  // 16pt
    )
    
    /// List item padding
    public static let listItemPadding: EdgeInsets = EdgeInsets(
        top: md,      // 12pt
        leading: lg,  // 16pt
        bottom: md,   // 12pt
        trailing: lg  // 16pt
    )
    
    /// Navigation bar padding
    public static let navigationPadding: EdgeInsets = EdgeInsets(
        top: sm,      // 8pt
        leading: lg,  // 16pt
        bottom: sm,   // 8pt
        trailing: lg  // 16pt
    )
    
    /// Sheet and modal padding
    public static let sheetPadding: EdgeInsets = EdgeInsets(
        top: xl,      // 20pt
        leading: xl,  // 20pt
        bottom: xl,   // 20pt
        trailing: xl  // 20pt
    )
    
    // MARK: - Grid System
    
    /// Standard grid column count for iPad/larger screens
    public static let gridColumns: Int = 12
    
    /// Grid gutter width
    public static let gridGutter: CGFloat = lg     // 16pt
    
    /// Container maximum width for centered content
    public static let containerMaxWidth: CGFloat = 428  // iPhone 14 Pro Max width
    
    // MARK: - Border Radius
    
    /// Extra small border radius - 2pt
    public static let radiusXS: CGFloat = 2
    
    /// Small border radius - 4pt
    public static let radiusSM: CGFloat = unit * 1      // 4pt
    
    /// Medium border radius - 8pt
    public static let radiusMD: CGFloat = unit * 2      // 8pt
    
    /// Large border radius - 12pt
    public static let radiusLG: CGFloat = unit * 3      // 12pt
    
    /// Extra large border radius - 16pt
    public static let radiusXL: CGFloat = unit * 4      // 16pt
    
    /// Extra extra large border radius - 24pt
    public static let radiusXXL: CGFloat = unit * 6     // 24pt
    
    /// Circular border radius (half of element height)
    public static let radiusCircular: CGFloat = 1000
    
    // MARK: - Shadow and Elevation
    
    /// Shadow elevation levels
    public enum Elevation {
        case none
        case low
        case medium
        case high
        case highest
        
        public var shadow: (radius: CGFloat, x: CGFloat, y: CGFloat, opacity: Double) {
            switch self {
            case .none:
                return (radius: 0, x: 0, y: 0, opacity: 0)
            case .low:
                return (radius: 2, x: 0, y: 1, opacity: 0.1)
            case .medium:
                return (radius: 4, x: 0, y: 2, opacity: 0.15)
            case .high:
                return (radius: 8, x: 0, y: 4, opacity: 0.2)
            case .highest:
                return (radius: 16, x: 0, y: 8, opacity: 0.25)
            }
        }
    }
    
    // MARK: - Animation Durations
    
    /// Fast animation duration for micro-interactions
    public static let animationFast: TimeInterval = 0.15
    
    /// Standard animation duration for most UI transitions
    public static let animationStandard: TimeInterval = 0.3
    
    /// Slow animation duration for major state changes
    public static let animationSlow: TimeInterval = 0.5
    
    // MARK: - Z-Index Layers
    
    /// Z-index values for layering elements
    public enum ZIndex {
        case background
        case content
        case elevated
        case overlay
        case modal
        case tooltip
        
        public var value: Double {
            switch self {
            case .background: return -1
            case .content: return 0
            case .elevated: return 1
            case .overlay: return 10
            case .modal: return 100
            case .tooltip: return 1000
            }
        }
    }
}

// MARK: - View Extensions for Spacing

public extension View {
    
    /// Apply standard content padding
    func contentPadding() -> some View {
        padding(Spacing.contentPadding)
    }
    
    /// Apply card padding
    func cardPadding() -> some View {
        padding(Spacing.cardPadding)
    }
    
    /// Apply button padding
    func buttonPadding() -> some View {
        padding(Spacing.buttonPadding)
    }
    
    /// Apply input field padding
    func inputPadding() -> some View {
        padding(Spacing.inputPadding)
    }
    
    /// Apply list item padding
    func listItemPadding() -> some View {
        padding(Spacing.listItemPadding)
    }
    
    /// Apply sheet padding
    func sheetPadding() -> some View {
        padding(Spacing.sheetPadding)
    }
    
    /// Apply custom spacing
    /// - Parameter spacing: Spacing value
    func spacing(_ spacing: CGFloat) -> some View {
        padding(spacing)
    }
    
    /// Apply spacing using design system scale
    /// - Parameter size: Spacing size from design system
    func spacing(_ size: SpacingSize) -> some View {
        padding(size.value)
    }
    
    /// Apply horizontal spacing
    /// - Parameter spacing: Horizontal spacing value
    func horizontalSpacing(_ spacing: CGFloat) -> some View {
        padding(.horizontal, spacing)
    }
    
    /// Apply vertical spacing
    /// - Parameter spacing: Vertical spacing value
    func verticalSpacing(_ spacing: CGFloat) -> some View {
        padding(.vertical, spacing)
    }
    
    /// Apply border radius
    /// - Parameter radius: Radius value
    func borderRadius(_ radius: CGFloat) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius))
    }
    
    /// Apply border radius using design system scale
    /// - Parameter size: Radius size from design system
    func borderRadius(_ size: RadiusSize) -> some View {
        clipShape(RoundedRectangle(cornerRadius: size.value))
    }
    
    /// Apply shadow with elevation
    /// - Parameter elevation: Shadow elevation level
    func shadow(_ elevation: Spacing.Elevation) -> some View {
        let shadow = elevation.shadow
        return self.shadow(
            color: .black.opacity(shadow.opacity),
            radius: shadow.radius,
            x: shadow.x,
            y: shadow.y
        )
    }
    
    /// Apply z-index layering
    /// - Parameter layer: Z-index layer
    func zIndex(_ layer: Spacing.ZIndex) -> some View {
        zIndex(layer.value)
    }
}

// MARK: - Spacing Enums

/// Standardized spacing sizes
public enum SpacingSize {
    case xs, sm, md, lg, xl, xxl, xxxl
    
    public var value: CGFloat {
        switch self {
        case .xs: return Spacing.xs
        case .sm: return Spacing.sm
        case .md: return Spacing.md
        case .lg: return Spacing.lg
        case .xl: return Spacing.xl
        case .xxl: return Spacing.xxl
        case .xxxl: return Spacing.xxxl
        }
    }
}

/// Standardized radius sizes
public enum RadiusSize {
    case xs, sm, md, lg, xl, xxl, circular
    
    public var value: CGFloat {
        switch self {
        case .xs: return Spacing.radiusXS
        case .sm: return Spacing.radiusSM
        case .md: return Spacing.radiusMD
        case .lg: return Spacing.radiusLG
        case .xl: return Spacing.radiusXL
        case .xxl: return Spacing.radiusXXL
        case .circular: return Spacing.radiusCircular
        }
    }
}

// MARK: - Layout Utilities

public struct Layout {
    
    /// Screen size utilities
    public struct Screen {
        public static let width = UIScreen.main.bounds.width
        public static let height = UIScreen.main.bounds.height
        public static let size = UIScreen.main.bounds.size
        
        public static var isCompact: Bool {
            width <= 428 // iPhone sizes
        }
        
        public static var isRegular: Bool {
            width > 428 // iPad sizes
        }
        
        public static var isPhone: Bool {
            UIDevice.current.userInterfaceIdiom == .phone
        }
        
        public static var isPad: Bool {
            UIDevice.current.userInterfaceIdiom == .pad
        }
    }
    
    /// Safe area utilities
    public struct SafeArea {
        public static var top: CGFloat {
            UIApplication.shared.windows.first?.safeAreaInsets.top ?? 0
        }
        
        public static var bottom: CGFloat {
            UIApplication.shared.windows.first?.safeAreaInsets.bottom ?? 0
        }
        
        public static var leading: CGFloat {
            UIApplication.shared.windows.first?.safeAreaInsets.left ?? 0
        }
        
        public static var trailing: CGFloat {
            UIApplication.shared.windows.first?.safeAreaInsets.right ?? 0
        }
    }
    
    /// Grid utilities
    public struct Grid {
        /// Calculate column width based on grid system
        /// - Parameters:
        ///   - columns: Number of columns to span
        ///   - totalColumns: Total columns in grid
        ///   - containerWidth: Container width
        ///   - gutter: Gutter width
        /// - Returns: Column width
        public static func columnWidth(
            columns: Int,
            totalColumns: Int = Spacing.gridColumns,
            containerWidth: CGFloat = Layout.Screen.width - (Spacing.contentPadding * 2),
            gutter: CGFloat = Spacing.gridGutter
        ) -> CGFloat {
            let totalGutterWidth = gutter * CGFloat(totalColumns - 1)
            let availableWidth = containerWidth - totalGutterWidth
            let singleColumnWidth = availableWidth / CGFloat(totalColumns)
            let totalWidth = (singleColumnWidth * CGFloat(columns)) + (gutter * CGFloat(columns - 1))
            return totalWidth
        }
    }
    
    /// Responsive breakpoints
    public enum Breakpoint {
        case xs   // < 428pt (phones in portrait)
        case sm   // >= 428pt (large phones)
        case md   // >= 768pt (iPad portrait)
        case lg   // >= 1024pt (iPad landscape)
        case xl   // >= 1366pt (large iPad)
        
        public var minWidth: CGFloat {
            switch self {
            case .xs: return 0
            case .sm: return 428
            case .md: return 768
            case .lg: return 1024
            case .xl: return 1366
            }
        }
        
        public var matches: Bool {
            return Layout.Screen.width >= minWidth
        }
        
        public static var current: Breakpoint {
            let width = Layout.Screen.width
            if width >= Breakpoint.xl.minWidth { return .xl }
            if width >= Breakpoint.lg.minWidth { return .lg }
            if width >= Breakpoint.md.minWidth { return .md }
            if width >= Breakpoint.sm.minWidth { return .sm }
            return .xs
        }
    }
}

// MARK: - Responsive View Extensions

public extension View {
    
    /// Apply different modifiers based on breakpoint
    /// - Parameters:
    ///   - compact: Modifier for compact sizes (phone)
    ///   - regular: Modifier for regular sizes (iPad)
    /// - Returns: Modified view with responsive behavior
    func responsive<CompactContent: View, RegularContent: View>(
        @ViewBuilder compact: () -> CompactContent,
        @ViewBuilder regular: () -> RegularContent
    ) -> some View {
        Group {
            if Layout.Screen.isCompact {
                compact()
            } else {
                regular()
            }
        }
    }
    
    /// Apply padding that adapts to screen size
    func adaptivePadding() -> some View {
        padding(Layout.Screen.isCompact ? Spacing.lg : Spacing.xl)
    }
    
    /// Apply container max width for centered content
    func containerWidth() -> some View {
        frame(maxWidth: Layout.Screen.isCompact ? .infinity : Spacing.containerMaxWidth)
    }
}