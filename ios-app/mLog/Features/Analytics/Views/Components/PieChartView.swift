//
//  PieChartView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Charts

/// SwiftUI view component for displaying pie charts with categorical data
public struct PieChartView: View {
    
    // MARK: - Properties
    
    /// Chart data points to display
    let dataPoints: [ChartDataPoint]
    
    /// Title for the chart
    let title: String
    
    /// Subtitle for additional context
    let subtitle: String?
    
    /// Chart size (diameter)
    let size: CGFloat
    
    /// Whether to show legend
    let showLegend: Bool
    
    /// Whether to show percentage labels on slices
    let showPercentageLabels: Bool
    
    /// Whether to show value labels on slices
    let showValueLabels: Bool
    
    /// Color scheme for the chart
    let colorScheme: ChartColorScheme
    
    /// Whether to animate chart appearance
    let animated: Bool
    
    /// Inner radius ratio (0.0 for pie, > 0.0 for donut)
    let innerRadiusRatio: Double
    
    /// Whether to use different colors for each slice
    let multiColor: Bool
    
    // MARK: - Private State
    
    @State private var animationProgress: Double = 0
    @State private var selectedSlice: ChartDataPoint?
    @State private var hoveredSlice: ChartDataPoint?
    
    // MARK: - Initialization
    
    public init(
        dataPoints: [ChartDataPoint],
        title: String = "",
        subtitle: String? = nil,
        size: CGFloat = 200,
        showLegend: Bool = true,
        showPercentageLabels: Bool = true,
        showValueLabels: Bool = false,
        colorScheme: ChartColorScheme = .blue,
        animated: Bool = true,
        innerRadiusRatio: Double = 0.0,
        multiColor: Bool = true
    ) {
        self.dataPoints = dataPoints
        self.title = title
        self.subtitle = subtitle
        self.size = size
        self.showLegend = showLegend
        self.showPercentageLabels = showPercentageLabels
        self.showValueLabels = showValueLabels
        self.colorScheme = colorScheme
        self.animated = animated
        self.innerRadiusRatio = max(0.0, min(0.9, innerRadiusRatio))
        self.multiColor = multiColor
    }
    
    // MARK: - Computed Properties
    
    private var normalizedDataPoints: [ChartDataPoint] {
        let total = dataPoints.reduce(0) { $0 + $1.y }
        guard total > 0 else { return [] }
        
        return dataPoints.map { point in
            let percentage = (point.y / total) * 100
            return ChartDataPoint(
                id: point.id,
                x: point.x,
                y: percentage,
                label: point.label,
                category: point.category,
                date: point.date,
                originalValue: point.originalValue
            )
        }
    }
    
    private var isDonutChart: Bool {
        return innerRadiusRatio > 0
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            if !title.isEmpty || subtitle != nil {
                headerView
            }
            
            // Chart and Legend Container
            if showLegend {
                HStack(alignment: .top, spacing: 24) {
                    chartView
                        .frame(width: size, height: size)
                    
                    Spacer()
                    
                    legendView
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                chartView
                    .frame(width: size, height: size)
            }
        }
        .onAppear {
            if animated {
                withAnimation(.easeInOut(duration: 1.2)) {
                    animationProgress = 1.0
                }
            } else {
                animationProgress = 1.0
            }
        }
    }
    
    // MARK: - Header View
    
