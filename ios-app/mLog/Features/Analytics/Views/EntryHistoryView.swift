//
//  EntryHistoryView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

/// View for displaying chronological entry history
public struct EntryHistoryView: View {
    
    // MARK: - Properties
    
    /// Entries to display
    let entries: [GuestEntry]
    
    /// Associated metric (optional, for single metric view)
    let metric: GuestMetric?
    
    // MARK: - UI State
    
    @State private var searchText = ""
    @State private var selectedEntry: GuestEntry?
    @State private var sortOrder: SortOrder = .newest
    @State private var showingEntryDetail = false
    @State private var groupByDate = true
    
    // MARK: - Computed Properties
    
    private var filteredAndSortedEntries: [GuestEntry] {
        var filtered = entries
        
        // Apply search filter
        if !searchText.isEmpty {
            filtered = filtered.filter { entry in
                // Search in notes if available
                if let notes = entry.notes, notes.localizedCaseInsensitiveContains(searchText) {
                    return true
                }
                
                // Search in value string representation
                if entry.value.stringValue.localizedCaseInsensitiveContains(searchText) {
                    return true
                }
                
                return false
            }
        }
        
        // Apply sort order
        switch sortOrder {
        case .newest:
            return filtered.sorted { $0.recordedAt > $1.recordedAt }
        case .oldest:
            return filtered.sorted { $0.recordedAt < $1.recordedAt }
        case .value:
            return filtered.sorted { first, second in
                if let firstNumeric = first.value.numericValue,
                   let secondNumeric = second.value.numericValue {
                    return firstNumeric > secondNumeric
                } else {
                    return first.value.stringValue > second.value.stringValue
                }
            }
        }
    }
    
