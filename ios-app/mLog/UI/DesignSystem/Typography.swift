//
//  Typography.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Design system typography scale with support for Dynamic Type and accessibility
public struct Typography {
    
    // MARK: - Font Weights
    
    public enum Weight {
        case ultraLight
        case thin
        case light
        case regular
        case medium
        case semibold
        case bold
        case heavy
        case black
        
        var fontWeight: Font.Weight {
            switch self {
            case .ultraLight: return .ultraLight
            case .thin: return .thin
            case .light: return .light
            case .regular: return .regular
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            case .heavy: return .heavy
            case .black: return .black
            }
        }
    }
    
    // MARK: - Typography Scale
    
    /// Large title text style (iOS 17pt, scales with Dynamic Type)
    public static func largeTitle(_ weight: Weight = .regular) -> Font {
        return .system(.largeTitle, design: .default, weight: weight.fontWeight)
    }
    
    /// Title 1 text style (iOS 28pt, scales with Dynamic Type)
    public static func title1(_ weight: Weight = .regular) -> Font {
        return .system(.title, design: .default, weight: weight.fontWeight)
    }
    
    /// Title 2 text style (iOS 22pt, scales with Dynamic Type)
    public static func title2(_ weight: Weight = .regular) -> Font {
        return .system(.title2, design: .default, weight: weight.fontWeight)
    }
    
    /// Title 3 text style (iOS 20pt, scales with Dynamic Type)
    public static func title3(_ weight: Weight = .regular) -> Font {
        return .system(.title3, design: .default, weight: weight.fontWeight)
    }
    
    /// Headline text style (iOS 17pt semibold, scales with Dynamic Type)
    public static func headline(_ weight: Weight = .semibold) -> Font {
        return .system(.headline, design: .default, weight: weight.fontWeight)
    }
    
    /// Body text style (iOS 17pt, scales with Dynamic Type)
    public static func body(_ weight: Weight = .regular) -> Font {
        return .system(.body, design: .default, weight: weight.fontWeight)
    }
    
    /// Callout text style (iOS 16pt, scales with Dynamic Type)
    public static func callout(_ weight: Weight = .regular) -> Font {
        return .system(.callout, design: .default, weight: weight.fontWeight)
    }
    
    /// Subheadline text style (iOS 15pt, scales with Dynamic Type)
    public static func subheadline(_ weight: Weight = .regular) -> Font {
        return .system(.subheadline, design: .default, weight: weight.fontWeight)
    }
    
    /// Footnote text style (iOS 13pt, scales with Dynamic Type)
    public static func footnote(_ weight: Weight = .regular) -> Font {
        return .system(.footnote, design: .default, weight: weight.fontWeight)
    }
    
    /// Caption 1 text style (iOS 12pt, scales with Dynamic Type)
    public static func caption1(_ weight: Weight = .regular) -> Font {
        return .system(.caption, design: .default, weight: weight.fontWeight)
    }
    
    /// Caption 2 text style (iOS 11pt, scales with Dynamic Type)
    public static func caption2(_ weight: Weight = .regular) -> Font {
        return .system(.caption2, design: .default, weight: weight.fontWeight)
    }
    
    // MARK: - Custom Typography Styles
    
    /// Display text style - largest text for hero elements
    public static func display(_ weight: Weight = .bold) -> Font {
        return .system(size: 36, weight: weight.fontWeight, design: .default)
    }
    
    /// Hero text style - large prominent text
    public static func hero(_ weight: Weight = .bold) -> Font {
        return .system(size: 32, weight: weight.fontWeight, design: .default)
    }
    
    /// Lead text style - emphasized body text
    public static func lead(_ weight: Weight = .medium) -> Font {
        return .system(size: 18, weight: weight.fontWeight, design: .default)
    }
    
    /// Small text style - smaller than caption for fine print
    public static func small(_ weight: Weight = .regular) -> Font {
        return .system(size: 10, weight: weight.fontWeight, design: .default)
    }
    
    // MARK: - Monospace Typography
    
    /// Monospace body text for code or data
    public static func monoBody(_ weight: Weight = .regular) -> Font {
        return .system(.body, design: .monospaced, weight: weight.fontWeight)
    }
    
    /// Monospace caption text for small code snippets
    public static func monoCaption(_ weight: Weight = .regular) -> Font {
        return .system(.caption, design: .monospaced, weight: weight.fontWeight)
    }
    
