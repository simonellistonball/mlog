//
//  IconSelectionView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for selecting SF Symbol icons for metrics
public struct IconSelectionView: View {
    
    // MARK: - Properties
    
    @Binding public var selectedIcon: String?
    public let onDismiss: () -> Void
    
    @State private var searchText = ""
    @State private var selectedCategory: IconCategory = .popular
    
    // MARK: - Categories
    
    public enum IconCategory: String, CaseIterable {
        case popular = "Popular"
        case health = "Health & Fitness"
        case emotions = "Emotions & Mood"
        case activities = "Activities"
        case nature = "Nature & Weather"
        case objects = "Objects"
        case symbols = "Symbols"
        case numbers = "Numbers"
        
        var icons: [String] {
            switch self {
            case .popular:
                return [
                    "face.smiling", "bolt.fill", "drop.fill", "figure.run",
                    "bed.double.fill", "heart.fill", "brain.head.profile", "leaf.fill",
                    "cup.and.saucer.fill", "book.fill", "music.note", "gamecontroller.fill"
                ]
                
            case .health:
                return [
                    "heart.fill", "lungs.fill", "brain.head.profile", "eye.fill",
                    "ear.fill", "pills.fill", "cross.fill", "stethoscope",
                    "thermometer", "syringe.fill", "bandage.fill", "medical.thermometer.fill"
                ]
                
            case .emotions:
                return [
                    "face.smiling", "face.dashing", "face.smiling.inverse",
                    "heart.eyes.fill", "face.sad.line.dashed", "face.sad.line.diagonal",
                    "exclamationmark.triangle.fill", "hand.wave.fill", "hands.clap.fill",
                    "heart.circle.fill", "star.fill", "sun.max.fill"
                ]
                
            case .activities:
                return [
                    "figure.run", "figure.walk", "figure.cycling", "figure.swimming",
                    "dumbbell.fill", "tennis.racket", "football.fill", "basketball.fill",
                    "figure.yoga", "figure.dance", "figure.climbing", "sportscourt.fill"
                ]
                
            case .nature:
                return [
                    "leaf.fill", "tree.fill", "mountain.2.fill", "sun.max.fill",
                    "moon.fill", "cloud.fill", "cloud.rain.fill", "snow",
                    "flame.fill", "drop.fill", "wind", "tornado"
                ]
                
            case .objects:
                return [
                    "book.fill", "pencil", "paintbrush.fill", "music.note",
                    "tv.fill", "gamecontroller.fill", "headphones", "camera.fill",
                    "car.fill", "airplane", "house.fill", "bed.double.fill"
                ]
                
            case .symbols:
                return [
                    "star.fill", "heart.fill", "checkmark.circle.fill", "xmark.circle.fill",
                    "plus.circle.fill", "minus.circle.fill", "arrow.up.circle.fill",
                    "arrow.down.circle.fill", "exclamationmark.circle.fill", "questionmark.circle.fill",
                    "info.circle.fill", "gear.circle.fill"
                ]
                
            case .numbers:
                return [
                    "1.circle.fill", "2.circle.fill", "3.circle.fill", "4.circle.fill",
                    "5.circle.fill", "6.circle.fill", "7.circle.fill", "8.circle.fill",
                    "9.circle.fill", "0.circle.fill", "number.circle.fill", "numbersign"
                ]
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var filteredIcons: [String] {
        let categoryIcons = selectedCategory.icons
        
        if searchText.isEmpty {
            return categoryIcons
        } else {
            return categoryIcons.filter { icon in
                icon.localizedCaseInsensitiveContains(searchText) ||
                icon.replacingOccurrences(of: ".", with: " ").localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    // MARK: - Body
    
    public var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Search Bar
                searchBar
                
                // Category Picker
                categoryPicker
                
                Divider()
                    .background(Colors.border)
                
                // Icons Grid
                iconsGrid
            }
            .background(Colors.background)
            .navigationTitle("Choose Icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onDismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Clear") {
                        selectedIcon = nil
                        onDismiss()
                    }
                    .disabled(selectedIcon == nil)
                }
            }
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Colors.textSecondary)
            
            TextField("Search icons...", text: $searchText)
                .textFieldStyle(PlainTextFieldStyle())
            
            if !searchText.isEmpty {
                Button("Clear") {
                    searchText = ""
                }
                .font(Typography.caption1(.medium))
                .foregroundColor(Colors.primary)
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(Colors.surfaceSecondary)
        .cornerRadius(Spacing.radiusMD)
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.sm)
    }
    
