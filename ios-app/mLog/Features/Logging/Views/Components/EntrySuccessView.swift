//
//  EntrySuccessView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for showing entry logging success with celebratory animations
public struct EntrySuccessView: View {
    
    // MARK: - Properties
    
    let successState: SuccessState
    let onDismiss: () -> Void
    
    // MARK: - Animation State
    
    @State private var showCheckmark = false
    @State private var showContent = false
    @State private var showParticles = false
    @State private var pulseScale: CGFloat = 1.0
    @State private var particles: [Particle] = []
    
    // MARK: - Configuration
    
    private let animationDuration: Double = 0.6
    private let particleCount = 12
    private let autoHideDelay: Double = 2.5
    
    // MARK: - Body
    
    public var body: some View {
        ZStack {
            // Semi-transparent background
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }
            
            // Success content
            successCard
                .scaleEffect(showContent ? 1.0 : 0.8)
                .opacity(showContent ? 1.0 : 0.0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showContent)
            
            // Particle effects
            particleOverlay
        }
        .onAppear {
            startAnimationSequence()
        }
    }
    
    // MARK: - Success Card
    
    @ViewBuilder
    private var successCard: some View {
        VStack(spacing: Spacing.lg) {
            // Checkmark with pulse animation
            ZStack {
                Circle()
                    .fill(Colors.success.opacity(0.2))
                    .frame(width: 100, height: 100)
                    .scaleEffect(pulseScale)
                    .animation(
                        .easeInOut(duration: 1.0).repeatForever(autoreverses: true),
                        value: pulseScale
                    )
                
                Circle()
                    .fill(Colors.success)
                    .frame(width: 80, height: 80)
                
                Image(systemName: "checkmark")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                    .scaleEffect(showCheckmark ? 1.0 : 0.0)
                    .animation(
                        .spring(response: 0.5, dampingFraction: 0.6).delay(0.1),
                        value: showCheckmark
                    )
            }
            
            // Success message
            VStack(spacing: Spacing.sm) {
                Text("Entry Logged!")
                    .font(Typography.title2(.bold))
                    .foregroundColor(Colors.textPrimary)
                
                Text(successState.displayMessage)
                    .font(Typography.callout(.medium))
                    .foregroundColor(Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            
            // Entry details
            entryDetails
                .opacity(showContent ? 1.0 : 0.0)
                .animation(.easeInOut.delay(0.3), value: showContent)
        }
        .padding(Spacing.xl)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Spacing.radiusLG))
        .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(Typography.callout(.medium))
                    .foregroundColor(Colors.textTertiary)
                    .padding(Spacing.sm)
                    .background(Circle().fill(Colors.surfaceSecondary))
            }
            .opacity(showContent ? 1.0 : 0.0)
            .animation(.easeInOut.delay(0.5), value: showContent)
            .offset(x: -Spacing.md, y: Spacing.md)
        }
    }
    
    // MARK: - Entry Details
    
    @ViewBuilder
    private var entryDetails: some View {
        VStack(spacing: Spacing.md) {
            Divider()
                .background(Colors.border)
            
            HStack {
                // Metric info
                HStack(spacing: Spacing.sm) {
                    Image(systemName: successState.metric.displayIcon)
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.color(for: successState.metric.type))
                    
                    Text(successState.metric.name)
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                }
                
                Spacer()
                
                // Entry value
                Text(successState.entry.displayString(using: successState.metric))
                    .font(Typography.callout(.semibold))
                    .foregroundColor(Colors.textPrimary)
            }
            
            // Timestamp
            HStack {
                Image(systemName: "clock")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textTertiary)
                
                Text(successState.entry.timeDescription)
                    .font(Typography.caption1(.regular))
                    .foregroundColor(Colors.textTertiary)
                
                Spacer()
            }
        }
    }
    
    // MARK: - Particle Overlay
    
    @ViewBuilder
    private var particleOverlay: some View {
        ZStack {
            ForEach(particles.indices, id: \.self) { index in
                if index < particles.count {
                    ParticleView(particle: particles[index])
                        .opacity(showParticles ? 0.0 : 1.0)
                        .animation(
                            .easeOut(duration: 2.0).delay(Double(index) * 0.1),
                            value: showParticles
                        )
                }
            }
        }
    }
    
    // MARK: - Animation Sequence
    
    private func startAnimationSequence() {
        // Generate particles
        generateParticles()
        
        // Step 1: Show content
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            showContent = true
        }
        
        // Step 2: Show checkmark with delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showCheckmark = true
        }
        
        // Step 3: Start pulse animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            pulseScale = 1.2
        }
        
        // Step 4: Show particles
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            showParticles = true
        }
        
        // Step 5: Auto-hide after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + autoHideDelay) {
            onDismiss()
        }
    }
    
    private func generateParticles() {
        let center = CGPoint(x: 0, y: 0)
        
        for i in 0..<particleCount {
            let angle = Double(i) * (2 * Double.pi / Double(particleCount))
            let distance = Double.random(in: 100...200)
            
            let endX = cos(angle) * distance
            let endY = sin(angle) * distance
            
            let particle = Particle(
                id: i,
                startPosition: center,
                endPosition: CGPoint(x: endX, y: endY),
                color: getParticleColor(for: i),
                size: CGFloat.random(in: 4...8),
                duration: Double.random(in: 1.5...2.5)
            )
            
            particles.append(particle)
        }
    }
    
    private func getParticleColor(for index: Int) -> Color {
        let colors: [Color] = [
            Colors.success,
            Colors.primary,
            .orange,
            .purple,
            .pink,
            .mint
        ]
        return colors[index % colors.count]
    }
}