    // MARK: - Rounded Typography
    
    /// Rounded body text for friendly UI elements
    public static func roundedBody(_ weight: Weight = .regular) -> Font {
        return .system(.body, design: .rounded, weight: weight.fontWeight)
    }
    
    /// Rounded headline for friendly headings
    public static func roundedHeadline(_ weight: Weight = .semibold) -> Font {
        return .system(.headline, design: .rounded, weight: weight.fontWeight)
    }
    
    /// Rounded title for friendly titles
    public static func roundedTitle(_ weight: Weight = .bold) -> Font {
        return .system(.title2, design: .rounded, weight: weight.fontWeight)
    }
}

// MARK: - Text Style Modifiers

public extension View {
    
    /// Apply typography style with consistent formatting
    /// - Parameters:
    ///   - font: Font to apply
    ///   - color: Text color (defaults to primary text color)
    ///   - alignment: Text alignment
    /// - Returns: Modified view with typography applied
    func typography(
        _ font: Font,
        color: Color = Colors.textPrimary,
        alignment: TextAlignment = .leading
    ) -> some View {
        self
            .font(font)
            .foregroundColor(color)
            .multilineTextAlignment(alignment)
    }
    
    /// Apply large title typography
    func largeTitle(
        _ weight: Typography.Weight = .regular,
        color: Color = Colors.textPrimary
    ) -> some View {
        typography(Typography.largeTitle(weight), color: color)
    }
    
    /// Apply title typography
    func title(
        _ weight: Typography.Weight = .regular,
        color: Color = Colors.textPrimary
    ) -> some View {
        typography(Typography.title2(weight), color: color)
    }
    
    /// Apply headline typography
    func headline(
        _ weight: Typography.Weight = .semibold,
        color: Color = Colors.textPrimary
    ) -> some View {
        typography(Typography.headline(weight), color: color)
    }
    
    /// Apply body typography
    func bodyText(
        _ weight: Typography.Weight = .regular,
        color: Color = Colors.textPrimary
    ) -> some View {
        typography(Typography.body(weight), color: color)
    }
    
    /// Apply secondary body typography
    func secondaryText(
        _ weight: Typography.Weight = .regular
    ) -> some View {
        typography(Typography.body(weight), color: Colors.textSecondary)
    }
    
    /// Apply tertiary body typography
    func tertiaryText(
        _ weight: Typography.Weight = .regular
    ) -> some View {
        typography(Typography.body(weight), color: Colors.textTertiary)
    }
    
    /// Apply caption typography
    func caption(
        _ weight: Typography.Weight = .regular,
        color: Color = Colors.textSecondary
    ) -> some View {
        typography(Typography.caption1(weight), color: color)
    }
    
    /// Apply footnote typography
    func footnote(
        _ weight: Typography.Weight = .regular,
        color: Color = Colors.textTertiary
    ) -> some View {
        typography(Typography.footnote(weight), color: color)
    }
}

// MARK: - Line Height and Spacing

public extension Typography {
    
    /// Line height multiplier for different text styles
    enum LineHeight {
        case tight      // 1.2
        case normal     // 1.4
        case relaxed    // 1.6
        case loose      // 1.8
        
        var multiplier: CGFloat {
            switch self {
            case .tight: return 1.2
            case .normal: return 1.4
            case .relaxed: return 1.6
            case .loose: return 1.8
            }
        }
    }
    
    /// Letter spacing values for different text styles
    enum LetterSpacing {
        case tight      // -0.5pt
        case normal     // 0pt
        case wide       // 0.5pt
        case wider      // 1pt
        
        var points: CGFloat {
            switch self {
            case .tight: return -0.5
            case .normal: return 0
            case .wide: return 0.5
            case .wider: return 1.0
            }
        }
    }
}

public extension View {
    
    /// Apply line height to text
    /// - Parameter lineHeight: Line height style
    /// - Returns: Modified view with line height applied
    func lineHeight(_ lineHeight: Typography.LineHeight) -> some View {
        self.lineSpacing(lineHeight.multiplier)
    }
    
    /// Apply letter spacing to text
    /// - Parameter letterSpacing: Letter spacing style
    /// - Returns: Modified view with letter spacing applied
    func letterSpacing(_ letterSpacing: Typography.LetterSpacing) -> some View {
        self.tracking(letterSpacing.points)
    }
}

