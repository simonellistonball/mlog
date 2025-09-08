//
//  Colors.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Design system color palette supporting light/dark modes and accessibility
public struct Colors {
    
    // MARK: - Primary Colors
    
    /// Primary brand color - used for CTAs, selected states, and key actions
    public static let primary = Color.accentColor
    
    /// Primary color for text on primary backgrounds
    public static let onPrimary = Color.white
    
    /// Secondary brand color - used for accent elements and secondary actions
    public static let secondary = Color.blue
    
    /// Secondary color for text on secondary backgrounds
    public static let onSecondary = Color.white
    
    /// Tertiary accent color - used for subtle highlights and tertiary actions
    public static let tertiary = Color.gray
    
    /// Tertiary color for text on tertiary backgrounds
    public static let onTertiary = Color.white
    
    // MARK: - Background Colors
    
    /// Primary background color for main content areas
    public static let background = Color(.systemBackground)
    
    /// Text color on primary background
    public static let onBackground = Color(.label)
    
    /// Surface color for cards, sheets, and elevated elements
    public static let surface = Color(.secondarySystemBackground)
    
    /// Text color on surface backgrounds
    public static let onSurface = Color(.label)
    
    /// Secondary surface color for layered elements
    public static let surfaceSecondary = Color(.tertiarySystemBackground)
    
    /// Tertiary surface color for subtle backgrounds
    public static let surfaceTertiary = Color(.quaternarySystemFill)
    
    // MARK: - Text Colors
    
    /// Primary text color for main content
    public static let textPrimary = Color(.label)
    
    /// Secondary text color for less important content
    public static let textSecondary = Color(.secondaryLabel)
    
    /// Tertiary text color for hints and captions
    public static let textTertiary = Color(.tertiaryLabel)
    
    /// Disabled text color
    public static let textDisabled = Color(.quaternaryLabel)
    
    // MARK: - Semantic Colors
    
    /// Success color for positive states and actions
    public static let success = Color.green
    
    /// Text color on success backgrounds
    public static let onSuccess = Color.white
    
    /// Warning color for cautionary states
    public static let warning = Color.orange
    
    /// Text color on warning backgrounds
    public static let onWarning = Color.white
    
    /// Error color for error states and destructive actions
    public static let error = Color.red
    
    /// Text color on error backgrounds
    public static let onError = Color.white
    
    /// Info color for informational states
    public static let info = Color.blue
    
    /// Text color on info backgrounds
    public static let onInfo = Color.white
    
    // MARK: - Border Colors
    
    /// Primary border color for dividers and outlines
    public static let border = Color(.separator)
    
    /// Secondary border color for subtle divisions
    public static let borderSecondary = Color(.opaqueSeparator)
    
    /// Focus border color for interactive elements
    public static let borderFocus = Color.accentColor
    
    // MARK: - Interactive Colors
    
    /// Color for active/pressed states
    public static let active = Color.accentColor
    
    /// Color for hover states (on supported devices)
    public static let hover = Color(.systemGray5)
    
    /// Color for selected states
    public static let selected = Color.accentColor
    
    /// Color for disabled states
    public static let disabled = Color(.systemGray3)
    
    // MARK: - Metric Type Colors
    
    /// Color for numeric metrics
    public static let metricNumeric = Color.blue
    
    /// Color for scale metrics
    public static let metricScale = Color.green
    
    /// Color for boolean metrics
    public static let metricBoolean = Color.orange
    
    /// Color for text metrics
    public static let metricText = Color.purple
    
    /// Color for duration metrics
    public static let metricDuration = Color.cyan
    
    /// Color for photo metrics
    public static let metricPhoto = Color.pink
}

// MARK: - Color Extensions

public extension Color {
    
    /// Initialize Color from hex string
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
    
    /// Get hex string representation of color
    func toHex() -> String {
        let components = UIColor(self).cgColor.components ?? [0, 0, 0, 1]
        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
    
    /// Create color with adjusted brightness
    /// - Parameter factor: Brightness adjustment factor (< 1.0 darkens, > 1.0 lightens)
    /// - Returns: Color with adjusted brightness
    func brightness(_ factor: Double) -> Color {
        let uiColor = UIColor(self)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        
        let newBrightness = min(max(brightness * CGFloat(factor), 0.0), 1.0)
        
        return Color(UIColor(hue: hue, saturation: saturation, brightness: newBrightness, alpha: alpha))
    }
}

// MARK: - Metric Type Color Mapping

public extension Colors {
    
    /// Get color for a specific metric type
    /// - Parameter type: The metric type
    /// - Returns: Appropriate color for the metric type
    static func color(for type: MetricType) -> Color {
        switch type {
        case .numeric:
            return metricNumeric
        case .scale:
            return metricScale
        case .boolean:
            return metricBoolean
        case .text:
            return metricText
        case .duration:
            return metricDuration
        case .photo:
            return metricPhoto
        }
    }
    
    /// Get gradient colors for a specific metric type
    /// - Parameter type: The metric type
    /// - Returns: Gradient colors for the metric type
    static func gradient(for type: MetricType) -> [Color] {
        let baseColor = color(for: type)
        return [
            baseColor.brightness(1.2),
            baseColor,
            baseColor.brightness(0.8)
        ]
    }
}

// MARK: - Accessibility Support

public extension Colors {
    
    /// Check if color meets WCAG contrast requirements
    /// - Parameters:
    ///   - background: Background color
    ///   - foreground: Foreground color
    ///   - level: WCAG compliance level (.AA or .AAA)
    /// - Returns: True if contrast ratio meets requirements
    static func hasAccessibleContrast(
        background: Color,
        foreground: Color,
        level: AccessibilityLevel = .AA
    ) -> Bool {
        let ratio = contrastRatio(background: background, foreground: foreground)
        return ratio >= level.minimumRatio
    }
    
    /// Calculate contrast ratio between two colors
    /// - Parameters:
    ///   - background: Background color
    ///   - foreground: Foreground color
    /// - Returns: Contrast ratio (1:1 to 21:1)
    static func contrastRatio(background: Color, foreground: Color) -> Double {
        let bgLuminance = relativeLuminance(of: background)
        let fgLuminance = relativeLuminance(of: foreground)
        
        let lighter = max(bgLuminance, fgLuminance)
        let darker = min(bgLuminance, fgLuminance)
        
        return (lighter + 0.05) / (darker + 0.05)
    }
    
    /// Calculate relative luminance of a color
    /// - Parameter color: Color to calculate luminance for
    /// - Returns: Relative luminance value (0.0 - 1.0)
    private static func relativeLuminance(of color: Color) -> Double {
        let components = UIColor(color).cgColor.components ?? [0, 0, 0, 1]
        
        func adjustComponent(_ component: CGFloat) -> Double {
            let c = Double(component)
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        
        let r = adjustComponent(components[0])
        let g = adjustComponent(components[1])
        let b = adjustComponent(components[2])
        
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }
}

/// WCAG accessibility compliance levels
public enum AccessibilityLevel {
    case AA
    case AAA
    
    var minimumRatio: Double {
        switch self {
        case .AA:
            return 4.5
        case .AAA:
            return 7.0
        }
    }
}