    // MARK: - Category Picker
    
    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(IconCategory.allCases, id: \.self) { category in
                    categoryTab(category)
                }
            }
            .padding(.horizontal, Spacing.md)
        }
        .padding(.vertical, Spacing.sm)
    }
    
    private func categoryTab(_ category: IconCategory) -> some View {
        Button {
            selectedCategory = category
        } label: {
            Text(category.rawValue)
                .font(Typography.footnote(.medium))
                .foregroundColor(selectedCategory == category ? Colors.onPrimary : Colors.textPrimary)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(
                    selectedCategory == category ? Colors.primary : Colors.surfaceSecondary
                )
                .cornerRadius(Spacing.radiusSM)
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Icons Grid
    
    private var iconsGrid: some View {
        ScrollView {
            if filteredIcons.isEmpty {
                emptyStateView
            } else {
                LazyVGrid(columns: gridColumns, spacing: Spacing.md) {
                    ForEach(filteredIcons, id: \.self) { icon in
                        iconCell(icon)
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.lg)
            }
        }
    }
    
    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 4)
    }
    
    private func iconCell(_ icon: String) -> some View {
        Button {
            selectedIcon = icon
            onDismiss()
        } label: {
            VStack(spacing: Spacing.xs) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(selectedIcon == icon ? Colors.onPrimary : Colors.primary)
                    .frame(width: 44, height: 44)
                    .background(
                        selectedIcon == icon ? Colors.primary : Colors.surfaceSecondary
                    )
                    .cornerRadius(Spacing.radiusMD)
                
                Text(iconDisplayName(icon))
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: "magnifyingglass")
                .font(.largeTitle)
                .foregroundColor(Colors.textTertiary)
            
            Text("No icons found")
                .font(Typography.headline(.medium))
                .foregroundColor(Colors.textPrimary)
            
            Text("Try searching with different keywords or browse other categories.")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Helper Methods
    
    private func iconDisplayName(_ icon: String) -> String {
        // Convert icon name to display name
        return icon
            .replacingOccurrences(of: ".fill", with: "")
            .replacingOccurrences(of: ".", with: " ")
            .capitalized
    }
}

// MARK: - Convenience Initializers

public extension IconSelectionView {
    
    
    /// Initialize with required selected icon (String instead of String?)
    init(
        selectedIcon: Binding<String>,
        onDismiss: @escaping () -> Void
    ) {
        self._selectedIcon = Binding(
            get: { selectedIcon.wrappedValue.isEmpty ? nil : selectedIcon.wrappedValue },
            set: { selectedIcon.wrappedValue = $0 ?? "" }
        )
        self.onDismiss = onDismiss
    }
}

// MARK: - Icon Selection Button

/// Standalone button component for icon selection
public struct IconSelectionButton: View {
    
    @Binding public var selectedIcon: String?
    @State private var showingIconPicker = false
    
    public let title: String
    public let placeholder: String
    
    public init(
        selectedIcon: Binding<String?>,
        title: String = "Icon",
        placeholder: String = "Choose an icon"
    ) {
        self._selectedIcon = selectedIcon
        self.title = title
        self.placeholder = placeholder
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(Typography.footnote(.medium))
                .foregroundColor(Colors.textPrimary)
            
            Button {
                showingIconPicker = true
            } label: {
                HStack {
                    if let icon = selectedIcon {
                        Image(systemName: icon)
                            .font(.title3)
                            .foregroundColor(Colors.primary)
                            .frame(width: 24, height: 24)
                        
                        Text(iconDisplayName(icon))
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textPrimary)
                    } else {
                        Image(systemName: "photo")
                            .font(.title3)
                            .foregroundColor(Colors.textTertiary)
                            .frame(width: 24, height: 24)
                        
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
        .sheet(isPresented: $showingIconPicker) {
            IconSelectionView(selectedIcon: $selectedIcon) {
                showingIconPicker = false
            }
        }
    }
    
    private func iconDisplayName(_ icon: String) -> String {
        return icon
            .replacingOccurrences(of: ".fill", with: "")
            .replacingOccurrences(of: ".", with: " ")
            .capitalized
    }
}

// MARK: - Preview

#if DEBUG
struct IconSelectionView_Previews: PreviewProvider {
    static var previews: some View {
        IconSelectionView(
            selectedIcon: .constant("heart.fill")
        ) {}
        .previewDisplayName("Icon Selection")
        
        VStack(spacing: Spacing.lg) {
            IconSelectionButton(
                selectedIcon: .constant("heart.fill"),
                title: "Metric Icon"
            )
            
            IconSelectionButton(
                selectedIcon: .constant(nil),
                title: "Choose Icon",
                placeholder: "No icon selected"
            )
        }
        .padding()
        .previewDisplayName("Icon Selection Button")
    }
}
#endif