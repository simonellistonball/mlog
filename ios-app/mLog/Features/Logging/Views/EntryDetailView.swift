//
//  EntryDetailView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI
import MapKit
import Combine

/// View for displaying comprehensive entry information
public struct EntryDetailView: View {
    
    // MARK: - Properties
    
    let entry: GuestEntry
    let metric: GuestMetric
    @ObservedObject private var viewModel: LoggingViewModel
    
    // MARK: - State
    
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    @State private var showingFullNotes = false
    @State private var showingLocationMap = false
    @Environment(\.presentationMode) private var presentationMode
    
    // MARK: - Computed Properties
    
    private var hasNotes: Bool {
        return entry.hasNotes
    }
    
    private var hasLocation: Bool {
        return entry.hasLocation
    }
    
    private var notesPreview: String {
        guard let notes = entry.notes else { return "" }
        return notes.count > 100 ? String(notes.prefix(100)) + "..." : notes
    }
    
    // MARK: - Initialization
    
    public init(
        entry: GuestEntry,
        metric: GuestMetric,
        viewModel: LoggingViewModel
    ) {
        self.entry = entry
        self.metric = metric
        self.viewModel = viewModel
    }
    
    // MARK: - Body
    
    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                // Header Card
                headerCard
                
                // Value Card
                valueCard
                
                // Timestamp Card
                timestampCard
                
                // Notes Card (if present)
                if hasNotes {
                    notesCard
                }
                
                // Location Card (if present)
                if hasLocation {
                    locationCard
                }
                
                // Metadata Card
                metadataCard
                
