//
//  LineChartView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import Charts

/// SwiftUI view component for displaying line charts with trend data
public struct LineChartView: View {
    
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
    
    /// Whether to show data point markers
    let showMarkers: Bool
    
    /// Whether to fill area under the line
    let fillArea: Bool
    
    /// Color scheme for the chart
    let colorScheme: ChartColorScheme
    
    /// Whether to animate chart appearance
    let animated: Bool
    
    /// Y-axis domain (nil for automatic)
    let yAxisDomain: ClosedRange<Double>?
    
    // MARK: - Private State
    
    @State private var animationProgress: Double = 0
    @State private var hoveredDataPoint: ChartDataPoint?
    @State private var dragOffset: CGSize = .zero
    
    // MARK: - Initialization
    
    public init(
        dataPoints: [ChartDataPoint],
        title: String = "",
        subtitle: String? = nil,
        height: CGFloat = 200,
        showGrid: Bool = true,
        showMarkers: Bool = true,
        fillArea: Bool = false,
        colorScheme: ChartColorScheme = .blue,
        animated: Bool = true,
        yAxisDomain: ClosedRange<Double>? = nil
    ) {
        self.dataPoints = dataPoints
        self.title = title
        self.subtitle = subtitle
        self.height = height
        self.showGrid = showGrid
        self.showMarkers = showMarkers
        self.fillArea = fillArea
        self.colorScheme = colorScheme
        self.animated = animated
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
                // Area fill (if enabled)
                if fillArea {
                    AreaMark(
                        x: .value("Date", dataPoint.date),
                        y: .value("Value", dataPoint.y * animationProgress)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                colorScheme.primaryColor.opacity(0.3),
                                colorScheme.primaryColor.opacity(0.1)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
                
                // Line
                LineMark(
                    x: .value("Date", dataPoint.date),
                    y: .value("Value", dataPoint.y * animationProgress)
                )
                .foregroundStyle(colorScheme.primaryColor)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.catmullRom)
                
                // Data point markers (if enabled)
                if showMarkers {
                    PointMark(
                        x: .value("Date", dataPoint.date),
                        y: .value("Value", dataPoint.y * animationProgress)
                    )
                    .foregroundStyle(colorScheme.primaryColor)
                    .symbolSize(hoveredDataPoint?.id == dataPoint.id ? 64 : 16)
                    .opacity(hoveredDataPoint?.id == dataPoint.id ? 1.0 : 0.7)
                }
                
                // Highlight hovered point
                if let hoveredPoint = hoveredDataPoint, hoveredPoint.id == dataPoint.id {
                    RuleMark(x: .value("Date", dataPoint.date))
                        .foregroundStyle(colorScheme.primaryColor.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 5]))
                        .annotation(position: .top, alignment: .center) {
                            valueAnnotation(for: dataPoint)
                        }
                }
            }
            .chartBackground { proxy in
                if showGrid {
                    gridBackground(proxy: proxy)
                }
            }
            .chartXAxis {
                AxisMarks(position: .bottom) { value in
                    if let date = value.as(Date.self) {
                        AxisGridLine(stroke: StrokeStyle(lineWidth: showGrid ? 0.5 : 0))
                            .foregroundStyle(.secondary.opacity(0.3))
                        
                        AxisTick(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(.secondary)
                        
                        AxisValueLabel {
                            Text(formatXAxisLabel(date))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: showGrid ? 0.5 : 0))
                        .foregroundStyle(.secondary.opacity(0.3))
                    
                    AxisTick(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(.secondary)
                    
                    AxisValueLabel {
                        if let doubleValue = value.as(Double.self) {
                            Text(formatYAxisLabel(doubleValue))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .chartYScale(domain: yAxisDomain ?? 0...1)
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
                                .onChanged { gesture in
                                    handleChartDrag(gesture: gesture, geometry: geometry, proxy: proxy)
                                }
                                .onEnded { _ in
                                    hoveredDataPoint = nil
                                    dragOffset = .zero
                                }
                        )
                }
            }
        }
    }
    
    // MARK: - Empty State View
    
    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.xyaxis.line")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            
            Text("No Data Available")
                .font(.headline)
                .foregroundColor(.secondary)
            
            Text("Start logging entries to see trend analysis")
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
            .overlay(
                Rectangle()
                    .strokeBorder(Color.secondary.opacity(0.2), lineWidth: 1)
            )
    }
    
    // MARK: - Value Annotation
    
    @ViewBuilder
    private func valueAnnotation(for dataPoint: ChartDataPoint) -> some View {
        VStack(alignment: .center, spacing: 2) {
            Text(dataPoint.displayValue)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Text(formatDateForTooltip(dataPoint.date))
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(.background)
                .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
        )
    }
    
    // MARK: - Interaction Handlers
    
    private func handleChartTap(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) {
        hoveredDataPoint = findNearestDataPoint(at: location, geometry: geometry, proxy: proxy)
    }
    
    private func handleChartDrag(gesture: DragGesture.Value, geometry: GeometryProxy, proxy: ChartProxy) {
        hoveredDataPoint = findNearestDataPoint(at: gesture.location, geometry: geometry, proxy: proxy)
        dragOffset = gesture.translation
    }
    
    private func findNearestDataPoint(at location: CGPoint, geometry: GeometryProxy, proxy: ChartProxy) -> ChartDataPoint? {
        guard !dataPoints.isEmpty else { return nil }
        
        // Convert touch location to chart coordinates
        let frame = geometry.frame(in: .local)
        
        var closestPoint: ChartDataPoint?
        var closestDistance: CGFloat = .infinity
        
        for dataPoint in dataPoints {
            // Get the position of this data point in the chart
            if let xPosition = proxy.position(forX: dataPoint.date),
               let yPosition = proxy.position(forY: dataPoint.y) {
                
                let pointLocation = CGPoint(x: xPosition, y: yPosition)
                let distance = hypot(location.x - pointLocation.x, location.y - pointLocation.y)
                
                if distance < closestDistance && distance < 50 { // 50 points max selection distance
                    closestDistance = distance
                    closestPoint = dataPoint
                }
            }
        }
        
        return closestPoint
    }
    
    // MARK: - Formatting Helpers
    
    private func formatXAxisLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        
        // Determine appropriate format based on data span
        let dateSpan = dataPoints.max { $0.date < $1.date }?.date.timeIntervalSince(
            dataPoints.min { $0.date < $1.date }?.date ?? Date()
        ) ?? 0
        
        if dateSpan <= 86400 { // Less than 1 day
            formatter.dateFormat = "HH:mm"
        } else if dateSpan <= 604800 { // Less than 1 week
            formatter.dateFormat = "MMM d"
        } else if dateSpan <= 2628000 { // Less than 1 month
            formatter.dateFormat = "MMM d"
        } else {
            formatter.dateFormat = "MMM yyyy"
        }
        
        return formatter.string(from: date)
    }
    
    private func formatYAxisLabel(_ value: Double) -> String {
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
    
    private func formatDateForTooltip(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Chart Color Scheme

/// Color scheme options for charts
public struct ChartColorScheme {
    let primaryColor: Color
    let secondaryColor: Color
    let accentColor: Color
    
    public init(primary: Color, secondary: Color, accent: Color) {
        self.primaryColor = primary
        self.secondaryColor = secondary
        self.accentColor = accent
    }
    
    public static let blue = ChartColorScheme(
        primary: .blue,
        secondary: .blue.opacity(0.6),
        accent: .blue.opacity(0.3)
    )
    
    public static let green = ChartColorScheme(
        primary: .green,
        secondary: .green.opacity(0.6),
        accent: .green.opacity(0.3)
    )
    
    public static let orange = ChartColorScheme(
        primary: .orange,
        secondary: .orange.opacity(0.6),
        accent: .orange.opacity(0.3)
    )
    
    public static let purple = ChartColorScheme(
        primary: .purple,
        secondary: .purple.opacity(0.6),
        accent: .purple.opacity(0.3)
    )
    
    public static let red = ChartColorScheme(
        primary: .red,
        secondary: .red.opacity(0.6),
        accent: .red.opacity(0.3)
    )
    
    public static func custom(_ color: Color) -> ChartColorScheme {
        return ChartColorScheme(
            primary: color,
            secondary: color.opacity(0.6),
            accent: color.opacity(0.3)
        )
    }
}

// MARK: - Accessibility

extension LineChartView {
    private var accessibilityDescription: String {
        let pointCount = dataPoints.count
        let trend = determineTrend()
        
        return "Line chart with \(pointCount) data points showing \(trend) trend. \(title)"
    }
    
    private func determineTrend() -> String {
        guard dataPoints.count >= 2 else { return "insufficient data" }
        
        let firstValue = dataPoints.first?.y ?? 0
        let lastValue = dataPoints.last?.y ?? 0
        
        if lastValue > firstValue * 1.1 {
            return "increasing"
        } else if lastValue < firstValue * 0.9 {
            return "decreasing"
        } else {
            return "stable"
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 24) {
        // Sample data for preview
        let sampleData = [
            ChartDataPoint(x: 1, y: 10, date: Calendar.current.date(byAdding: .day, value: -6, to: Date()) ?? Date(), originalValue: .integer(10)),
            ChartDataPoint(x: 2, y: 15, date: Calendar.current.date(byAdding: .day, value: -5, to: Date()) ?? Date(), originalValue: .integer(15)),
            ChartDataPoint(x: 3, y: 12, date: Calendar.current.date(byAdding: .day, value: -4, to: Date()) ?? Date(), originalValue: .integer(12)),
            ChartDataPoint(x: 4, y: 20, date: Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date(), originalValue: .integer(20)),
            ChartDataPoint(x: 5, y: 18, date: Calendar.current.date(byAdding: .day, value: -2, to: Date()) ?? Date(), originalValue: .integer(18)),
            ChartDataPoint(x: 6, y: 25, date: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date(), originalValue: .integer(25)),
            ChartDataPoint(x: 7, y: 22, date: Date(), originalValue: .integer(22)),
        ]
        
        LineChartView(
            dataPoints: sampleData,
            title: "Mood Trend",
            subtitle: "Last 7 days",
            fillArea: true,
            colorScheme: .blue
        )
        
        LineChartView(
            dataPoints: [],
            title: "Empty Chart",
            subtitle: "No data available"
        )
    }
    .padding()
}