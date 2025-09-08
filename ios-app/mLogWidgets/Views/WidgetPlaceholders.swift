//
//  WidgetPlaceholders.swift
//  mLogWidgets
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import WidgetKit

// MARK: - Widget Gallery Placeholders

/// Collection of placeholder and snapshot views for widget gallery display
public struct WidgetGalleryPreviews {
    
    // MARK: - Small Widget Gallery Views
    
    /// Attractive sample view for small widget gallery
    public static var smallWidgetGalleryView: some View {
        SmallWidgetGalleryPreview()
    }
    
    /// Medium widget gallery view
    public static var mediumWidgetGalleryView: some View {
        MediumWidgetGalleryPreview()
    }
    
    /// Large widget gallery view
    public static var largeWidgetGalleryView: some View {
        LargeWidgetGalleryPreview()
    }
}

// MARK: - Small Widget Gallery Preview

struct SmallWidgetGalleryPreview: View {
    var body: some View {
        VStack(spacing: 8) {
            // Header with icon and status
            HStack {
                Image(systemName: "drop.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Spacer()
                
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundColor(.green)
            }
            
            Spacer()
            
            // Metric name
            Text("Water Intake")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
                .lineLimit(1)
            
            // Value and time
            VStack(spacing: 2) {
                Text("8 glasses")
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Text("2h ago")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(Color.secondary.opacity(0.6))
            }
            
            Spacer()
        }
        .padding()
        .containerBackground(for: .widget) {
            galleryBackground
        }
    }
    
    private var galleryBackground: some View {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(.systemBackground),
                Color.blue.opacity(0.05)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Medium Widget Gallery Preview

struct MediumWidgetGalleryPreview: View {
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Text("Quick Log")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.bold)
                
                Spacer()
                
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.green)
                    
                    Text("3/4")
                        .font(.system(.caption2, design: .rounded))
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(.systemGray6))
                .cornerRadius(8)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            
            // 2x2 Grid
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                GalleryMetricItem(
                    name: "Water",
                    icon: "drop.fill",
                    color: .blue,
                    value: "8 glasses",
                    isLogged: true
                )
                
                GalleryMetricItem(
                    name: "Mood",
                    icon: "face.smiling.fill",
                    color: .green,
                    value: "7/10",
                    isLogged: true
                )
                
                GalleryMetricItem(
                    name: "Exercise",
                    icon: "figure.run",
                    color: .orange,
                    value: "Yes",
                    isLogged: true
                )
                
                GalleryMetricItem(
                    name: "Sleep",
                    icon: "moon.fill",
                    color: .purple,
                    value: "Tap to log",
                    isLogged: false
                )
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .containerBackground(for: .widget) {
            galleryBackground
        }
    }
    
    private var galleryBackground: some View {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(.systemBackground),
                Color(.systemGray6)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Large Widget Gallery Preview

struct LargeWidgetGalleryPreview: View {
    var body: some View {
        VStack(spacing: 16) {
            // Header with statistics
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Activity")
                        .font(.system(.title2, design: .rounded))
                        .fontWeight(.bold)
                    
                    Text("5 logged today")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                HStack(spacing: 12) {
                    StatPillGallery(
                        icon: "checkmark.circle.fill",
                        value: "5",
                        label: "Today",
                        color: .green
                    )
                    
                    StatPillGallery(
                        icon: "flame.fill",
                        value: "7",
                        label: "Streak",
                        color: .orange
                    )
                }
            }
            
            // Recent entries
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Recent Entries")
                        .font(.system(.headline, design: .rounded))
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("View All")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(.blue)
                }
                
                LazyVStack(spacing: 6) {
                    GalleryEntryRow(
                        name: "Water Intake",
                        icon: "drop.fill",
                        color: .blue,
                        value: "8 glasses",
                        time: "2h ago"
                    )
                    
                    GalleryEntryRow(
                        name: "Mood",
                        icon: "face.smiling.fill",
                        color: .green,
                        value: "7/10",
                        time: "4h ago"
                    )
                    
                    GalleryEntryRow(
                        name: "Exercise",
                        icon: "figure.run",
                        color: .orange,
                        value: "Yes",
                        time: "6h ago"
                    )
                }
            }
            
            // Quick actions
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick Actions")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
                
                HStack(spacing: 8) {
                    GalleryQuickAction(
                        name: "Water",
                        icon: "drop.fill",
                        color: .blue
                    )
                    
                    GalleryQuickAction(
                        name: "Mood",
                        icon: "face.smiling.fill",
                        color: .green
                    )
                    
                    GalleryQuickAction(
                        name: "Exercise",
                        icon: "figure.run",
                        color: .orange
                    )
                    
                    AddMetricGalleryButton()
                }
            }
            
            Spacer()
        }
        .padding(16)
        .containerBackground(for: .widget) {
            galleryBackground
        }
    }
    
    private var galleryBackground: some View {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(.systemBackground),
                Color(.systemBackground).opacity(0.95),
                Color(.systemGray6)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Gallery Supporting Views

struct GalleryMetricItem: View {
    let name: String
    let icon: String
    let color: Color
    let value: String
    let isLogged: Bool
    
    var body: some View {
        VStack(spacing: 6) {
            // Header with icon and status
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(color)
                
                Spacer()
                
                if isLogged {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.green)
                }
            }
            
            // Metric name
            Text(name)
                .font(.system(.caption, design: .rounded))
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            // Value
            HStack {
                Text(value)
                    .font(.system(.caption2, design: .rounded))
                    .fontWeight(.medium)
                    .foregroundColor(isLogged ? .secondary : Color.secondary.opacity(0.6))
                    .lineLimit(1)
                
                Spacer()
                
                if isLogged {
                    Image(systemName: "arrow.up.right")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(12)
        .background(color.opacity(isLogged ? 0.08 : 0.03))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(isLogged ? 0.5 : 0.2), lineWidth: isLogged ? 1.5 : 1)
        )
    }
}