// MARK: - Text Style Combinations

public extension Typography {
    
    /// Text style configuration
    struct Style {
        let font: Font
        let color: Color
        let lineHeight: LineHeight
        let letterSpacing: LetterSpacing
        
        public init(
            font: Font,
            color: Color = Colors.textPrimary,
            lineHeight: LineHeight = .normal,
            letterSpacing: LetterSpacing = .normal
        ) {
            self.font = font
            self.color = color
            self.lineHeight = lineHeight
            self.letterSpacing = letterSpacing
        }
    }
    
    /// Pre-defined text styles for common use cases
    static let styles = Styles()
    
    // MARK: - Convenient Style Properties
    
    /// Body medium style - commonly used for main content
    public static let bodyMedium = Style(
        font: Typography.body(.medium),
        color: Colors.textPrimary,
        lineHeight: .normal,
        letterSpacing: .normal
    )
    
    /// Caption medium style - commonly used for secondary content
    public static let captionMedium = Style(
        font: Typography.caption1(.medium),
        color: Colors.textSecondary,
        lineHeight: .normal,
        letterSpacing: .normal
    )
    
    /// Headline large style - commonly used for section headers
    public static let headlineLarge = Style(
        font: Typography.title2(.semibold),
        color: Colors.textPrimary,
        lineHeight: .tight,
        letterSpacing: .normal
    )
    
    struct Styles {
        /// Page title style
        let pageTitle = Style(
            font: Typography.title1(.bold),
            color: Colors.textPrimary,
            lineHeight: .tight,
            letterSpacing: .normal
        )
        
        /// Section title style
        let sectionTitle = Style(
            font: Typography.title3(.semibold),
            color: Colors.textPrimary,
            lineHeight: .normal,
            letterSpacing: .normal
        )
        
        /// Card title style
        let cardTitle = Style(
            font: Typography.headline(.medium),
            color: Colors.textPrimary,
            lineHeight: .normal,
            letterSpacing: .normal
        )
        
        /// Primary body text style
        let bodyPrimary = Style(
            font: Typography.body(.regular),
            color: Colors.textPrimary,
            lineHeight: .relaxed,
            letterSpacing: .normal
        )
        
        /// Secondary body text style
        let bodySecondary = Style(
            font: Typography.body(.regular),
            color: Colors.textSecondary,
            lineHeight: .relaxed,
            letterSpacing: .normal
        )
        
        /// Button text style
        let button = Style(
            font: Typography.callout(.semibold),
            color: Colors.onPrimary,
            lineHeight: .normal,
            letterSpacing: .wide
        )
        
        /// Caption text style
        let caption = Style(
            font: Typography.caption1(.regular),
            color: Colors.textTertiary,
            lineHeight: .normal,
            letterSpacing: .normal
        )
        
        /// Error text style
        let error = Style(
            font: Typography.footnote(.medium),
            color: Colors.error,
            lineHeight: .normal,
            letterSpacing: .normal
        )
    }
}

public extension View {
    
    /// Apply a predefined text style
    /// - Parameter style: Text style to apply
    /// - Returns: Modified view with style applied
    func textStyle(_ style: Typography.Style) -> some View {
        self
            .font(style.font)
            .foregroundColor(style.color)
            .lineHeight(style.lineHeight)
            .letterSpacing(style.letterSpacing)
    }
}

// MARK: - Accessibility Support

public extension Typography {
    
    /// Check if font supports Dynamic Type scaling
    /// - Parameter font: Font to check
    /// - Returns: True if font supports Dynamic Type
    static func supportsDynamicType(_ font: Font) -> Bool {
        // System fonts automatically support Dynamic Type
        return true // Simplified for this implementation
    }
    
    /// Get minimum font size for accessibility
    /// - Parameter style: Text style
    /// - Returns: Minimum font size in points
    static func minimumAccessibleSize(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 28
        case .title: return 22
        case .title2: return 18
        case .title3: return 16
        case .headline: return 15
        case .body: return 14
        case .callout: return 13
        case .subheadline: return 12
        case .footnote: return 11
        case .caption: return 10
        case .caption2: return 9
        @unknown default: return 14
        }
    }
}