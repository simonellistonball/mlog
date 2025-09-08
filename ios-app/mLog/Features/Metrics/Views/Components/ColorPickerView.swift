//
//  ColorPickerView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for selecting colors for metrics
public struct ColorPickerView: View {
    
    // MARK: - Properties
    
    @Binding public var selectedColor: String?
    public let onDismiss: () -> Void
    
    @State private var selectedColorCategory: ColorCategory = .preset
    @State private var customColor: Color = .blue
    @State private var showingSystemColorPicker = false
    
    // MARK: - Color Categories
    
    public enum ColorCategory: String, CaseIterable {
        case preset = "Preset Colors"
        case theme = "Theme Colors"
        case custom = "Custom Color"
        
        var description: String {
            switch self {
            case .preset:
                return "Carefully curated colors for metrics"
            case .theme:
                return "Colors that match the app theme"
            case .custom:
                return "Choose any color you like"
            }
        }
    }
    
    // MARK: - Preset Colors
    
    private let presetColors: [(name: String, hex: String)] = [
        ("Red", "#FF6B6B"),
        ("Pink", "#FF69B4"),
        ("Purple", "#9B59B6"),
        ("Blue", "#45B7D1"),
        ("Cyan", "#4ECDC4"),
        ("Green", "#96CEB4"),
        ("Lime", "#32D74B"),
        ("Yellow", "#FFD60A"),
        ("Orange", "#FF9500"),
        ("Deep Orange", "#FF6347"),
        ("Brown", "#8B4513"),
        ("Gray", "#8E8E93")
    ]
    
    private let themeColors: [(name: String, color: Color)] = [
        ("Primary", Colors.primary),
        ("Secondary", Colors.secondary),
        ("Tertiary", Colors.tertiary),
        ("Success", Colors.success),
        ("Warning", Colors.warning),
        ("Error", Colors.error),
        ("Info", Colors.info),
        ("Metric Numeric", Colors.metricNumeric),
        ("Metric Scale", Colors.metricScale),
        ("Metric Boolean", Colors.metricBoolean),
        ("Metric Text", Colors.metricText),
        ("Metric Duration", Colors.metricDuration),
        ("Metric Photo", Colors.metricPhoto)
    ]
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Category Picker
                categoryPicker
                
                Divider()
                    .background(Colors.border)
                
