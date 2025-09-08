//
//  OnboardingMetricSelectionView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Metric selection screen for onboarding flow
public struct OnboardingMetricSelectionView: View {
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: OnboardingViewModel
    @State private var showCategories = false
    @State private var selectedCategory: MetricCategory = .recommended
    @State private var searchText = ""
    @State private var showSearch = false
    
    // Animation states
    @State private var showTitle = false
    @State private var showDescription = false
    @State private var animateCategories = false
    @State private var showMetrics = false
    
    private let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
    private let selectionFeedback = UISelectionFeedbackGenerator()
    
    // MARK: - Body
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header section
            headerSection
            
            // Content section
            ScrollView {
                VStack(spacing: Spacing.xl) {
                    // Category selection
                    categorySelectionView
                    
                    // Metrics grid
                    metricsGridView
                    
                    // Selection summary
                    selectionSummaryView
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.lg)
            }
            
            // Footer with actions
            footerSection
        }
        .onAppear {
            startAnimations()
            selectionFeedback.prepare()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Choose your metrics")
        .accessibilityHint("Select the metrics you want to track. You can choose up to 5 metrics.")
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: Spacing.md) {
            // Title
            Text("Choose Your Metrics")
                .font(Typography.title1(.bold))
                .foregroundColor(Colors.textPrimary)
                .multilineTextAlignment(.center)
                .opacity(showTitle ? 1 : 0)
                .offset(y: showTitle ? 0 : -20)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showTitle)
                .accessibilityAddTraits(.isHeader)
            
            // Description
            Text("Pick 3-5 metrics to start tracking. You can always add more later!")
                .font(Typography.body(.regular))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .opacity(showDescription ? 1 : 0)
                .offset(y: showDescription ? 0 : -10)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1), value: showDescription)
            
            // Selection counter
            selectionCounterView
                .opacity(showDescription ? 1 : 0)
                .animation(.easeOut(duration: 0.5).delay(0.2), value: showDescription)
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.md)
    }
    
    private var selectionCounterView: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0..<5, id: \.self) { index in
                Circle()
                    .fill(index < viewModel.selectedMetrics.count ? Colors.primary : Colors.border)
                    .frame(width: 8, height: 8)
                    .scaleEffect(index < viewModel.selectedMetrics.count ? 1.2 : 1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: viewModel.selectedMetrics.count)
            }
        }
    }
    
    // MARK: - Category Selection
    
    private var categorySelectionView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.md) {
                ForEach(MetricCategory.allCases, id: \.self) { category in
                    categoryButton(category)
                }
            }
            .padding(.horizontal, Spacing.xl)
        }
        .opacity(animateCategories ? 1 : 0)
        .offset(y: animateCategories ? 0 : 20)
        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.3), value: animateCategories)
    }
    
    private func categoryButton(_ category: MetricCategory) -> some View {
        Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                selectedCategory = category
            }
            impactFeedback.impactOccurred()
        } label: {
            VStack(spacing: Spacing.xs) {
                Image(systemName: category.icon)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(selectedCategory == category ? Colors.onPrimary : Colors.textSecondary)
                
                Text(category.name)
                    .font(Typography.caption1(.medium))
                    .foregroundColor(selectedCategory == category ? Colors.onPrimary : Colors.textSecondary)
            }
            .frame(width: 80, height: 60)
            .background(
                RoundedRectangle(cornerRadius: Spacing.radiusMD)
                    .fill(selectedCategory == category ? Colors.primary : Colors.surfaceSecondary)
            )
            .scaleEffect(selectedCategory == category ? 1.05 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selectedCategory)
        }
        .accessibilityLabel(category.name)
        .accessibilityHint("Double tap to show \(category.name.lowercased()) metrics")
        .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
    }
    
    // MARK: - Helper Methods
    
    private func isMetricSelected(_ metric: DefaultMetric) -> Bool {
        // Map DefaultMetric to OnboardingMetric based on name/type
        if let onboardingMetric = mapToOnboardingMetric(metric) {
            return viewModel.selectedMetrics.contains(onboardingMetric)
        }
        return false
    }
    
    private func mapToOnboardingMetric(_ metric: DefaultMetric) -> OnboardingMetric? {
        switch metric.name.lowercased() {
        case "mood": return .mood
        case "energy level", "energy": return .energy
        case "water intake", "water": return .water
        case "exercise": return .exercise
        case "sleep duration", "sleep": return .sleep
        case "stress": return .stress
        case "productivity": return .productivity
        case "gratitude": return .gratitude
        case "social time": return .socialTime
        case "screen time": return .screenTime
        default: return nil
        }
    }
    
    private func convertToDefaultMetric(_ onboardingMetric: OnboardingMetric) -> DefaultMetric? {
        // Find matching DefaultMetric from the available templates
        return DefaultMetric.allTemplates.first { defaultMetric in
            mapToOnboardingMetric(defaultMetric) == onboardingMetric
        }
    }
    
    // MARK: - Metrics Grid
    
    private var metricsGridView: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: Spacing.md),
            GridItem(.flexible(), spacing: Spacing.md)
        ], spacing: Spacing.md) {
            ForEach(filteredMetrics.indices, id: \.self) { index in
                metricCard(filteredMetrics[index], index: index)
            }
        }
        .opacity(showMetrics ? 1 : 0)
        .animation(.easeOut(duration: 0.5), value: showMetrics)
    }
    
    private func metricCard(_ metric: DefaultMetric, index: Int) -> some View {
        let isSelected = isMetricSelected(metric)
        let canSelect = viewModel.selectedMetrics.count < 5 || isSelected
        
        return Button(action: {
            handleMetricTap(metric, canSelect: canSelect)
        }) {
            metricCardContent(metric, isSelected: isSelected, canSelect: canSelect)
        }
    }
    
    private func handleMetricTap(_ metric: DefaultMetric, canSelect: Bool) {
        guard canSelect else {
            // Provide haptic feedback for limit reached
            let notificationFeedback = UINotificationFeedbackGenerator()
            notificationFeedback.notificationOccurred(.warning)
            return
        }
        
        if let onboardingMetric = mapToOnboardingMetric(metric) {
            let isCurrentlySelected = viewModel.selectedMetrics.contains(onboardingMetric)
            
            // Provide haptic feedback
            if isCurrentlySelected {
                let selectionFeedback = UISelectionFeedbackGenerator()
                selectionFeedback.selectionChanged()
            } else {
                let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                impactFeedback.impactOccurred()
            }
            
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                viewModel.toggleMetric(onboardingMetric)
            }
        }
    }
    
    private func metricCardContent(_ metric: DefaultMetric, isSelected: Bool, canSelect: Bool) -> some View {
        MLCard(
            style: isSelected ? .elevated : .outlined,
            size: .medium,
            onTap: nil
        ) {
            VStack(spacing: Spacing.sm) {
                // Icon with colored background
                ZStack {
                    Circle()
                        .fill(Color(hex: metric.colorHex).opacity(0.2))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: metric.iconName)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(Color(hex: metric.colorHex))
                }
                
                // Metric name
                Text(metric.name)
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                // Short description
                Text(metric.description)
                    .font(Typography.caption2(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                Spacer(minLength: 0)
                
                // Selection indicator
                if isSelected {
                    HStack {
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Colors.primary)
                    }
                }
            }
            .frame(height: 120)
        }
        .scaleEffect(isSelected ? 1.02 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: Spacing.radiusMD)
                .strokeBorder(
                    isSelected ? Colors.primary : Color.clear,
                    lineWidth: 2
                )
        )
        .opacity(canSelect ? 1.0 : 0.6)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isSelected)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(metric.name)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityHint(canSelect ? "Double tap to \(isSelected ? "deselect" : "select")" : "Selection limit reached")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    
    // MARK: - Selection Summary
    
    private var selectionSummaryView: some View {
        Group {
            if !viewModel.selectedMetrics.isEmpty {
                VStack(spacing: Spacing.md) {
                    Text("Your Selected Metrics")
                        .font(Typography.headline(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: 3), spacing: Spacing.xs) {
                        ForEach(Array(viewModel.selectedMetrics), id: \.self) { onboardingMetric in
                            if let defaultMetric = convertToDefaultMetric(onboardingMetric) {
                                selectedMetricChip(defaultMetric)
                            }
                        }
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .bottom).combined(with: .opacity)
                ))
            }
        }
    }
    
    private func selectedMetricChip(_ metric: DefaultMetric) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: metric.iconName)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Color(hex: metric.colorHex))
            
            Text(metric.name)
                .font(Typography.caption1(.medium))
                .foregroundColor(Colors.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Spacing.radiusSM)
                .fill(Color(hex: metric.colorHex).opacity(0.1))
        )
    }
    
    // MARK: - Footer Section
    
    private var footerSection: some View {
        VStack(spacing: Spacing.md) {
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(Typography.footnote(.medium))
                    .foregroundColor(Colors.error)
                    .multilineTextAlignment(.center)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            
            HStack(spacing: Spacing.lg) {
                // Back button
                MLButton.secondary(
                    "Back",
                    icon: "arrow.left"
                ) {
                    viewModel.previousStep()
                }
                .frame(maxWidth: .infinity)
                
                // Next button
                MLButton.primary(
                    viewModel.selectedMetrics.isEmpty ? "Skip" : "Continue",
                    icon: "arrow.right",
                    isLoading: viewModel.isLoading,
                    isDisabled: viewModel.selectedMetrics.isEmpty
                ) {
                    if viewModel.selectedMetrics.isEmpty {
                        viewModel.skipStep()
                    } else {
                        viewModel.nextStep()
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.lg)
        .background(
            Rectangle()
                .fill(Colors.background)
                .shadow(.medium)
        )
    }
    
    // MARK: - Computed Properties
    
    private var filteredMetrics: [DefaultMetric] {
        let categoryMetrics = selectedCategory.metrics
        
        if searchText.isEmpty {
            return categoryMetrics
        } else {
            return categoryMetrics.filter { metric in
                metric.name.localizedCaseInsensitiveContains(searchText) ||
                metric.description.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    // MARK: - Animation Methods
    
    private func startAnimations() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showTitle = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            showDescription = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            animateCategories = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            showMetrics = true
        }
    }
}

// MARK: - Metric Categories

private enum MetricCategory: String, CaseIterable {
    case recommended = "recommended"
    case popular = "popular"
    case health = "health"
    case wellness = "wellness"
    case all = "all"
    
    var name: String {
        switch self {
        case .recommended: return "Recommended"
        case .popular: return "Popular"
        case .health: return "Health"
        case .wellness: return "Wellness"
        case .all: return "All"
        }
    }
    
    var icon: String {
        switch self {
        case .recommended: return "star.fill"
        case .popular: return "flame.fill"
        case .health: return "heart.fill"
        case .wellness: return "leaf.fill"
        case .all: return "grid.circle.fill"
        }
    }
    
    var metrics: [DefaultMetric] {
        switch self {
        case .recommended: return DefaultMetric.recommended
        case .popular: return DefaultMetric.popular
        case .health: return DefaultMetric.health
        case .wellness: return DefaultMetric.wellness
        case .all: return DefaultMetric.allCases
        }
    }
}

// MARK: - Preview

#if DEBUG
struct OnboardingMetricSelectionView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            OnboardingMetricSelectionView(viewModel: OnboardingViewModel())
        }
        .previewDisplayName("Metric Selection")
        
        NavigationView {
            OnboardingMetricSelectionView(viewModel: OnboardingViewModel())
        }
        .preferredColorScheme(.dark)
        .previewDisplayName("Metric Selection - Dark")
    }
}
#endif