// MARK: - Particle Model

struct Particle: Identifiable {
    let id: Int
    let startPosition: CGPoint
    let endPosition: CGPoint
    let color: Color
    let size: CGFloat
    let duration: Double
}

// MARK: - Particle View

struct ParticleView: View {
    
    let particle: Particle
    
    @State private var position: CGPoint = .zero
    @State private var opacity: Double = 1.0
    @State private var scale: CGFloat = 1.0
    
    var body: some View {
        Circle()
            .fill(particle.color)
            .frame(width: particle.size, height: particle.size)
            .scaleEffect(scale)
            .opacity(opacity)
            .position(position)
            .onAppear {
                position = particle.startPosition
                
                withAnimation(.easeOut(duration: particle.duration)) {
                    position = particle.endPosition
                    opacity = 0.0
                    scale = 0.5
                }
            }
    }
}

// MARK: - Confetti Effect View

/// Alternative confetti-style success view
public struct ConfettiSuccessView: View {
    
    let successState: SuccessState
    let onDismiss: () -> Void
    
    @State private var confettiParticles: [ConfettiParticle] = []
    @State private var showContent = false
    
    private let confettiCount = 50
    
    public var body: some View {
        ZStack {
            // Confetti particles
            ForEach(confettiParticles) { particle in
                ConfettiParticleView(particle: particle)
            }
            
            // Success content (same as EntrySuccessView)
            VStack(spacing: Spacing.lg) {
                ZStack {
                    Circle()
                        .fill(Colors.success)
                        .frame(width: 80, height: 80)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                }
                
                Text("Entry Logged!")
                    .font(Typography.title2(.bold))
                    .foregroundColor(Colors.textPrimary)
            }
            .padding(Spacing.xl)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Spacing.radiusLG))
            .scaleEffect(showContent ? 1.0 : 0.8)
            .opacity(showContent ? 1.0 : 0.0)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showContent)
        }
        .onAppear {
            generateConfetti()
            showContent = true
            
            // Auto-hide
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                onDismiss()
            }
        }
    }
    
    private func generateConfetti() {
        confettiParticles.removeAll()
        
        for i in 0..<confettiCount {
            let particle = ConfettiParticle(
                id: i,
                x: Double.random(in: -200...200),
                y: -300,
                color: [.red, .blue, .green, .yellow, .purple, .orange].randomElement()!,
                size: Double.random(in: 3...6),
                rotation: 0,
                velocity: CGSize(
                    width: Double.random(in: -50...50),
                    height: Double.random(in: 100...200)
                )
            )
            confettiParticles.append(particle)
        }
    }
}

// MARK: - Confetti Particle

struct ConfettiParticle: Identifiable {
    let id: Int
    var x: Double
    var y: Double
    let color: Color
    let size: Double
    var rotation: Double
    let velocity: CGSize
}

struct ConfettiParticleView: View {
    
    @State var particle: ConfettiParticle
    
    var body: some View {
        Rectangle()
            .fill(particle.color)
            .frame(width: particle.size, height: particle.size)
            .rotationEffect(.degrees(particle.rotation))
            .position(x: particle.x, y: particle.y)
            .onAppear {
                animateParticle()
            }
    }
    
    private func animateParticle() {
        withAnimation(.linear(duration: 3.0)) {
            particle.y += 1000
            particle.x += particle.velocity.width
            particle.rotation += 360
        }
    }
}

// MARK: - Preview

#if DEBUG
struct EntrySuccessView_Previews: PreviewProvider {
    static var previews: some View {
        let metric = GuestMetric(
            name: "Mood",
            description: "How are you feeling?",
            type: .scale,
            iconName: "face.smiling"
        )
        
        let entry = GuestEntry(
            metricId: metric.id,
            value: .scale(8),
            sessionId: "session-id"
        )
        
        let successState = SuccessState(
            entry: entry,
            metric: metric,
            action: nil,
            timestamp: Date()
        )
        
        EntrySuccessView(
            successState: successState,
            onDismiss: {}
        )
        .previewDisplayName("Entry Success View")
    }
}
#endif