//
//  MLLoadingView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// Loading view components for the mLog design system
public struct MLLoadingView: View {
    
    // MARK: - Loading Style
    
    public enum Style {
        case spinner
        case dots
        case pulse
        case skeleton
        
        var animationDuration: TimeInterval {
            switch self {
            case .spinner:
                return 1.0
            case .dots:
                return 1.2
            case .pulse:
                return 2.0
            case .skeleton:
                return 1.5
            }
        }
    }
    
    // MARK: - Loading Size
    
    public enum Size {
        case small
        case medium
        case large
        case custom(CGFloat)
        
        var value: CGFloat {
            switch self {
            case .small: return 20
            case .medium: return 32
            case .large: return 44
            case .custom(let size): return size
            }
        }
    }
    
    // MARK: - Properties
    
    private let style: Style
    private let size: Size
    private let color: Color
    private let message: String?
    
    // MARK: - Initialization
    
    public init(
        style: Style = .spinner,
        size: Size = .medium,
        color: Color = Colors.primary,
        message: String? = nil
    ) {
        self.style = style
        self.size = size
        self.color = color
        self.message = message
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(spacing: Spacing.md) {
            loadingView
            
            if let message = message {
                Text(message)
                    .font(Typography.callout(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityLabel("Loading")
        .accessibilityValue(message ?? "Please wait")
    }
    
    // MARK: - Loading Views
    
    @ViewBuilder
    private var loadingView: some View {
        switch style {
        case .spinner:
            spinnerView
        case .dots:
            dotsView
        case .pulse:
            pulseView
        case .skeleton:
            skeletonView
        }
    }
    
    // MARK: - Spinner View
    
    private var spinnerView: some View {
        ProgressView()
            .progressViewStyle(CircularProgressViewStyle(tint: color))
            .scaleEffect(size.value / 32) // Scale based on medium size
    }
    
    // MARK: - Dots View
    
    private var dotsView: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(color)
                    .frame(width: size.value / 3, height: size.value / 3)
                    .scaleEffect(animatingDot == index ? 1.2 : 0.8)
                    .opacity(animatingDot == index ? 1.0 : 0.5)
            }
        }
        .onAppear {
            startDotsAnimation()
        }
    }
    
    @State private var animatingDot = 0
    
    private func startDotsAnimation() {
        withAnimation(
            .easeInOut(duration: 0.4)
            .repeatForever(autoreverses: false)
        ) {
            Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
                animatingDot = (animatingDot + 1) % 3
            }
        }
    }
    
    // MARK: - Pulse View
    
    private var pulseView: some View {
        Circle()
            .fill(color)
            .frame(width: size.value, height: size.value)
            .scaleEffect(pulsing ? 1.2 : 0.8)
            .opacity(pulsing ? 0.3 : 1.0)
            .onAppear {
                withAnimation(
                    .easeInOut(duration: style.animationDuration)
                    .repeatForever(autoreverses: true)
                ) {
                    pulsing = true
                }
            }
    }
    
    @State private var pulsing = false
    
    // MARK: - Skeleton View
    
    private var skeletonView: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(0..<3) { index in
                RoundedRectangle(cornerRadius: Spacing.radiusSM)
                    .fill(skeletonGradient)
                    .frame(height: 12)
                    .frame(maxWidth: CGFloat.random(in: 0.6...1.0) * size.value * 4)
                    .offset(x: skeletonOffset)
            }
        }
        .onAppear {
            startSkeletonAnimation()
        }
    }
    
    @State private var skeletonOffset: CGFloat = -200
    
    private var skeletonGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: Colors.surfaceSecondary, location: 0.0),
                .init(color: Colors.surfaceTertiary, location: 0.5),
                .init(color: Colors.surfaceSecondary, location: 1.0)
            ]),
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    private func startSkeletonAnimation() {
        withAnimation(
            .linear(duration: style.animationDuration)
            .repeatForever(autoreverses: false)
        ) {
            skeletonOffset = 200
        }
    }
}

// MARK: - Full Screen Loading Overlay

public struct MLLoadingOverlay: View {
    
    private let isVisible: Bool
    private let style: MLLoadingView.Style
    private let message: String?
    private let allowsUserInteraction: Bool
    
    public init(
        isVisible: Bool,
        style: MLLoadingView.Style = .spinner,
        message: String? = nil,
        allowsUserInteraction: Bool = false
    ) {
        self.isVisible = isVisible
        self.style = style
        self.message = message
        self.allowsUserInteraction = allowsUserInteraction
    }
    