    private var groupedEntries: [String: [GuestEntry]] {
        if groupByDate {
            let formatter = DateFormatter()
            formatter.dateStyle = .full
            formatter.timeStyle = .none
            
            return Dictionary(grouping: filteredAndSortedEntries) { entry in
                formatter.string(from: entry.recordedAt)
            }
        } else {
            return ["All Entries": filteredAndSortedEntries]
        }
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(spacing: 0) {
            // Search and controls
            headerControls
            
            // Content
            if entries.isEmpty {
                emptyStateView
            } else if filteredAndSortedEntries.isEmpty {
                noResultsView
            } else {
                entriesListView
            }
        }
        .navigationTitle(metric?.name ?? "Entry History")
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $searchText, prompt: "Search entries...")
        .sheet(item: $selectedEntry) { entry in
            entryDetailSheet(entry)
        }
    }
    
    // MARK: - Header Controls
    
    @ViewBuilder
    private var headerControls: some View {
        VStack(spacing: 12) {
            // Summary info
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(filteredAndSortedEntries.count) entries")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    if !searchText.isEmpty || sortOrder != .newest || !groupByDate {
                        Text("Filtered from \(entries.count) total")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Controls menu
                Menu {
                    // Sort options
                    Picker("Sort by", selection: $sortOrder) {
                        Text("Newest First").tag(SortOrder.newest)
                        Text("Oldest First").tag(SortOrder.oldest)
                        Text("By Value").tag(SortOrder.value)
                    }
                    
                    Divider()
                    
                    // Group options
                    Button(action: { groupByDate.toggle() }) {
                        Label(
                            groupByDate ? "Ungroup entries" : "Group by date",
                            systemImage: groupByDate ? "list.bullet" : "calendar"
                        )
                    }
                } label: {
                    Image(systemName: "line.horizontal.3.decrease.circle")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
            }
            .padding(.horizontal)
            
            // Quick stats (if we have data)
            if !filteredAndSortedEntries.isEmpty {
                quickStatsView
            }
        }
        .padding(.vertical)
        .background(Color.secondary.opacity(0.05))
    }
    
    // MARK: - Quick Stats
    
    @ViewBuilder
    private var quickStatsView: some View {
        HStack {
            statItem(
                title: "Latest",
                value: latestEntryDescription,
                icon: "clock"
            )
            
            Spacer()
            
            if let metric = metric, metric.type.supportsNumericAnalysis {
                let numericValues = filteredAndSortedEntries.compactMap { $0.value.numericValue }
                if !numericValues.isEmpty {
                    let average = numericValues.reduce(0, +) / Double(numericValues.count)
                    
                    statItem(
                        title: "Average",
                        value: metric.configuration.displayString(for: average),
                        icon: "chart.line.uptrend.xyaxis"
                    )
                }
            }
            
            Spacer()
            
            statItem(
                title: "Period",
                value: dateRangeDescription,
                icon: "calendar"
            )
        }
        .padding(.horizontal)
    }
    
    @ViewBuilder
    private func statItem(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .center, spacing: 2) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(.blue)
            
            Text(value)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Entries List View
    
    @ViewBuilder
    private var entriesListView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if groupByDate {
                    let sortedGroups = groupedEntries.keys.sorted { first, second in
                        // Sort group keys by the first entry's date in each group
                        let firstDate = groupedEntries[first]?.first?.recordedAt ?? Date.distantPast
                        let secondDate = groupedEntries[second]?.first?.recordedAt ?? Date.distantPast
                        return sortOrder == .newest ? firstDate > secondDate : firstDate < secondDate
                    }
                    
                    ForEach(sortedGroups, id: \.self) { dateGroup in
                        if let groupEntries = groupedEntries[dateGroup] {
                            entryGroupView(title: dateGroup, entries: groupEntries)
                        }
                    }
                } else {
                    entryGroupView(title: nil, entries: filteredAndSortedEntries)
                }
            }
            .padding()
        }
    }
    
    @ViewBuilder
    private func entryGroupView(title: String?, entries: [GuestEntry]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Group header
            if let title = title {
                HStack {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Text("\(entries.count) entries")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Entries
            ForEach(entries, id: \.id) { entry in
                entryRowView(entry)
                    .onTapGesture {
                        selectedEntry = entry
                        showingEntryDetail = true
                    }
            }
        }
    }
    
    @ViewBuilder
    private func entryRowView(_ entry: GuestEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            // Time indicator
            VStack(alignment: .center, spacing: 2) {
                Text(timeString(from: entry.recordedAt))
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
                
                if !Calendar.current.isDateInToday(entry.recordedAt) {
                    Text(dateString(from: entry.recordedAt))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 60)
            
            // Entry content
            VStack(alignment: .leading, spacing: 6) {
                // Value
                HStack {
                    Text(valueDisplayString(for: entry))
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Entry indicators
                    HStack(spacing: 4) {
                        if entry.hasNotes {
                            Image(systemName: "note.text")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                        
                        if entry.hasLocation {
                            Image(systemName: "location")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                        
                        if entry.ageInHours < 1 {
                            Image(systemName: "clock.badge")
                                .font(.caption)
                                .foregroundColor(.orange)
                        }
                    }
                }
                
                // Notes preview (if available)
                if let notes = entry.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                }
                
                // Location preview (if available)
                if let location = entry.location {
                    Text(location.displayString)
                        .font(.caption2)
                        .foregroundColor(.green)
                        .lineLimit(1)
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.secondary.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.secondary.opacity(0.1), lineWidth: 1)
        )
    }
    
    // MARK: - Empty States
    
    @ViewBuilder
    private var emptyStateView: some View {
        EmptyAnalyticsStateView.noEntries(
            title: metric != nil ? "No entries for \(metric!.name)" : "No Entries",
            message: "Start logging entries to see your history here",
            actionTitle: "Log Entry",
            action: {
                // Navigate to logging
            }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    @ViewBuilder
    private var noResultsView: some View {
        EmptyAnalyticsStateView.noResults(
            title: "No Results Found",
            message: searchText.isEmpty ? "No entries match the current filters" : "No entries match '\(searchText)'",
            actionTitle: "Clear Filters",
            action: {
                searchText = ""
                sortOrder = .newest
                groupByDate = true
            }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Entry Detail Sheet
    
    @ViewBuilder
    private func entryDetailSheet(_ entry: GuestEntry) -> some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Entry value
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Value")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(valueDisplayString(for: entry))
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }
                    
                    // Timing information
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Timing")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Recorded:")
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(fullDateString(from: entry.recordedAt))
                                    .fontWeight(.medium)
                            }
                            
                            HStack {
                                Text("Created:")
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(fullDateString(from: entry.createdAt))
                                    .fontWeight(.medium)
                            }
                            
                            HStack {
                                Text("Age:")
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(entry.timeDescription)
                                    .fontWeight(.medium)
                            }
                        }
                        .font(.subheadline)
                    }
                    
                    // Notes
                    if let notes = entry.notes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Text(notes)
                                .font(.body)
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.secondary.opacity(0.1))
                                )
                        }
                    }
                    
                    // Location
                    if let location = entry.location {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Location")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                if let name = location.name, !name.isEmpty {
                                    Text(name)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }
                                
                                if let address = location.address, !address.isEmpty {
                                    Text(address)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Text("Coordinates: \(String(format: "%.6f", location.latitude)), \(String(format: "%.6f", location.longitude))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                if let accuracy = location.accuracy {
                                    Text("Accuracy: ±\(String(format: "%.1f", accuracy))m")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.green.opacity(0.1))
                            )
                        }
                    }
                    
                    // Metadata
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Metadata")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Entry ID:")
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text(entry.id)
                                    .font(.caption.monospaced())
                            }
                            
                            if let metric = metric {
                                HStack {
                                    Text("Metric:")
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    Text(metric.name)
                                        .fontWeight(.medium)
                                }
                                
                                HStack {
                                    Text("Type:")
                                        .foregroundColor(.secondary)
                                    Spacer()
                                    Text(metric.type.displayName)
                                }
                            }
                        }
                        .font(.caption)
                    }
                }
                .padding()
            }
            .navigationTitle("Entry Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        selectedEntry = nil
                        showingEntryDetail = false
                    }
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func valueDisplayString(for entry: GuestEntry) -> String {
        if let metric = metric {
            return entry.displayString(using: metric)
        } else {
            return entry.value.stringValue
        }
    }
    
    private func timeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func dateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
    
    private func fullDateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private var latestEntryDescription: String {
        guard let latest = filteredAndSortedEntries.first else { return "N/A" }
        
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: latest.recordedAt, relativeTo: Date())
    }
    
    private var dateRangeDescription: String {
        guard !filteredAndSortedEntries.isEmpty else { return "N/A" }
        
        let dates = filteredAndSortedEntries.map { $0.recordedAt }.sorted()
        guard let earliest = dates.first, let latest = dates.last else { return "N/A" }
        
        let daysDifference = Calendar.current.dateComponents([.day], from: earliest, to: latest).day ?? 0
        
        if daysDifference == 0 {
            return "Today"
        } else if daysDifference <= 7 {
            return "\(daysDifference + 1) days"
        } else {
            let weeks = daysDifference / 7
            return "\(weeks) week\(weeks == 1 ? "" : "s")"
        }
    }
}

// MARK: - Sort Order

/// Sort options for entry history
private enum SortOrder {
    case newest
    case oldest
    case value
}

// MARK: - Preview

#Preview {
    NavigationView {
        EntryHistoryView(
            entries: [],
            metric: GuestMetric(
                name: "Mood",
                description: "How are you feeling?",
                type: .scale
            )
        )
    }
}