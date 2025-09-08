//
//  BarChartView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Charts

/// SwiftUI view component for displaying bar charts with categorical data
public struct BarChartView: View {
    
    // MARK: - Properties
    
    /// Chart data points to display
    let dataPoints: [ChartDataPoint]
    
    /// Title for the chart
    let title: String
    
    /// Subtitle for additional context
    let subtitle: String?
    
    /// Chart height
    let height: CGFloat
    
    /// Whether to show grid lines
    let showGrid: Bool
    
    /// Whether to show value labels on bars
    let showValueLabels: Bool
    
    /// Color scheme for the chart
    let colorScheme: ChartColorScheme
    
    /// Whether to animate chart appearance
    let animated: Bool
    
    /// Bar orientation
    let orientation: BarOrientation
    
    /// Whether to use different colors for each bar
    let multiColor: Bool
    
    /// Y-axis domain (nil for automatic)
    let yAxisDomain: ClosedRange<Double>?
    
    // MARK: - Private State
    
    @State private var animationProgress: Double = 0
    @State private var selectedBar: ChartDataPoint?
    
    // MARK: - Initialization
    
    public init(
        dataPoints: [ChartDataPoint],
        title: String = "",
        subtitle: String? = nil,
        height: CGFloat = 200,
        showGrid: Bool = true,
        showValueLabels: Bool = true,
        colorScheme: ChartColorScheme = .blue,
        animated: Bool = true,
        orientation: BarOrientation = .vertical,
        multiColor: Bool = false,
        yAxisDomain: ClosedRange<Double>? = nil
    ) {
        self.dataPoints = dataPoints
        self.title = title
        self.subtitle = subtitle
        self.height = height
        self.showGrid = showGrid
        self.showValueLabels = showValueLabels
        self.colorScheme = colorScheme
        self.animated = animated
        self.orientation = orientation
        self.multiColor = multiColor
        self.yAxisDomain = yAxisDomain
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            if !title.isEmpty || subtitle != nil {
                headerView
            }
            
            // Chart
            chartView
                .frame(height: height)
        }
        .onAppear {
            if animated {
                withAnimation(.easeInOut(duration: 1.0)) {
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
            Chart(dataPoints) { dataPoint in
                switch orientation {
                case .vertical:
                    verticalBar(for: dataPoint)
                case .horizontal:
                    horizontalBar(for: dataPoint)
                }
            }
            .chartBackground { proxy in
                if showGrid {
                    gridBackground(proxy: proxy)
                }
            }
            .chartXAxis {
                AxisMarks(position: orientation == .vertical ? .bottom : .leading) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: showGrid ? 0.5 : 0))
                        .foregroundStyle(.secondary.opacity(0.3))
                    
                    AxisTick(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.secondary)
                    
                    AxisValueLabel {
                        axisLabel(for: value, axis: .x)
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: orientation == .vertical ? .leading : .bottom) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: showGrid ? 0.5 : 0))
                        .foregroundStyle(.secondary.opacity(0.3))
                    
                    AxisTick(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.secondary)
                    