    public var body: some View {
        if isVisible {
            ZStack {
                // Background overlay
                Colors.background
                    .opacity(0.8)
                    .ignoresSafeArea()
                    .allowsHitTesting(!allowsUserInteraction)
                
                // Loading content
                MLLoadingView(
                    style: style,
                    size: .large,
                    message: message
                )
                .padding(Spacing.xl)
                .background(
                    RoundedRectangle(cornerRadius: Spacing.radiusLG)
                        .fill(Colors.surface)
                        .shadow(.medium)
                )
            }
            .zIndex(Spacing.ZIndex.overlay.value)
            .transition(.opacity.animation(.easeInOut(duration: 0.3)))
        }
    }
}

// MARK: - Skeleton Views for Content Loading

public struct MLSkeletonCard: View {
    
    private let animated: Bool
    
    public init(animated: Bool = true) {
        self.animated = animated
    }
    
    public var body: some View {
        MLCard(style: .outlined) {
            VStack(alignment: .leading, spacing: Spacing.md) {
                // Title skeleton
                RoundedRectangle(cornerRadius: Spacing.radiusXS)
                    .fill(skeletonColor)
                    .frame(height: 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(width: CGFloat.random(in: 0.6...0.9) * 200)
                
                // Subtitle skeleton
                RoundedRectangle(cornerRadius: Spacing.radiusXS)
                    .fill(skeletonColor)
                    .frame(height: 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(width: CGFloat.random(in: 0.4...0.7) * 200)
                
                // Content skeletons
                VStack(spacing: Spacing.xs) {
                    ForEach(0..<2) { _ in
                        RoundedRectangle(cornerRadius: Spacing.radiusXS)
                            .fill(skeletonColor)
                            .frame(height: 14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(width: CGFloat.random(in: 0.5...0.95) * 200)
                    }
                }
            }
        }
        .redacted(reason: animated ? .placeholder : [])
        .onAppear {
            if animated {
                startShimmerAnimation()
            }
        }
    }
    
    private var skeletonColor: Color {
        Colors.surfaceSecondary
    }
    
    @State private var shimmerOffset: CGFloat = -200
    
    private func startShimmerAnimation() {
        withAnimation(
            .linear(duration: 1.5)
            .repeatForever(autoreverses: false)
        ) {
            shimmerOffset = 200
        }
    }
}

public struct MLSkeletonText: View {
    
    private let lines: Int
    private let animated: Bool
    
    public init(lines: Int = 3, animated: Bool = true) {
        self.lines = lines
        self.animated = animated
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(0..<lines, id: \.self) { index in
                RoundedRectangle(cornerRadius: Spacing.radiusXS)
                    .fill(Colors.surfaceSecondary)
                    .frame(height: 16)
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .frame(
                        width: index == lines - 1 
                            ? CGFloat.random(in: 0.4...0.7) * 200 
                            : CGFloat.random(in: 0.8...1.0) * 200
                    )
            }
        }
        .redacted(reason: animated ? .placeholder : [])
    }
}

// MARK: - Convenience Extensions

public extension View {
    
    /// Add a loading overlay to any view
    func loadingOverlay(
        isVisible: Bool,
        style: MLLoadingView.Style = .spinner,
        message: String? = nil,
        allowsUserInteraction: Bool = false
    ) -> some View {
        self.overlay(
            MLLoadingOverlay(
                isVisible: isVisible,
                style: style,
                message: message,
                allowsUserInteraction: allowsUserInteraction
            )
        )
    }
    
    /// Show skeleton loading state
    func skeleton(
        when condition: Bool,
        animated: Bool = true
    ) -> some View {
        self.redacted(reason: condition && animated ? .placeholder : [])
    }
}

// MARK: - Preview Support

#if DEBUG
struct MLLoadingView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: Spacing.xl) {
            // Different loading styles
            HStack(spacing: Spacing.xl) {
                MLLoadingView(style: .spinner, message: "Loading...")
                MLLoadingView(style: .dots, message: "Processing...")
                MLLoadingView(style: .pulse, message: "Saving...")
            }
            
            // Skeleton examples
            VStack(spacing: Spacing.md) {
                MLSkeletonCard()
                MLSkeletonText(lines: 4)
            }
            
            // Loading overlay example
            MLCard(style: .elevated) {
                VStack {
                    Text("Content behind overlay")
                        .font(Typography.headline(.medium))
                    Text("This content is covered by the loading overlay")
                        .font(Typography.body(.regular))
                        .foregroundColor(Colors.textSecondary)
                }
            }
            .loadingOverlay(isVisible: true, message: "Loading data...")
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Loading Components")
    }
}
#endif