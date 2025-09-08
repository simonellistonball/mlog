//
//  NavigationStackView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// iOS 16+ NavigationStack with fallback to NavigationView for older versions
/// Provides a unified navigation interface with proper state management
@available(iOS 13.0, *)
public struct NavigationStackView<Content: View>: View {
    
    // MARK: - Properties
    
    private let tab: AppTab
    private let content: () -> Content
    
    @EnvironmentObject private var navigationCoordinator: NavigationCoordinator
    @Environment(\.colorScheme) private var colorScheme
    
    // MARK: - State
    
    @State private var isAnimating = false
    
    // MARK: - Initialization
    
    public init(tab: AppTab, @ViewBuilder content: @escaping () -> Content) {
        self.tab = tab
        self.content = content
    }
    
    // MARK: - Body
    
    public var body: some View {
        if #available(iOS 16.0, *) {
            // iOS 16+: Use NavigationStack
            navigationStack
        } else {
            // iOS 13-15: Use NavigationView
            navigationView
        }
    }
    
    // MARK: - iOS 16+ NavigationStack
    
    @available(iOS 16.0, *)
    @ViewBuilder
    private var navigationStack: some View {
        NavigationStack(path: Binding<[NavigationDestination]>(
            get: {
                // Filter navigation path for current tab
                guard navigationCoordinator.navigationState.currentTab == tab else {
                    return []
                }
                return navigationCoordinator.navigationState.navigationPath
            },
            set: { newPath in
                // Only update if this is the current tab
                guard navigationCoordinator.navigationState.currentTab == tab else { return }
                navigationCoordinator.navigationState.navigationPath = newPath
            }
        )) {
            content()
                .navigationBarTitleDisplayMode(.automatic)
                .toolbarBackground(Colors.surface, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .navigationDestination(for: NavigationDestination.self) { destination in
                    NavigationDestinationView(destination: destination)
                        .transition(navigationTransition)
                        .animation(.easeInOut(duration: Spacing.animationStandard), value: isAnimating)
                }
        }
    }
    
    // MARK: - iOS 13-15 NavigationView Fallback
    
    @ViewBuilder
    private var navigationView: some View {
        NavigationView {
            ZStack {
                content()
                    .navigationBarTitleDisplayMode(.automatic)
                
                // Handle navigation programmatically for older iOS versions
                if let destination = currentDestination {
                    NavigationLink(
                        destination: NavigationDestinationView(destination: destination)
                            .transition(navigationTransition),
                        isActive: .constant(true)
                    ) {
                        EmptyView()
                    }
                    .hidden()
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onChange(of: navigationCoordinator.navigationState.navigationPath) { _ in
            // Handle navigation changes for iOS 13-15
            updateNavigationState()
        }
    }
    
    // MARK: - Computed Properties
    
    private var currentDestination: NavigationDestination? {
        guard navigationCoordinator.navigationState.currentTab == tab else { return nil }
        return navigationCoordinator.navigationState.navigationPath.last
    }
    
    private var navigationTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }
    
    // MARK: - Helper Methods
    
    private func updateNavigationState() {
        withAnimation(.easeInOut(duration: Spacing.animationStandard)) {
            isAnimating.toggle()
        }
        
        // Reset animation state after transition
        DispatchQueue.main.asyncAfter(deadline: .now() + Spacing.animationStandard) {
            isAnimating = false
        }
    }
}

// MARK: - Navigation Bar Styling

public extension NavigationStackView {
    
    /// Apply custom navigation bar styling
    func navigationBarStyle() -> some View {
        self
            .accentColor(Colors.primary)
            .foregroundColor(Colors.textPrimary)
    }
    
    /// Configure navigation bar appearance
    func setupNavigationBarAppearance() {
        // Standard appearance
        let standardAppearance = UINavigationBarAppearance()
        standardAppearance.configureWithOpaqueBackground()
        standardAppearance.backgroundColor = UIColor(Colors.surface)
        standardAppearance.titleTextAttributes = [
            .foregroundColor: UIColor(Colors.textPrimary),
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        standardAppearance.largeTitleTextAttributes = [
            .foregroundColor: UIColor(Colors.textPrimary),
            .font: UIFont.systemFont(ofSize: 34, weight: .bold)
        ]
        
        // Scrolled appearance
        let scrolledAppearance = UINavigationBarAppearance()
        scrolledAppearance.configureWithOpaqueBackground()
        scrolledAppearance.backgroundColor = UIColor(Colors.surface.opacity(0.95))
        scrolledAppearance.titleTextAttributes = standardAppearance.titleTextAttributes
        
        // Apply appearance
        UINavigationBar.appearance().standardAppearance = standardAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = scrolledAppearance
        UINavigationBar.appearance().compactAppearance = standardAppearance
        
        // Tint color
        UINavigationBar.appearance().tintColor = UIColor(Colors.primary)
    }
}

// MARK: - Navigation Gestures

public extension NavigationStackView {
    
    /// Enable custom navigation gestures
    func navigationGestures() -> some View {
        self
            .gesture(
                // Swipe back gesture
                DragGesture()
                    .onEnded { value in
                        if value.translation.width > 100 && abs(value.translation.height) < 50 {
                            // Swipe right to go back
                            navigationCoordinator.navigationState.navigateBack()
                        }
                    }
            )
    }
    
    /// Enable keyboard shortcuts for navigation
    func navigationKeyboardShortcuts() -> some View {
        if #available(iOS 17.0, *) {
            return self
                .onKeyPress(.leftArrow, phases: .down) { _ in
                    navigationCoordinator.navigationState.navigateBack()
                    return .handled
                }
                .onKeyPress(.rightArrow, phases: .down) { _ in
                    navigationCoordinator.navigationState.navigateToRoot()
                    return .handled
                }
        } else {
            return self
        }
    }
}

// MARK: - Accessibility Support

public extension NavigationStackView {
    
    /// Configure navigation accessibility
    func navigationAccessibility() -> some View {
        self
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Navigation for \(tab.title)")
            .accessibilityHint("Navigate through \(tab.title) content")
    }
    
    /// Add VoiceOver navigation announcements
    func voiceOverAnnouncements() -> some View {
        self
            .onReceive(navigationCoordinator.$navigationState) { state in
                // Announce navigation changes to VoiceOver
                if state.currentTab == tab && !state.navigationPath.isEmpty {
                    let destination = state.navigationPath.last
                    announceNavigationChange(to: destination)
                }
            }
    }
    
    private func announceNavigationChange(to destination: NavigationDestination?) {
        guard let destination = destination else { return }
        
        let announcement: String
        switch destination {
        case .metricDetail(_):
            announcement = "Navigated to metric details"
        case .entryDetail(_):
            announcement = "Navigated to entry details"
        case .settings:
            announcement = "Navigated to settings"
        case .analytics:
            announcement = "Navigated to analytics"
        case .logging:
            announcement = "Navigated to logging"
        case .onboarding:
            announcement = "Navigated to onboarding"
        case .guestDashboard:
            announcement = "Navigated to dashboard"
        }
        
        // Post accessibility announcement
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            UIAccessibility.post(notification: .screenChanged, argument: announcement)
        }
    }
}

// MARK: - Performance Optimizations

public extension NavigationStackView {
    
    /// Enable lazy navigation loading
    func lazyNavigation() -> some View {
        self
            .onAppear {
                // Pre-warm frequently accessed destinations
                preloadDestinations()
            }
    }
    
    private func preloadDestinations() {
        // Pre-load common destinations for better performance
        switch tab {
        case .log:
            // Pre-load logging components
            break
        case .insights:
            // Pre-load analytics components
            break
        case .metrics:
            // Pre-load metrics components
            break
        case .settings:
            // Pre-load settings components
            break
        }
    }
}

// MARK: - Preview Support

#if DEBUG
struct NavigationStackView_Previews: PreviewProvider {
    
    @StateObject static var coordinator = NavigationCoordinator()
    
    static var previews: some View {
        Group {
            // iPhone Preview
            NavigationStackView(tab: .log) {
                VStack {
                    Text("Log Content")
                    Button("Navigate to Metric") {
                        coordinator.navigationState.navigate(to: .metricDetail("test"))
                    }
                }
            }
            .environmentObject(coordinator)
            .previewDevice("iPhone 15 Pro")
            .previewDisplayName("iPhone")
            
            // iPad Preview
            NavigationStackView(tab: .insights) {
                Text("Insights Content")
            }
            .environmentObject(coordinator)
            .previewDevice("iPad Pro (12.9-inch) (6th generation)")
            .previewDisplayName("iPad")
        }
    }
}
#endif