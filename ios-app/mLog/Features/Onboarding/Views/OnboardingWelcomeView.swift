//
//  OnboardingWelcomeView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Welcome screen for onboarding flow with animations and value proposition
public struct OnboardingWelcomeView: View {
    
    // MARK: - Properties
    
    @ObservedObject var viewModel: OnboardingViewModel
    @State private var showAnimation = false
    @State private var showContent = false
    @State private var currentFeatureIndex = 0
    
    // MARK: - Animation Properties
    
    @State private var logoScale: CGFloat = 0.8
    @State private var logoOpacity: Double = 0.0
    @State private var titleOffset: CGFloat = 50
    @State private var subtitleOffset: CGFloat = 30
    @State private var featuresOffset: CGFloat = 40
    
    private let timer = Timer.publish(every: 3.0, on: .main, in: .common).autoconnect()
    
    // MARK: - Body
    
    public var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background gradient
                backgroundGradient
                
                ScrollView {
                    VStack(spacing: Spacing.xxxl) {
                        // Logo and title section
                        logoTitleSection
                        
                        // Features section
                        featuresSection
                        
                        // CTA section
                        ctaSection
                    }
                    .padding(.horizontal, Spacing.xl)
                    .padding(.vertical, Spacing.xxl)
                    .frame(minHeight: geometry.size.height)
                }
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .onAppear {
            startAnimations()
        }
        .onReceive(timer) { _ in
            withAnimation(.easeInOut(duration: 0.5)) {
                currentFeatureIndex = (currentFeatureIndex + 1) % features.count
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Welcome to mLog")
        .accessibilityHint("The personal logging app. Swipe to hear about features.")
    }
    
    // MARK: - Background
    
    private var backgroundGradient: some View {
        LinearGradient(
            colors: [
                Colors.primary.opacity(0.1),
                Colors.secondary.opacity(0.05),
                Colors.background
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    // MARK: - Logo and Title Section
    
    private var logoTitleSection: some View {
        VStack(spacing: Spacing.xl) {
            // Animated logo
            logoView
            
            // Title and subtitle
            titleSubtitleView
        }
        .padding(.top, Spacing.xxxl)
    }
    
    private var logoView: some View {
        ZStack {
            // Background circle with subtle animation
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Colors.primary.opacity(0.2), Colors.secondary.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 120, height: 120)
                .scaleEffect(showAnimation ? 1.1 : 1.0)
                .animation(
                    .easeInOut(duration: 2.0)
                    .repeatForever(autoreverses: true),
                    value: showAnimation
                )
            
            // App icon/logo
            Image(systemName: "chart.line.uptrend.xyaxis.circle.fill")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Colors.primary, Colors.secondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .scaleEffect(logoScale)
                .opacity(logoOpacity)
                .animation(.spring(response: 0.8, dampingFraction: 0.6), value: logoScale)
                .animation(.easeOut(duration: 0.8), value: logoOpacity)
        }
    }
    
    private var titleSubtitleView: some View {
        VStack(spacing: Spacing.md) {
            Text("Welcome to mLog")
                .font(Typography.display(.bold))
                .foregroundColor(Colors.textPrimary)
                .multilineTextAlignment(.center)
                .offset(y: titleOffset)
                .opacity(showContent ? 1 : 0)
                .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.3), value: titleOffset)
                .animation(.easeOut(duration: 0.8).delay(0.3), value: showContent)
            
            Text("Your personal journey tracker")
                .font(Typography.title3(.medium))
                .foregroundColor(Colors.textSecondary)
                .multilineTextAlignment(.center)
                .offset(y: subtitleOffset)
                .opacity(showContent ? 1 : 0)
                .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.5), value: subtitleOffset)
                .animation(.easeOut(duration: 0.8).delay(0.5), value: showContent)
        }
    }
    
    // MARK: - Features Section
    
    private var featuresSection: some View {
        VStack(spacing: Spacing.xl) {
            // Rotating feature highlights
            rotatingFeaturesView
            
            // Static feature grid
            featuresGridView
        }
        .offset(y: featuresOffset)
        .opacity(showContent ? 1 : 0)
        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.7), value: featuresOffset)
        .animation(.easeOut(duration: 0.8).delay(0.7), value: showContent)
    }
    
    private var rotatingFeaturesView: some View {
        VStack(spacing: Spacing.md) {
            Text("Why mLog?")
                .font(Typography.title2(.semibold))
                .foregroundColor(Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            
            // Rotating feature highlight
            MLCard(style: .filled, size: .large) {
                HStack(spacing: Spacing.lg) {
                    Image(systemName: features[currentFeatureIndex].icon)
                        .font(.system(size: 32, weight: .medium))
                        .foregroundColor(Colors.primary)
                        .frame(width: 40, height: 40)
                    
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(features[currentFeatureIndex].title)
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                        
                        Text(features[currentFeatureIndex].description)
                            .font(Typography.body(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                    
                    Spacer()
                }
            }
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
            .id(currentFeatureIndex)
        }
    }
    
    private var featuresGridView: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: Spacing.md),
            GridItem(.flexible(), spacing: Spacing.md)
        ], spacing: Spacing.md) {
            ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                featureCard(feature: feature, index: index)
            }
        }
    }
    
    private func featureCard(feature: Feature, index: Int) -> some View {
        MLCard(style: .outlined, size: .small) {
            VStack(spacing: Spacing.sm) {
                Image(systemName: feature.icon)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(Colors.primary)
                    .frame(height: 24)
                
                Text(feature.title)
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 80)
        }
        .scaleEffect(showContent ? 1 : 0.8)
        .opacity(showContent ? 1 : 0)
        .animation(
            .spring(response: 0.6, dampingFraction: 0.8)
            .delay(Double(index) * 0.1 + 1.0),
            value: showContent
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(feature.title)
        .accessibilityValue(feature.description)
    }
    
    // MARK: - CTA Section
    
    private var ctaSection: some View {
        VStack(spacing: Spacing.lg) {
            Text("Ready to start your journey?")
                .font(Typography.title3(.medium))
                .foregroundColor(Colors.textPrimary)
                .multilineTextAlignment(.center)
            
            MLButton.primary(
                "Get Started",
                icon: "arrow.right",
                isLoading: viewModel.isLoading
            ) {
                viewModel.nextStep()
            }
            .scaleEffect(showContent ? 1 : 0.9)
            .opacity(showContent ? 1 : 0)
            .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(1.2), value: showContent)
            
            // Optional skip button for return users
            if viewModel.canSkipStep {
                MLButton.link("Skip for now") {
                    viewModel.skipStep()
                }
                .opacity(showContent ? 0.7 : 0)
                .animation(.easeOut(duration: 0.5).delay(1.5), value: showContent)
            }
        }
        .padding(.bottom, Spacing.xl)
    }
    
    // MARK: - Animation Methods
    
    private func startAnimations() {
        // Start logo animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            logoScale = 1.0
            logoOpacity = 1.0
            showAnimation = true
        }
        
        // Start content animations
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            titleOffset = 0
            subtitleOffset = 0
            featuresOffset = 0
            showContent = true
        }
    }
    
    // MARK: - Feature Data
    
    private let features: [Feature] = [
        Feature(
            title: "Track What Matters",
            description: "Log mood, energy, habits, and more with customizable metrics",
            icon: "chart.line.uptrend.xyaxis"
        ),
        Feature(
            title: "Quick & Easy",
            description: "Log entries in seconds with intuitive, gesture-based input",
            icon: "hand.tap"
        ),
        Feature(
            title: "Discover Patterns",
            description: "Gain insights into your patterns and trends over time",
            icon: "brain.head.profile"
        ),
        Feature(
            title: "Privacy First",
            description: "Your data stays on your device. No accounts required to start",
            icon: "lock.shield"
        ),
        Feature(
            title: "Beautiful Design",
            description: "Enjoy a clean, accessible interface designed for daily use",
            icon: "paintpalette"
        ),
        Feature(
            title: "Always Available",
            description: "Works offline and syncs seamlessly when you're ready",
            icon: "icloud"
        )
    ]
}

// MARK: - Feature Model

private struct Feature {
    let title: String
    let description: String
    let icon: String
}

// MARK: - Preview

#if DEBUG
struct OnboardingWelcomeView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            OnboardingWelcomeView(viewModel: OnboardingViewModel())
        }
        .previewDisplayName("Welcome Screen")
        
        NavigationView {
            OnboardingWelcomeView(viewModel: OnboardingViewModel())
        }
        .preferredColorScheme(.dark)
        .previewDisplayName("Welcome Screen - Dark Mode")
    }
}
#endif