                // Actions
                actionButtons
            }
            .padding()
        }
        .navigationTitle("Entry Details")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edit") {
                    showingEditSheet = true
                }
                .fontWeight(.medium)
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            EntryEditView(
                entry: entry,
                metric: metric,
                viewModel: viewModel
            )
        }
        .sheet(isPresented: $showingLocationMap) {
            if let location = entry.location {
                LocationDetailSheet(location: location)
            }
        }
        .sheet(isPresented: $showingFullNotes) {
            FullNotesSheet(notes: entry.notes ?? "")
        }
        .alert("Delete Entry", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                Task {
                    await viewModel.deleteEntry(entry)
                    presentationMode.wrappedValue.dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete this entry? This action cannot be undone.")
        }
    }
    
    // MARK: - Header Card
    
    @ViewBuilder
    private var headerCard: some View {
        MLCard(style: .elevated) {
            HStack(spacing: Spacing.md) {
                // Metric icon
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Colors.color(for: metric.type).opacity(0.1))
                        .frame(width: 64, height: 64)
                    
                    Image(systemName: metric.displayIcon)
                        .font(.system(size: 28, weight: .medium))
                        .foregroundColor(Colors.color(for: metric.type))
                }
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(metric.name)
                        .font(Typography.title3(.semibold))
                        .foregroundColor(Colors.textPrimary)
                    
                    Text(metric.type.displayName)
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    if let description = metric.description {
                        Text(description)
                            .font(Typography.caption1(.regular))
                            .foregroundColor(Colors.textTertiary)
                            .lineLimit(2)
                    }
                }
                
                Spacer()
            }
        }
    }
    
    // MARK: - Value Card
    
    @ViewBuilder
    private var valueCard: some View {
        MLCard(style: .filled) {
            VStack(spacing: Spacing.md) {
                // Value display
                HStack {
                    Text("Value")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                    
                    Text(entry.displayString(using: metric))
                        .font(Typography.title2(.bold))
                        .foregroundColor(Colors.color(for: metric.type))
                }
                
                // Type-specific details
                typeSpecificDetails
            }
        }
    }
    
    @ViewBuilder
    private var typeSpecificDetails: some View {
        switch metric.type {
        case .scale:
            if let config = metric.configuration as? ScaleConfiguration,
               case .scale(let value) = entry.value {
                scaleDetails(value: value, config: config)
            }
        case .numeric:
            if let config = metric.configuration as? NumericConfiguration,
               case .numeric(let value) = entry.value {
                numericDetails(value: value, config: config)
            }
        case .boolean:
            if let config = metric.configuration as? BooleanConfiguration,
               case .boolean(let value) = entry.value {
                booleanDetails(value: value, config: config)
            }
        case .duration:
            if case .duration(let value) = entry.value {
                durationDetails(value: value)
            }
        case .text:
            if case .text(let value) = entry.value {
                textDetails(value: value)
            }
        case .photo:
            if case .photo(let path) = entry.value {
                photoDetails(path: path)
            }
        }
    }
    
    @ViewBuilder
    private func scaleDetails(value: Int, config: ScaleConfiguration) -> some View {
        VStack(spacing: Spacing.sm) {
            // Scale visualization
            HStack {
                ForEach(config.minimumValue...config.maximumValue, id: \.self) { scaleValue in
                    Circle()
                        .fill(scaleValue <= value ? Colors.color(for: metric.type) : Colors.border)
                        .frame(width: 8, height: 8)
                }
            }
            
            // Label if available
            if let label = config.labelForValue(value) {
                Text(label)
                    .font(Typography.callout(.medium))
                    .foregroundColor(Colors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.sm)
                    .background(Colors.color(for: metric.type).opacity(0.1))
                    .cornerRadius(Spacing.radiusSM)
            }
        }
    }
    
    @ViewBuilder
    private func numericDetails(value: Double, config: NumericConfiguration) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if !config.unit.isEmpty {
                HStack {
                    Text("Unit:")
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.textTertiary)
                    
                    Text(config.unit)
                        .font(Typography.caption1(.semibold))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                }
            }
            
            // Range context if available
            if let min = config.minimumValue, let max = config.maximumValue {
                HStack {
                    Text("Range:")
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.textTertiary)
                    
                    Text("\(formatNumber(min)) - \(formatNumber(max))")
                        .font(Typography.caption1(.semibold))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                }
                
                // Progress indicator
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Colors.border)
                            .frame(height: 4)
                        
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Colors.color(for: metric.type))
                            .frame(
                                width: geometry.size.width * CGFloat((value - min) / (max - min)),
                                height: 4
                            )
                    }
                }
                .frame(height: 4)
            }
        }
    }
    
    @ViewBuilder
    private func booleanDetails(value: Bool, config: BooleanConfiguration) -> some View {
        HStack {
            Text("Option:")
                .font(Typography.caption1(.medium))
                .foregroundColor(Colors.textTertiary)
            
            Text(value ? config.trueLabel : config.falseLabel)
                .font(Typography.callout(.semibold))
                .foregroundColor(Colors.textPrimary)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(
                    RoundedRectangle(cornerRadius: Spacing.radiusSM)
                        .fill(value ? Colors.success.opacity(0.1) : Colors.error.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Spacing.radiusSM)
                        .strokeBorder(value ? Colors.success : Colors.error, lineWidth: 1)
                )
            
            Spacer()
        }
    }
    
    @ViewBuilder
    private func durationDetails(value: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            let hours = Int(value) / 3600
            let minutes = Int(value) % 3600 / 60
            let seconds = Int(value) % 60
            
            if hours > 0 || minutes > 0 || seconds > 0 {
                HStack(spacing: Spacing.md) {
                    if hours > 0 {
                        VStack {
                            Text("\(hours)")
                                .font(Typography.title3(.bold))
                                .foregroundColor(Colors.textPrimary)
                            Text("hours")
                                .font(Typography.caption2(.medium))
                                .foregroundColor(Colors.textTertiary)
                        }
                    }
                    
                    if minutes > 0 {
                        VStack {
                            Text("\(minutes)")
                                .font(Typography.title3(.bold))
                                .foregroundColor(Colors.textPrimary)
                            Text("minutes")
                                .font(Typography.caption2(.medium))
                                .foregroundColor(Colors.textTertiary)
                        }
                    }
                    
                    if seconds > 0 && hours == 0 {
                        VStack {
                            Text("\(seconds)")
                                .font(Typography.title3(.bold))
                                .foregroundColor(Colors.textPrimary)
                            Text("seconds")
                                .font(Typography.caption2(.medium))
                                .foregroundColor(Colors.textTertiary)
                        }
                    }
                    
                    Spacer()
                }
            }
        }
    }
    
    @ViewBuilder
    private func textDetails(value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack {
                Text("Length:")
                    .font(Typography.caption1(.medium))
                    .foregroundColor(Colors.textTertiary)
                
                Text("\(value.count) characters")
                    .font(Typography.caption1(.semibold))
                    .foregroundColor(Colors.textSecondary)
                
                Spacer()
            }
            
            // Text preview
            if value.count > 50 {
                Text(String(value.prefix(50)) + "...")
                    .font(Typography.callout(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .padding(.vertical, Spacing.sm)
                    .padding(.horizontal, Spacing.md)
                    .background(Colors.surfaceSecondary)
                    .cornerRadius(Spacing.radiusSM)
                
                Button("Read Full Text") {
                    showingFullNotes = true
                }
                .font(Typography.caption1(.medium))
                .foregroundColor(Colors.primary)
            } else {
                Text(value)
                    .font(Typography.callout(.regular))
                    .foregroundColor(Colors.textSecondary)
                    .padding(.vertical, Spacing.sm)
                    .padding(.horizontal, Spacing.md)
                    .background(Colors.surfaceSecondary)
                    .cornerRadius(Spacing.radiusSM)
            }
        }
    }
    
    @ViewBuilder
    private func photoDetails(path: String) -> some View {
        VStack(spacing: Spacing.sm) {
            AsyncImage(url: URL(string: path)) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } placeholder: {
                RoundedRectangle(cornerRadius: Spacing.radiusMD)
                    .fill(Colors.surfaceSecondary)
                    .frame(height: 200)
                    .overlay {
                        VStack {
                            Image(systemName: "photo")
                                .font(.system(size: 32))
                                .foregroundColor(Colors.textTertiary)
                            Text("Loading...")
                                .font(Typography.caption1(.medium))
                                .foregroundColor(Colors.textTertiary)
                        }
                    }
            }
            .frame(maxHeight: 300)
            .cornerRadius(Spacing.radiusMD)
            
            Text("Photo Path: \(path)")
                .font(Typography.caption2(.regular))
                .foregroundColor(Colors.textTertiary)
                .lineLimit(1)
        }
    }
    
    // MARK: - Timestamp Card
    
    @ViewBuilder
    private var timestampCard: some View {
        MLCard(style: .outlined) {
            VStack(spacing: Spacing.sm) {
                HStack {
                    Image(systemName: "clock")
                        .foregroundColor(Colors.textTertiary)
                    
                    Text("Recorded")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                }
                
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(formatFullTimestamp(entry.recordedAt))
                        .font(Typography.title3(.semibold))
                        .foregroundColor(Colors.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Text(entry.timeDescription)
                        .font(Typography.callout(.regular))
                        .foregroundColor(Colors.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    if entry.recordedAt != entry.createdAt {
                        Text("Entry created: \(formatFullTimestamp(entry.createdAt))")
                            .font(Typography.caption1(.regular))
                            .foregroundColor(Colors.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }
    
    // MARK: - Notes Card
    
    @ViewBuilder
    private var notesCard: some View {
        MLCard(style: .outlined) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Image(systemName: "note.text")
                        .foregroundColor(Colors.textTertiary)
                    
                    Text("Notes")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                    
                    if (entry.notes?.count ?? 0) > 100 {
                        Button("Read All") {
                            showingFullNotes = true
                        }
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.primary)
                    }
                }
                
                Text(notesPreview)
                    .font(Typography.callout(.regular))
                    .foregroundColor(Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    
    // MARK: - Location Card
    
    @ViewBuilder
    private var locationCard: some View {
        if let location = entry.location {
            MLCard(style: .outlined) {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack {
                        Image(systemName: "location")
                            .foregroundColor(Colors.textTertiary)
                        
                        Text("Location")
                            .font(Typography.callout(.medium))
                            .foregroundColor(Colors.textSecondary)
                        
                        Spacer()
                        
                        Button("View Map") {
                            showingLocationMap = true
                        }
                        .font(Typography.caption1(.medium))
                        .foregroundColor(Colors.primary)
                    }
                    
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(location.displayString)
                            .font(Typography.callout(.semibold))
                            .foregroundColor(Colors.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        Text("Lat: \(location.latitude, specifier: "%.6f"), Lon: \(location.longitude, specifier: "%.6f")")
                            .font(Typography.caption1(.regular))
                            .foregroundColor(Colors.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        if let accuracy = location.accuracy {
                            Text("Accuracy: ±\(Int(accuracy))m")
                                .font(Typography.caption2(.regular))
                                .foregroundColor(Colors.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Metadata Card
    
    @ViewBuilder
    private var metadataCard: some View {
        MLCard(style: .outlined) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundColor(Colors.textTertiary)
                    
                    Text("Metadata")
                        .font(Typography.callout(.medium))
                        .foregroundColor(Colors.textSecondary)
                    
                    Spacer()
                }
                
                VStack(spacing: Spacing.xs) {
                    MetadataRow(label: "Entry ID", value: entry.id)
                    MetadataRow(label: "Metric ID", value: entry.metricId)
                    MetadataRow(label: "Session ID", value: entry.sessionId)
                    MetadataRow(label: "Age", value: "\(entry.ageInHours) hours")
                    
                    if entry.isToday {
                        MetadataRow(label: "Recorded", value: "Today")
                    } else if entry.isYesterday {
                        MetadataRow(label: "Recorded", value: "Yesterday")
                    }
                }
            }
        }
    }
    
    // MARK: - Action Buttons
    
    @ViewBuilder
    private var actionButtons: some View {
        VStack(spacing: Spacing.md) {
            MLButton.primary(
                "Edit Entry",
                icon: "square.and.pencil"
            ) {
                showingEditSheet = true
            }
            
            MLButton.secondary(
                "Delete Entry",
                icon: "trash"
            ) {
                showingDeleteAlert = true
            }
        }
        .padding(.top, Spacing.lg)
    }
    
    // MARK: - Helper Methods
    
    private func formatFullTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }
    
    private func formatNumber(_ number: Double) -> String {
        if number.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(number))
        } else {
            return String(format: "%.1f", number)
        }
    }
}

// MARK: - Metadata Row

struct MetadataRow: View {
    
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text("\(label):")
                .font(Typography.caption1(.medium))
                .foregroundColor(Colors.textTertiary)
            
            Spacer()
            
            Text(value)
                .font(Typography.caption1(.regular))
                .foregroundColor(Colors.textSecondary)
        }
    }
}

// MARK: - Location Detail Sheet

struct LocationDetailSheet: View {
    
    let location: EntryLocation
    @Environment(\.presentationMode) private var presentationMode
    
    @State private var region: MKCoordinateRegion
    
    init(location: EntryLocation) {
        self.location = location
        self._region = State(initialValue: MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: location.latitude,
                longitude: location.longitude
            ),
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        ))
    }
    
    var body: some View {
        NavigationView {
            VStack {
                Map(coordinateRegion: $region, annotationItems: [location]) { location in
                    MapPin(coordinate: CLLocationCoordinate2D(
                        latitude: location.latitude,
                        longitude: location.longitude
                    ), tint: Colors.primary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    if let name = location.name {
                        Text(name)
                            .font(Typography.headline(.semibold))
                            .foregroundColor(Colors.textPrimary)
                    }
                    
                    if let address = location.address {
                        Text(address)
                            .font(Typography.callout(.regular))
                            .foregroundColor(Colors.textSecondary)
                    }
                    
                    Text("Coordinates: \(location.latitude, specifier: "%.6f"), \(location.longitude, specifier: "%.6f")")
                        .font(Typography.caption1(.regular))
                        .foregroundColor(Colors.textTertiary)
                }
                .padding()
                .background(Colors.surface)
            }
            .navigationTitle("Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Full Notes Sheet

struct FullNotesSheet: View {
    
    let notes: String
    @Environment(\.presentationMode) private var presentationMode
    
    var body: some View {
        NavigationView {
            ScrollView {
                Text(notes)
                    .font(Typography.body(.regular))
                    .foregroundColor(Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle("Notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Extensions

extension EntryLocation: Identifiable {
    public var id: String {
        return "\(latitude)-\(longitude)"
    }
}

// MARK: - Mock Guest Repository

#if DEBUG
private struct MockGuestRepository: GuestRepositoryProtocol {
    func initializeSession() async throws -> GuestSession { GuestSession() }
    func getCurrentSession() async throws -> GuestSession? { nil }
    func extendSession(_ session: GuestSession) async throws -> GuestSession { session }
    func endCurrentSession() async throws { }
    
    var currentSession: AnyPublisher<GuestSession?, Never> { Just(nil).eraseToAnyPublisher() }
    var metrics: AnyPublisher<[GuestMetric], Never> { Just([]).eraseToAnyPublisher() }
    var entries: AnyPublisher<[GuestEntry], Never> { Just([]).eraseToAnyPublisher() }
    var sessionStatus: AnyPublisher<SessionStatus, Never> { Just(.none).eraseToAnyPublisher() }
    
    func createMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func updateMetric(_ metric: GuestMetric) async throws -> GuestMetric { metric }
    func deleteMetric(_ metricId: String) async throws { }
    func getMetric(id: String) async throws -> GuestMetric? { nil }
    func getMetrics(includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func getMetrics(ofType type: MetricType, includeInactive: Bool) async throws -> [GuestMetric] { [] }
    func createMetrics(_ metrics: [GuestMetric]) async throws -> [GuestMetric] { metrics }
    
    func logEntry(_ entry: GuestEntry, validateValue: Bool) async throws -> GuestEntry { entry }
    func updateEntry(_ entry: GuestEntry) async throws -> GuestEntry { entry }
    func deleteEntry(_ entryId: String) async throws { }
    func getEntry(id: String) async throws -> GuestEntry? { nil }
    func getEntries(limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(forMetric metricId: String, limit: Int?, offset: Int) async throws -> [GuestEntry] { [] }
    func getEntries(from startDate: Date, to endDate: Date, metricId: String?) async throws -> [GuestEntry] { [] }
    func logEntries(_ entries: [GuestEntry], validateValues: Bool) async throws -> [GuestEntry] { entries }
    func deleteEntries(_ entryIds: [String]) async throws { }
    
    func exportGuestData() async throws -> GuestDataExport { GuestDataExport(session: GuestSession(), metrics: [], entries: []) }
    func importGuestData(_ export: GuestDataExport, overwriteExisting: Bool) async throws { }
    func getEntryCount(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Int { 0 }
    func getAverageValue(forMetric metricId: String, from startDate: Date, to endDate: Date) async throws -> Double? { nil }
    func getLatestEntries() async throws -> [String: GuestEntry] { [:] }
    func cleanupExpiredData() async throws -> Int { 0 }
    func getStorageUsage() async throws -> StorageUsage { StorageUsage(totalSize: 0, sessionSize: 0, metricsSize: 0, entriesSize: 0, sessionCount: 0, metricsCount: 0, entriesCount: 0, databaseFileSize: 0) }
    func optimizeStorage() async throws { }
}
#endif

// MARK: - Preview

#if DEBUG
struct EntryDetailView_Previews: PreviewProvider {
    static var previews: some View {
        let mockRepository = MockGuestRepository()
        let viewModel = LoggingViewModel(guestRepository: mockRepository)
        
        let metric = GuestMetric(
            name: "Mood",
            description: "How are you feeling today?",
            type: .scale,
            iconName: "face.smiling"
        )
        
        let entry = GuestEntry(
            metricId: metric.id,
            value: .scale(8),
            notes: "Had a great day! Spent time with family and got some work done. Feeling really positive about everything.",
            location: EntryLocation(
                latitude: 37.7749,
                longitude: -122.4194,
                accuracy: 5.0,
                name: "San Francisco",
                address: "San Francisco, CA, USA"
            ),
            sessionId: "session-id"
        )
        
        NavigationView {
            EntryDetailView(
                entry: entry,
                metric: metric,
                viewModel: viewModel
            )
        }
        .previewDisplayName("Entry Detail View")
    }
}
#endif