struct StatPillGallery: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(color)
            
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.semibold)
                
                Text(label)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}

struct GalleryEntryRow: View {
    let name: String
    let icon: String
    let color: Color
    let value: String
    let time: String
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 24, height: 24)
            
            // Content
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(.caption, design: .rounded))
                    .fontWeight(.medium)
                    .lineLimit(1)
                
                Text(value)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            // Time
            Text(time)
                .font(.system(.caption2, design: .rounded))
                .foregroundColor(Color.secondary.opacity(0.6))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(10)
    }
}

struct GalleryQuickAction: View {
    let name: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 24, height: 24)
            
            Text(name)
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.medium)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(0.3), lineWidth: 1)
        )
    }
}

struct AddMetricGalleryButton: View {
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "plus.circle.dashed")
                .font(.title3)
                .foregroundColor(.secondary)
                .frame(width: 24, height: 24)
            
            Text("Add")
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.medium)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        )
    }
}

// MARK: - Animated Placeholders

/// Animated placeholder for loading states
struct AnimatedPlaceholderView: View {
    @State private var isAnimating = false
    let duration: Double
    
    init(duration: Double = 1.5) {
        self.duration = duration
    }
    
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(
                LinearGradient(
                    colors: [
                        Color.secondary.opacity(0.3),
                        Color.secondary.opacity(0.1),
                        Color.secondary.opacity(0.3)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .mask(
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .black, .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .scaleEffect(x: 3)
                    .offset(x: isAnimating ? 200 : -200)
            )
            .onAppear {
                withAnimation(
                    .linear(duration: duration)
                    .repeatForever(autoreverses: false)
                ) {
                    isAnimating = true
                }
            }
    }
}

/// Shimmer effect for placeholder content
struct ShimmerView: View {
    @State private var shimmerOffset: CGFloat = -200
    let width: CGFloat
    let height: CGFloat
    
    var body: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.2))
            .frame(width: width, height: height)
            .cornerRadius(6)
            .overlay(
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.6), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 100)
                    .offset(x: shimmerOffset)
                    .animation(
                        .linear(duration: 1.5)
                        .repeatForever(autoreverses: false),
                        value: shimmerOffset
                    )
            )
            .clipped()
            .onAppear {
                shimmerOffset = width + 100
            }
    }
}

// MARK: - Error State Views

/// View for when widget encounters an error
struct WidgetErrorView: View {
    let errorMessage: String
    let widgetFamily: WidgetFamily
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(iconFont)
                .foregroundColor(.orange)
            
            if widgetFamily != .systemSmall {
                Text("Error")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
            }
            
            Text(errorMessage)
                .font(.system(.caption, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(widgetFamily == .systemSmall ? 2 : 3)
        }
        .padding()
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }
    
    private var iconFont: Font {
        switch widgetFamily {
        case .systemSmall:
            return .title2
        case .systemMedium:
            return .title
        case .systemLarge:
            return .largeTitle
        default:
            return .title2
        }
    }
}

/// View for when no data is available
struct NoDataView: View {
    let widgetFamily: WidgetFamily
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.bar.doc.horizontal")
                .font(iconFont)
                .foregroundColor(.secondary)
            
            if widgetFamily != .systemSmall {
                Text("No Data")
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
            }
            
            Text("Open the app to start logging metrics")
                .font(.system(.caption, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(widgetFamily == .systemSmall ? 2 : 3)
        }
        .padding()
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }
    
    private var iconFont: Font {
        switch widgetFamily {
        case .systemSmall:
            return .title2
        case .systemMedium:
            return .title
        case .systemLarge:
            return .largeTitle
        default:
            return .title2
        }
    }
}

// MARK: - Preview Provider

struct WidgetPlaceholders_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // Gallery previews
            SmallWidgetGalleryPreview()
                .previewContext(WidgetPreviewContext(family: .systemSmall))
                .previewDisplayName("Small Gallery")
            
            MediumWidgetGalleryPreview()
                .previewContext(WidgetPreviewContext(family: .systemMedium))
                .previewDisplayName("Medium Gallery")
            
            LargeWidgetGalleryPreview()
                .previewContext(WidgetPreviewContext(family: .systemLarge))
                .previewDisplayName("Large Gallery")
            
            // Error states
            WidgetErrorView(errorMessage: "Failed to load data", widgetFamily: .systemSmall)
                .previewContext(WidgetPreviewContext(family: .systemSmall))
                .previewDisplayName("Error State")
            
            NoDataView(widgetFamily: .systemMedium)
                .previewContext(WidgetPreviewContext(family: .systemMedium))
                .previewDisplayName("No Data State")
            
            // Animated placeholders
            VStack {
                AnimatedPlaceholderView()
                    .frame(height: 20)
                ShimmerView(width: 120, height: 16)
            }
            .padding()
            .previewDisplayName("Animated Placeholders")
        }
    }
}