                // Color Content
                colorContent
            }
            .background(Colors.background)
            .navigationTitle("Choose Color")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onDismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Clear") {
                        selectedColor = nil
                        onDismiss()
                    }
                    .disabled(selectedColor == nil)
                }
            }
        }
        .onAppear {
            // Initialize custom color if a color is already selected
            if let colorHex = selectedColor {
                customColor = Color(hex: colorHex)
            }
        }
    }
    
    // MARK: - Category Picker
    
    private var categoryPicker: some View {
        VStack(spacing: Spacing.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(ColorCategory.allCases, id: \.self) { category in
                        categoryTab(category)
                    }
                }
                .padding(.horizontal, Spacing.md)
            }
            
            // Category Description
            Text(selectedColorCategory.description)
                .font(Typography.caption1(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.md)
        }
        .padding(.vertical, Spacing.sm)
    }
    
    private func categoryTab(_ category: ColorCategory) -> some View {
        Button {
            selectedColorCategory = category
        } label: {
            Text(category.rawValue)
                .font(Typography.footnote(.medium))
                .foregroundColor(selectedColorCategory == category ? Colors.onPrimary : Colors.textPrimary)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(
                    selectedColorCategory == category ? Colors.primary : Colors.surfaceSecondary
                )
                .cornerRadius(Spacing.radiusSM)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Color Content
    
    @ViewBuilder
    private var colorContent: some View {
        ScrollView {
            switch selectedColorCategory {
            case .preset:
                presetColorsGrid
            case .theme:
                themeColorsGrid
            case .custom:
                customColorSection
            }
        }
    }
    
    // MARK: - Preset Colors Grid
    
    private var presetColorsGrid: some View {
        LazyVGrid(columns: gridColumns, spacing: Spacing.md) {
            ForEach(presetColors, id: \.hex) { colorData in
                presetColorCell(colorData.name, hex: colorData.hex)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.lg)
    }
    
    private func presetColorCell(_ name: String, hex: String) -> some View {
        Button {
            selectedColor = hex
            onDismiss()
        } label: {
            VStack(spacing: Spacing.xs) {
                // Color Circle
                Circle()
                    .fill(Color(hex: hex))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                selectedColor == hex ? Colors.primary : Colors.border,
                                lineWidth: selectedColor == hex ? 3 : 1
                            )
                    )
                    .overlay(
                        // Selected indicator
                        selectedColor == hex ?
                        Image(systemName: "checkmark")
                            .foregroundColor(Colors.onPrimary)
                            .font(.title3.bold())
                        : nil
                    )
                
                // Color Name
                Text(name)
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.textPrimary)
                    .lineLimit(1)
                
                // Hex Value
                Text(hex)
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Theme Colors Grid
    
    private var themeColorsGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: Spacing.md) {
            ForEach(Array(themeColors.enumerated()), id: \.offset) { index, colorData in
                themeColorCell(colorData.name, color: colorData.color)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.lg)
    }
    
    private func themeColorCell(_ name: String, color: Color) -> some View {
        let colorHex = color.toHex()
        
        return Button {
            selectedColor = colorHex
            onDismiss()
        } label: {
            HStack(spacing: Spacing.sm) {
                // Color Circle
                Circle()
                    .fill(color)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                selectedColor == colorHex ? Colors.primary : Colors.border,
                                lineWidth: selectedColor == colorHex ? 2 : 1
                            )
                    )
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(Typography.body(.medium))
                        .foregroundColor(Colors.textPrimary)
                        .lineLimit(1)
                    
                    Text(colorHex)
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                if selectedColor == colorHex {
                    Image(systemName: "checkmark")
                        .foregroundColor(Colors.primary)
                        .font(.callout.bold())
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(
                selectedColor == colorHex ? Colors.primary.opacity(0.1) : Colors.surfaceSecondary
            )
            .cornerRadius(Spacing.radiusMD)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Custom Color Section
    
    private var customColorSection: some View {
        VStack(spacing: Spacing.lg) {
            // Color Preview
            VStack(spacing: Spacing.md) {
                Circle()
                    .fill(customColor)
                    .frame(width: 100, height: 100)
                    .overlay(
                        Circle()
                            .strokeBorder(Colors.border, lineWidth: 1)
                    )
                
                Text(customColor.toHex())
                    .font(Typography.headline(.medium))
                    .foregroundColor(Colors.textPrimary)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(Colors.surfaceSecondary)
                    .cornerRadius(Spacing.radiusSM)
            }
            
            // System Color Picker Button
            Button {
                showingSystemColorPicker = true
            } label: {
                HStack {
                    Image(systemName: "paintpalette.fill")
                        .foregroundColor(Colors.primary)
                    
                    Text("Choose Custom Color")
                        .font(Typography.body(.medium))
                        .foregroundColor(Colors.textPrimary)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .foregroundColor(Colors.textSecondary)
                        .font(.caption)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
            }
            .buttonStyle(PlainButtonStyle())
            
            // Use Color Button
            MLButton.primary("Use This Color") {
                selectedColor = customColor.toHex()
                onDismiss()
            }
            .padding(.horizontal, Spacing.md)
            
            Spacer()
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.lg)
        .sheet(isPresented: $showingSystemColorPicker) {
            SystemColorPickerView(selectedColor: $customColor) {
                showingSystemColorPicker = false
            }
        }
    }
    
    // MARK: - Grid Configuration
    
    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 3)
    }
}

// MARK: - System Color Picker Wrapper

private struct SystemColorPickerView: View {
    @Binding var selectedColor: Color
    let onDismiss: () -> Void
    
    var body: some View {
        NavigationView {
            VStack {
                ColorPicker("Select Color", selection: $selectedColor, supportsOpacity: false)
                    .labelsHidden()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                MLButton.primary("Done") {
                    onDismiss()
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.lg)
            }
            .background(Colors.background)
            .navigationTitle("Custom Color")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Color Selection Button

/// Standalone button component for color selection
public struct ColorSelectionButton: View {
    
    @Binding public var selectedColor: String?
    @State private var showingColorPicker = false
    
    public let title: String
    public let placeholder: String
    
    public init(
        selectedColor: Binding<String?>,
        title: String = "Color",
        placeholder: String = "Choose a color"
    ) {
        self._selectedColor = selectedColor
        self.title = title
        self.placeholder = placeholder
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(Typography.footnote(.medium))
                .foregroundColor(Colors.textPrimary)
            
            Button {
                showingColorPicker = true
            } label: {
                HStack {
                    // Color Preview Circle
                    Circle()
                        .fill(selectedColor.map { Color(hex: $0) } ?? Colors.surfaceTertiary)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle()
                                .strokeBorder(Colors.border, lineWidth: 1)
                        )
                    
                    if let colorHex = selectedColor {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Custom Color")
                                .font(Typography.body(.regular))
                                .foregroundColor(Colors.textPrimary)
                            
                            Text(colorHex)
                                .font(Typography.caption1(.regular))
                                .foregroundColor(Colors.textSecondary)
                        }
                    } else {
                        Text(placeholder)
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textTertiary)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(Colors.textSecondary)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(Colors.surfaceSecondary)
                .cornerRadius(Spacing.radiusMD)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .sheet(isPresented: $showingColorPicker) {
            ColorPickerView(selectedColor: $selectedColor) {
                showingColorPicker = false
            }
        }
    }
}

// MARK: - Convenience Initializers

public extension ColorPickerView {
    
    
    /// Initialize with required selected color (String instead of String?)
    init(
        selectedColor: Binding<String>,
        onDismiss: @escaping () -> Void
    ) {
        self._selectedColor = Binding(
            get: { selectedColor.wrappedValue.isEmpty ? nil : selectedColor.wrappedValue },
            set: { selectedColor.wrappedValue = $0 ?? "" }
        )
        self.onDismiss = onDismiss
    }
}

// MARK: - Preview

#if DEBUG
struct ColorPickerView_Previews: PreviewProvider {
    static var previews: some View {
        ColorPickerView(
            selectedColor: .constant("#FF6B6B")
        ) {}
        .previewDisplayName("Color Picker")
        
        VStack(spacing: Spacing.lg) {
            ColorSelectionButton(
                selectedColor: .constant("#FF6B6B"),
                title: "Metric Color"
            )
            
            ColorSelectionButton(
                selectedColor: .constant(nil),
                title: "Choose Color",
                placeholder: "No color selected"
            )
        }
        .padding()
        .previewDisplayName("Color Selection Button")
    }
}
#endif