    @ViewBuilder
    private var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !title.isEmpty {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    // MARK: - Chart View
    
    @ViewBuilder
    private var chartView: some View {
        if dataPoints.isEmpty {
            emptyStateView
        } else {
            if #available(iOS 17.0, *) {
                Chart(normalizedDataPoints, id: \.id) { dataPoint in
                    SectorMark(
                        angle: .value("Percentage", dataPoint.y * animationProgress),
                        innerRadius: .ratio(innerRadiusRatio),
                        angularInset: 2.0
                    )
                    .foregroundStyle(sliceColor(for: dataPoint))
                    .opacity(sliceOpacity(for: dataPoint))
                }
                .chartBackground { proxy in
                    GeometryReader { geometry in
                        Rectangle()
                            .fill(Color.clear)
                            .contentShape(Rectangle())
                            .onTapGesture { location in
                                handleChartTap(at: location, geometry: geometry, proxy: proxy)
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        handleChartHover(at: value.location, geometry: geometry, proxy: proxy)
                                    }
                                    .onEnded { _ in
                                        hoveredSlice = nil
                                    }
                            )
                    }
                }
                .overlay(alignment: .center) {
                    if isDonutChart {
                        centerContentView
                    }
                }
            } else {
                Text("Pie charts require iOS 17+")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
        }
    }
    
    // MARK: - Empty State View
    
    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.pie")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            
            Text("No Data Available")
                .font(.headline)
                .foregroundColor(.secondary)
            