                    AxisValueLabel {
                        axisLabel(for: value, axis: .y)
                    }
                }
            }
            .chartYScale(domain: yAxisDomain ?? 0...100)
            .chartBackground { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            handleChartTap(at: location, geometry: geometry, proxy: proxy)
                        }
                }
            }
        }
    }
    
    // MARK: - Bar Components
    
    @ChartContentBuilder
    private func verticalBar(for dataPoint: ChartDataPoint) -> some ChartContent {
        BarMark(
            x: .value("Category", dataPoint.label ?? ""),
            y: .value("Value", dataPoint.y * animationProgress)
        )
        .foregroundStyle(barColor(for: dataPoint))
        .cornerRadius(4, style: .continuous)
        .opacity(selectedBar?.id == dataPoint.id ? 1.0 : 0.8)
        
        // Value label
        if showValueLabels {
            PointMark(
                x: .value("Category", dataPoint.label ?? ""),
                y: .value("Value", dataPoint.y * animationProgress)
            )
            .symbol(.circle)
            .symbolSize(0) // Invisible point, just for positioning
            .annotation(position: .top, alignment: .center) {
                Text(formatValue(dataPoint.y))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .opacity(animationProgress)
            }
        }
        
        // Selection highlight
        if selectedBar?.id == dataPoint.id {
            BarMark(
                x: .value("Category", dataPoint.label ?? ""),
                y: .value("Value", dataPoint.y * animationProgress)
            )
            .foregroundStyle(Color.clear)
        }
    }
    
    @ChartContentBuilder
    private func horizontalBar(for dataPoint: ChartDataPoint) -> some ChartContent {
        BarMark(
            x: .value("Value", dataPoint.y * animationProgress),
            y: .value("Category", dataPoint.label ?? "")
        )
        .foregroundStyle(barColor(for: dataPoint))
        .cornerRadius(4, style: .continuous)
        .opacity(selectedBar?.id == dataPoint.id ? 1.0 : 0.8)
        
        // Value label
        if showValueLabels {
            PointMark(
                x: .value("Value", dataPoint.y * animationProgress),
                y: .value("Category", dataPoint.label ?? "")
            )
            .symbol(.circle)
            .symbolSize(0)
            .annotation(position: .trailing, alignment: .center) {
                Text(formatValue(dataPoint.y))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .opacity(animationProgress)
            }
        }
        
        // Selection highlight
        if selectedBar?.id == dataPoint.id {
            BarMark(
                x: .value("Value", dataPoint.y * animationProgress),
                y: .value("Category", dataPoint.label ?? "")
            )
            .foregroundStyle(Color.clear)
        }
    }
    
    // MARK: - Empty State View
    
    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            
            Text("No Data Available")
                .font(.headline)
                .foregroundColor(.secondary)
            
            Text("Start logging entries to see comparison charts")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(12)
    }
    
    // MARK: - Grid Background
    
    @ViewBuilder
    private func gridBackground(proxy: ChartProxy) -> some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.05))
    }
    
    // MARK: - Helper Methods
    
    private func barColor(for dataPoint: ChartDataPoint) -> Color {
        if multiColor {
            return colorForIndex(dataPoints.firstIndex { $0.id == dataPoint.id } ?? 0)
        } else {
            return colorScheme.primaryColor
        }
    }
    
    private func colorForIndex(_ index: Int) -> Color {
        let colors: [Color] = [
            .blue, .green, .orange, .purple, .red, .pink, .teal, .indigo, .yellow, .mint
        ]
        return colors[index % colors.count]
    }
    
    @ViewBuilder
    private func axisLabel(for value: AxisValue, axis: Axis) -> some View {
        switch axis {
        case .x:
            if orientation == .vertical {
                // X-axis labels for vertical bars (categories)
                if let label = value.as(String.self) {
                    Text(truncateLabel(label))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                } else if let doubleValue = value.as(Double.self) {
                    Text(formatValue(doubleValue))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            } else {
                // X-axis labels for horizontal bars (values)
                if let doubleValue = value.as(Double.self) {
                    Text(formatValue(doubleValue))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        case .y:
            if orientation == .vertical {
                // Y-axis labels for vertical bars (values)
                if let doubleValue = value.as(Double.self) {
                    Text(formatValue(doubleValue))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            } else {
                // Y-axis labels for horizontal bars (categories)
                if let label = value.as(String.self) {
                    Text(truncateLabel(label))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                } else if let doubleValue = value.as(Double.self) {
                    Text(formatValue(doubleValue))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    private func truncateLabel(_ label: String, maxLength: Int = 8) -> String {
        if label.count <= maxLength {
            return label
        } else {
            return String(label.prefix(maxLength - 1)) + "…"
        }
    }
    
    private func formatValue(_ value: Double) -> String {
        if value >= 1000000 {
            return String(format: "%.1fM", value / 1000000)
        } else if value >= 1000 {
            return String(format: "%.1fK", value / 1000)
        } else if value == floor(value) {
            return String(format: "%.0f", value)
        } else {
            return String(format: "%.1f", value)
        }
    }
    
    // MARK: - Interaction Handlers
    
    private func handleChartTap(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) {
        selectedBar = findTappedBar(at: location, geometry: geometry, proxy: proxy)
    }
    
    private func findTappedBar(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) -> ChartDataPoint? {
        guard !dataPoints.isEmpty else { return nil }
        
        var closestBar: ChartDataPoint?
        var closestDistance: CGFloat = .infinity
        
        for dataPoint in dataPoints {
            let barFrame = getBarFrame(for: dataPoint, proxy: proxy, geometry: geometry)
            
            if barFrame.contains(location) {
                return dataPoint
            }
            
            // Also check distance to bar center for easier selection
            let barCenter = CGPoint(x: barFrame.midX, y: barFrame.midY)
            let distance = hypot(location.x - barCenter.x, location.y - barCenter.y)
            
            if distance < closestDistance && distance < 50 {
                closestDistance = distance
                closestBar = dataPoint
            }
        }
        
        return closestBar
    }
    
    private func getBarFrame(for dataPoint: ChartDataPoint, proxy: ChartProxy, geometry: GeometryProxy) -> CGRect {
        let frame = geometry.frame(in: .local)
        
        switch orientation {
        case .vertical:
            if let xPos = proxy.position(forX: dataPoint.label ?? ""),
               let yPos = proxy.position(forY: dataPoint.y),
               let zeroPos = proxy.position(forY: 0) {
                
                let barWidth: CGFloat = frame.width / CGFloat(dataPoints.count) * 0.8
                return CGRect(
                    x: xPos - barWidth / 2,
                    y: min(yPos, zeroPos),
                    width: barWidth,
                    height: abs(yPos - zeroPos)
                )
            }
        case .horizontal:
            if let xPos = proxy.position(forX: dataPoint.y),
               let yPos = proxy.position(forY: dataPoint.label ?? ""),
               let zeroPos = proxy.position(forX: 0) {
                
                let barHeight: CGFloat = frame.height / CGFloat(dataPoints.count) * 0.8
                return CGRect(
                    x: min(xPos, zeroPos),
                    y: yPos - barHeight / 2,
                    width: abs(xPos - zeroPos),
                    height: barHeight
                )
            }
        }
        
        return .zero
    }
    
    private enum Axis {
        case x, y
    }
}

// MARK: - Bar Orientation

/// Bar chart orientation options
public enum BarOrientation {
    case vertical
    case horizontal
}

// MARK: - Accessibility

extension BarChartView {
    private var accessibilityDescription: String {
        let barCount = dataPoints.count
        let maxValue = dataPoints.max { $0.y < $1.y }?.y ?? 0
        
        return "\(orientation == .vertical ? "Vertical" : "Horizontal") bar chart with \(barCount) bars. Maximum value: \(formatValue(maxValue)). \(title)"
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        VStack(spacing: 24) {
            // Sample data for preview
            let sampleData = [
                ChartDataPoint(x: 1, y: 25, label: "Mood", date: Date(), originalValue: .integer(25)),
                ChartDataPoint(x: 2, y: 18, label: "Energy", date: Date(), originalValue: .integer(18)),
                ChartDataPoint(x: 3, y: 32, label: "Water", date: Date(), originalValue: .integer(32)),
                ChartDataPoint(x: 4, y: 15, label: "Exercise", date: Date(), originalValue: .integer(15)),
                ChartDataPoint(x: 5, y: 28, label: "Sleep", date: Date(), originalValue: .integer(28)),
            ]
            
            BarChartView(
                dataPoints: sampleData,
                title: "Metric Activity",
                subtitle: "Entries by metric type",
                colorScheme: .blue,
                multiColor: true
            )
            
            BarChartView(
                dataPoints: sampleData,
                title: "Horizontal Bars",
                subtitle: "Same data, different orientation",
                colorScheme: .green,
                orientation: .horizontal
            )
            
            BarChartView(
                dataPoints: [],
                title: "Empty Chart",
                subtitle: "No data available"
            )
        }
        .padding()
    }
}