//
//  NavigationAnimations.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

// MARK: - Navigation Transitions

/// Custom navigation transition animations
public struct NavigationTransitions {
    
    // MARK: - Transition Types
    
    public enum TransitionType {
        case slide
        case push
        case modal
        case fade
        case scale
        case flip
        case custom(AnyTransition)
    }
    
    // MARK: - Direction
    
    public enum Direction {
        case forward
        case backward
        case up
        case down
    }
    
    // MARK: - Transition Factory
    
    public static func transition(
        type: TransitionType,
        direction: Direction = .forward,
        duration: TimeInterval = Spacing.animationStandard
    ) -> AnyTransition {
        
        switch type {
        case .slide:
            return slideTransition(direction: direction)
            
        case .push:
            return pushTransition(direction: direction)
            
        case .modal:
            return modalTransition(direction: direction)
            
        case .fade:
            return fadeTransition(duration: duration)
            
        case .scale:
            return scaleTransition()
            
        case .flip:
            return flipTransition()
            
        case .custom(let transition):
            return transition
        }
    }
    
    // MARK: - Individual Transitions
    
    private static func slideTransition(direction: Direction) -> AnyTransition {
        let edge: Edge = {
            switch direction {
            case .forward: return .trailing
            case .backward: return .leading
            case .up: return .bottom
            case .down: return .top
            }
        }()
        
        return .asymmetric(
            insertion: .move(edge: edge).combined(with: .opacity),
            removal: .move(edge: edge.opposite).combined(with: .opacity)
        )
    }
    
    private static func pushTransition(direction: Direction) -> AnyTransition {
        let insertionEdge: Edge = direction == .forward ? .trailing : .leading
        let removalEdge: Edge = direction == .forward ? .leading : .trailing
        
        return .asymmetric(
            insertion: .move(edge: insertionEdge)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.95)),
            removal: .move(edge: removalEdge)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 1.05))
        )
    }
    
    private static func modalTransition(direction: Direction) -> AnyTransition {
        switch direction {
        case .up:
            return .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .bottom).combined(with: .opacity)
            )
        case .down:
            return .asymmetric(
                insertion: .move(edge: .top).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)
            )
        default:
            return .asymmetric(
                insertion: .scale(scale: 0.8).combined(with: .opacity),
                removal: .scale(scale: 1.2).combined(with: .opacity)
            )
        }
    }
    
    private static func fadeTransition(duration: TimeInterval) -> AnyTransition {
        return .opacity.animation(.easeInOut(duration: duration))
    }
    
    private static func scaleTransition() -> AnyTransition {
        return .asymmetric(
            insertion: .scale(scale: 0.8).combined(with: .opacity),
            removal: .scale(scale: 1.2).combined(with: .opacity)
        )
    }
    
    private static func flipTransition() -> AnyTransition {
        return .asymmetric(
            insertion: .opacity.combined(with: .slide),
            removal: .opacity.combined(with: .slide)
        )
    }
}

// MARK: - Edge Extension

private extension Edge {
    var opposite: Edge {
        switch self {
        case .top: return .bottom
        case .bottom: return .top
        case .leading: return .trailing
        case .trailing: return .leading
        }
    }
}

// MARK: - Navigation Gesture Recognizer

/// Custom gesture recognizer for navigation interactions
public struct NavigationGesture: UIViewRepresentable {
    
    let onSwipeBack: () -> Void
    let onLongPress: () -> Void
    
    public init(
        onSwipeBack: @escaping () -> Void = {},
        onLongPress: @escaping () -> Void = {}
    ) {
        self.onSwipeBack = onSwipeBack
        self.onLongPress = onLongPress
    }
    
    public func makeUIView(context: Context) -> NavigationGestureView {
        return NavigationGestureView(
            onSwipeBack: onSwipeBack,
            onLongPress: onLongPress
        )
    }
    
    public func updateUIView(_ uiView: NavigationGestureView, context: Context) {
        uiView.onSwipeBack = onSwipeBack
        uiView.onLongPress = onLongPress
    }
}

// MARK: - Navigation Gesture View

public class NavigationGestureView: UIView {
    
    var onSwipeBack: () -> Void
    var onLongPress: () -> Void
    
    private var panGestureRecognizer: UIPanGestureRecognizer!
    private var longPressGestureRecognizer: UILongPressGestureRecognizer!
    
    public init(
        onSwipeBack: @escaping () -> Void,
        onLongPress: @escaping () -> Void
    ) {
        self.onSwipeBack = onSwipeBack
        self.onLongPress = onLongPress
        
        super.init(frame: .zero)
        
        setupGestures()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupGestures() {
        // Pan gesture for swipe back
        panGestureRecognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan))
        panGestureRecognizer.delegate = self
        addGestureRecognizer(panGestureRecognizer)
        
        // Long press gesture for navigation menu
        longPressGestureRecognizer = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress))
        longPressGestureRecognizer.minimumPressDuration = 0.5
        longPressGestureRecognizer.delegate = self
        addGestureRecognizer(longPressGestureRecognizer)
    }
    
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)
        let velocity = gesture.velocity(in: self)
        
        switch gesture.state {
        case .ended:
            // Check if it's a valid swipe back gesture
            if translation.x > 100 && abs(translation.y) < 50 && velocity.x > 300 {
                // Provide haptic feedback
                let impact = UIImpactFeedbackGenerator(style: .medium)
                impact.impactOccurred()
                
                onSwipeBack()
            }
        default:
            break
        }
    }
    
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            // Provide haptic feedback
            let impact = UIImpactFeedbackGenerator(style: .heavy)
            impact.impactOccurred()
            
            onLongPress()
        }
    }
}

// MARK: - UIGestureRecognizerDelegate