            Text("Start logging entries to see distribution")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(width: size, height: size)
        .background(Color.secondary.opacity(0.1))
        .clipShape(Circle())
    }
    
    // MARK: - Center Content (for Donut Chart)
    
    @ViewBuilder
    private var centerContentView: some View {
        VStack(spacing: 4) {
            if let selected = selectedSlice ?? hoveredSlice {
                Text(formatPercentage(selected.y))
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Text(selected.label ?? "Unknown")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            } else {
                Text("\(dataPoints.count)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Text("Categories")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: size * CGFloat(innerRadiusRatio) * 0.8)
    }
    
    // MARK: - Legend View
    
    @ViewBuilder
    private var legendView: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(normalizedDataPoints.prefix(6), id: \.id) { dataPoint in
                legendItem(for: dataPoint)
                    .onTapGesture {
                        selectedSlice = selectedSlice?.id == dataPoint.id ? nil : dataPoint
                    }
            }
            
            if normalizedDataPoints.count > 6 {
                Text("... and \(normalizedDataPoints.count - 6) more")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    @ViewBuilder
    private func legendItem(for dataPoint: ChartDataPoint) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(sliceColor(for: dataPoint))
                .frame(width: 12, height: 12)
                .scaleEffect(selectedSlice?.id == dataPoint.id ? 1.2 : 1.0)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(dataPoint.label ?? "Unknown")
                    .font(.caption)
                    .fontWeight(selectedSlice?.id == dataPoint.id ? .semibold : .regular)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                HStack(spacing: 4) {
                    Text(formatPercentage(dataPoint.y))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    if showValueLabels {
                        Text("(\(formatOriginalValue(dataPoint)))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(selectedSlice?.id == dataPoint.id ? Color.secondary.opacity(0.1) : Color.clear)
        )
        .animation(.easeInOut(duration: 0.2), value: selectedSlice?.id)
    }
    
    // MARK: - Helper Methods
    
    private func sliceColor(for dataPoint: ChartDataPoint) -> Color {
        if multiColor {
            return colorForIndex(normalizedDataPoints.firstIndex { $0.id == dataPoint.id } ?? 0)
        } else {
            return colorScheme.primaryColor
        }
    }
    
    private func sliceOpacity(for dataPoint: ChartDataPoint) -> Double {
        if let selected = selectedSlice {
            return selected.id == dataPoint.id ? 1.0 : 0.6
        } else if let hovered = hoveredSlice {
            return hovered.id == dataPoint.id ? 1.0 : 0.8
        } else {
            return 0.9
        }
    }
    
    private func sliceScale(for dataPoint: ChartDataPoint) -> Double {
        if selectedSlice?.id == dataPoint.id {
            return 1.05
        } else if hoveredSlice?.id == dataPoint.id {
            return 1.02
        } else {
            return 1.0
        }
    }
    
    private func colorForIndex(_ index: Int) -> Color {
        let colors: [Color] = [
            .blue, .green, .orange, .purple, .red, .pink, .teal, .indigo, .yellow, .mint,
            .cyan, .brown, .gray
        ]
        return colors[index % colors.count]
    }
    
    private func formatPercentage(_ value: Double) -> String {
        return String(format: "%.1f%%", value)
    }
    
    private func formatOriginalValue(_ dataPoint: ChartDataPoint) -> String {
        if let intValue = dataPoint.originalValue as? Int {
            return String(intValue)
        } else if let doubleValue = dataPoint.originalValue as? Double {
            return String(format: "%.1f", doubleValue)
        } else {
            return String(describing: dataPoint.originalValue)
        }
    }
    
    // MARK: - Interaction Handlers
    
    private func handleChartTap(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) {
        selectedSlice = findSliceAt(location: location, geometry: geometry)
    }
    
    private func handleChartHover(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) {
        hoveredSlice = findSliceAt(location: location, geometry: geometry)
    }
    
    private func findSliceAt(location: CGPoint, geometry: GeometryProxy) -> ChartDataPoint? {
        let frame = geometry.frame(in: .local)
        let center = CGPoint(x: frame.midX, y: frame.midY)
        
        // Calculate angle from center
        let deltaX = location.x - center.x
        let deltaY = location.y - center.y
        let distance = sqrt(deltaX * deltaX + deltaY * deltaY)
        
        // Check if tap is within the chart area
        let outerRadius = size / 2
        let innerRadius = outerRadius * innerRadiusRatio
        
        guard distance >= innerRadius && distance <= outerRadius else {
            return nil
        }
        
        // Calculate angle (0 to 360 degrees)
        var angle = atan2(deltaY, deltaX) * 180 / .pi
        if angle < 0 { angle += 360 }
        
        // Adjust angle to match chart's starting position (top)
        angle = angle + 90
        if angle >= 360 { angle -= 360 }
        
        // Find which slice this angle belongs to
        var cumulativeAngle: Double = 0
        
        for dataPoint in normalizedDataPoints {
            let sliceAngle = (dataPoint.y / 100) * 360
            
            if angle >= cumulativeAngle && angle < cumulativeAngle + sliceAngle {
                return dataPoint
            }
            
            cumulativeAngle += sliceAngle
        }
        
        return nil
    }
}

// MARK: - Accessibility

extension PieChartView {
    private var accessibilityDescription: String {
        let sliceCount = dataPoints.count
        let chartType = isDonutChart ? "Donut chart" : "Pie chart"
        
        return "\(chartType) with \(sliceCount) categories. \(title)"
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        VStack(spacing: 24) {
            // Sample data for preview
            let sampleData = [
                ChartDataPoint(x: 1, y: 35, label: "Excellent", date: Date(), originalValue: .integer(12)),
                ChartDataPoint(x: 2, y: 25, label: "Good", date: Date(), originalValue: .integer(8)),
                ChartDataPoint(x: 3, y: 20, label: "Moderate", date: Date(), originalValue: .integer(7)),
                ChartDataPoint(x: 4, y: 15, label: "Poor", date: Date(), originalValue: .integer(5)),
                ChartDataPoint(x: 5, y: 5, label: "Terrible", date: Date(), originalValue: .integer(2)),
            ]
            
            PieChartView(
                dataPoints: sampleData,
                title: "Mood Distribution",
                subtitle: "Last 30 days",
                size: 180
            )
            
            PieChartView(
                dataPoints: sampleData,
                title: "Donut Chart",
                subtitle: "With center content",
                size: 180,
                innerRadiusRatio: 0.6
            )
            
            PieChartView(
                dataPoints: sampleData,
                title: "No Legend",
                subtitle: "Compact version",
                size: 150,
                showLegend: false
            )
            
            PieChartView(
                dataPoints: [],
                title: "Empty Chart",
                subtitle: "No data available",
                size: 180
            )
        }
        .padding()
    }
}