extension NavigationGestureView: UIGestureRecognizerDelegate {
    
    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        return true
    }
    
    public override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer == panGestureRecognizer {
            // Only allow swipe back from the edge of the screen
            let location = gestureRecognizer.location(in: self)
            return location.x < 50 // Edge detection
        }
        return true
    }
}

// MARK: - Navigation Animation Modifiers

public extension View {
    
    /// Apply navigation transition animation
    func navigationTransition(
        _ type: NavigationTransitions.TransitionType,
        direction: NavigationTransitions.Direction = .forward,
        duration: TimeInterval = Spacing.animationStandard
    ) -> some View {
        self.transition(
            NavigationTransitions.transition(
                type: type,
                direction: direction,
                duration: duration
            )
        )
    }
    
    /// Add navigation gestures
    func navigationGestures(
        onSwipeBack: @escaping () -> Void = {},
        onLongPress: @escaping () -> Void = {}
    ) -> some View {
        self.background(
            NavigationGesture(
                onSwipeBack: onSwipeBack,
                onLongPress: onLongPress
            )
            .allowsHitTesting(true)
        )
    }
    
    /// Add interactive dismissal for modals
    func interactiveDismissal(
        isPresented: Binding<Bool>,
        threshold: CGFloat = 100
    ) -> some View {
        self.gesture(
            DragGesture()
                .onEnded { value in
                    if value.translation.height > threshold {
                        withAnimation(.easeOut(duration: 0.3)) {
                            isPresented.wrappedValue = false
                        }
                        
                        // Haptic feedback
                        let impact = UIImpactFeedbackGenerator(style: .light)
                        impact.impactOccurred()
                    }
                }
        )
    }
    
    /// Add spring animation to navigation
    func navigationSpring(
        response: Double = 0.6,
        dampingFraction: Double = 0.8,
        blendDuration: Double = 0.0
    ) -> some View {
        self.animation(
            .spring(response: response, dampingFraction: dampingFraction, blendDuration: blendDuration),
            value: UUID() // This forces animation updates
        )
    }
    
    /// Add parallax effect during navigation
    func navigationParallax(offset: CGFloat = 20) -> some View {
        self.modifier(ParallaxModifier(offset: offset))
    }
}

// MARK: - Parallax Modifier

private struct ParallaxModifier: ViewModifier {
    let offset: CGFloat
    @State private var dragOffset: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .offset(x: dragOffset * 0.1) // Subtle parallax effect
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation.width
                    }
                    .onEnded { _ in
                        withAnimation(.spring()) {
                            dragOffset = 0
                        }
                    }
            )
    }
}

// MARK: - Navigation Progress Indicator

/// Visual indicator for navigation progress
public struct NavigationProgressIndicator: View {
    
    let progress: Double // 0.0 to 1.0
    let color: Color
    
    public init(progress: Double, color: Color = Colors.primary) {
        self.progress = progress
        self.color = color
    }
    
    public var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Colors.borderSecondary)
                    .frame(height: 2)
                
                Rectangle()
                    .fill(color)
                    .frame(width: geometry.size.width * CGFloat(progress), height: 2)
                    .animation(.easeInOut(duration: 0.3), value: progress)
            }
        }
        .frame(height: 2)
    }
}

// MARK: - Haptic Feedback Helper

public class NavigationHaptics {
    
    public static func selectionChanged() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }
    
    public static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }
    
    public static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
    
    public static func navigationSuccess() {
        notification(.success)
    }
    
    public static func navigationError() {
        notification(.error)
    }
    
    public static func tabChange() {
        selectionChanged()
    }
    
    public static func swipeBack() {
        impact(.light)
    }
}

// MARK: - Loading States with Animation

/// Animated loading indicator for navigation transitions
public struct NavigationLoadingView: View {
    
    @State private var isAnimating = false
    let message: String
    
    public init(message: String = "Loading...") {
        self.message = message
    }
    
    public var body: some View {
        VStack(spacing: Spacing.lg) {
            // Animated loading indicator
            Circle()
                .trim(from: 0, to: 0.8)
                .stroke(
                    LinearGradient(
                        colors: [Colors.primary, Colors.primary.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .frame(width: 32, height: 32)
                .rotationEffect(.degrees(isAnimating ? 360 : 0))
                .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: isAnimating)
            
            Text(message)
                .font(Typography.callout(.medium))
                .foregroundColor(Colors.textSecondary)
                .opacity(isAnimating ? 1.0 : 0.5)
                .animation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true), value: isAnimating)
        }
        .onAppear {
            isAnimating = true
        }
        .accessibilityLabel("Loading \(message)")
    }
}

// MARK: - Preview Support

#if DEBUG
struct NavigationAnimations_Previews: PreviewProvider {
    
    @State static var showModal = false
    @State static var progress = 0.5
    
    static var previews: some View {
        VStack(spacing: Spacing.xl) {
            // Transition examples
            VStack(spacing: Spacing.md) {
                Text("Navigation Transitions")
                    .font(Typography.headline(.semibold))
                
                HStack(spacing: Spacing.md) {
                    Rectangle()
                        .fill(Colors.primary)
                        .frame(width: 50, height: 50)
                        .navigationTransition(.slide)
                    
                    Rectangle()
                        .fill(Colors.secondary)
                        .frame(width: 50, height: 50)
                        .navigationTransition(.scale)
                    
                    Rectangle()
                        .fill(Colors.tertiary)
                        .frame(width: 50, height: 50)
                        .navigationTransition(.fade)
                }
            }
            
            // Progress indicator
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Navigation Progress")
                    .font(Typography.callout(.medium))
                
                NavigationProgressIndicator(progress: progress)
            }
            
            // Loading view
            NavigationLoadingView(message: "Loading content...")
            
            Spacer()
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Navigation Animations")
    }
}
#endif