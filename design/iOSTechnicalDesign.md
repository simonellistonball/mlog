# iOS Native Application - Technical Design Document

## Overview

This document outlines the technical implementation for the mLog native iOS application, built with Swift and SwiftUI. The app delivers high-performance life logging with deep iOS ecosystem integration, guest-first architecture, and privacy-focused design principles.

## Architecture Overview

### Technology Stack

**Core Framework:**
- Swift 5.8+ with SwiftUI for UI
- Combine for reactive programming
- Core Data with CloudKit for data persistence
- WidgetKit for home screen widgets
- SiriKit for voice integration

**iOS-Specific Frameworks:**
- HealthKit for health data integration
- WatchConnectivity for Apple Watch sync
- Speech for voice recognition
- UserNotifications for smart reminders
- BackgroundTasks for data sync

**Third-Party Dependencies:**
- SQLite with SQLCipher for guest mode encryption
- KeychainAccess for secure token storage
- Charts (Swift Charts) for data visualization
- Lottie for onboarding animations

## Project Structure

```
mLog-iOS/
├── App/
│   ├── mLogApp.swift
│   ├── ContentView.swift
│   └── AppDelegate.swift
├── Core/
│   ├── Models/
│   │   ├── GuestModels.swift
│   │   ├── UserModels.swift
│   │   └── MetricModels.swift
│   ├── Services/
│   │   ├── GuestDataService.swift
│   │   ├── CloudKitService.swift
│   │   ├── HealthKitService.swift
│   │   └── SiriService.swift
│   ├── Utilities/
│   │   ├── Biometrics.swift
│   │   ├── HapticFeedback.swift
│   │   └── DeviceInfo.swift
│   └── Extensions/
├── Features/
│   ├── Guest/
│   │   ├── Views/
│   │   ├── ViewModels/
│   │   └── Models/
│   ├── Logging/
│   ├── Analytics/
│   ├── Settings/
│   └── Onboarding/
├── Widgets/
│   ├── QuickLogWidget/
│   ├── InsightsWidget/
│   └── LiveActivityWidget/
├── WatchApp/
└── Tests/
    ├── UnitTests/
    ├── IntegrationTests/
    └── UITests/
```

## Guest Mode Architecture

### 1. Local Data Layer

**Guest Session Management:**
```swift
import Foundation
import SQLite3
import CryptoKit

class GuestDataService: ObservableObject {
    private var db: OpaquePointer?
    private let dbPath: String
    
    @Published var guestSession: GuestSession?
    @Published var metrics: [GuestMetric] = []
    @Published var entries: [GuestEntry] = []
    
    init() {
        let documentsPath = FileManager.default.urls(for: .documentDirectory,
                                                   in: .userDomainMask)[0]
        dbPath = documentsPath.appendingPathComponent("guest_data.db").path
        
        openDatabase()
        createTables()
        loadGuestSession()
    }
    
    private func openDatabase() {
        guard sqlite3_open(dbPath, &db) == SQLITE_OK else {
            fatalError("Unable to open guest database")
        }
        
        // Enable WAL mode for better performance
        var walStatement: OpaquePointer?
        sqlite3_prepare_v2(db, "PRAGMA journal_mode=WAL", -1, &walStatement, nil)
        sqlite3_step(walStatement)
        sqlite3_finalize(walStatement)
    }
    
    private func createTables() {
        let createSessionTable = """
            CREATE TABLE IF NOT EXISTS guest_sessions (
                id TEXT PRIMARY KEY,
                created_at INTEGER NOT NULL,
                last_accessed INTEGER NOT NULL,
                retention_days INTEGER NOT NULL DEFAULT 30
            )
        """
        
        let createMetricsTable = """
            CREATE TABLE IF NOT EXISTS guest_metrics (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                configuration TEXT NOT NULL,
                icon TEXT,
                color TEXT,
                created_at INTEGER NOT NULL,
                is_custom INTEGER NOT NULL DEFAULT 0
            )
        """
        
        let createEntriesTable = """
            CREATE TABLE IF NOT EXISTS guest_entries (
                id TEXT PRIMARY KEY,
                metric_id TEXT NOT NULL,
                value TEXT NOT NULL,
                logged_at INTEGER NOT NULL,
                created_at INTEGER NOT NULL,
                FOREIGN KEY(metric_id) REFERENCES guest_metrics(id)
            )
        """
        
        executeSQL(createSessionTable)
        executeSQL(createMetricsTable)
        executeSQL(createEntriesTable)
    }
    
    func createDefaultMetrics() {
        let defaultMetrics = [
            GuestMetric(
                name: "Mood",
                type: .scale,
                configuration: ScaleConfiguration(min: 1, max: 10),
                icon: "face.smiling",
                color: "#FF6B6B"
            ),
            GuestMetric(
                name: "Energy",
                type: .scale,
                configuration: ScaleConfiguration(min: 1, max: 10),
                icon: "bolt.fill",
                color: "#4ECDC4"
            ),
            GuestMetric(
                name: "Water",
                type: .numeric,
                configuration: NumericConfiguration(unit: "glasses", min: 0, max: 20),
                icon: "drop.fill",
                color: "#45B7D1"
            ),
            GuestMetric(
                name: "Sleep Quality",
                type: .scale,
                configuration: ScaleConfiguration(min: 1, max: 10),
                icon: "moon.fill",
                color: "#9B59B6"
            ),
            GuestMetric(
                name: "Exercise",
                type: .boolean,
                configuration: BooleanConfiguration(),
                icon: "figure.run",
                color: "#E74C3C"
            )
        ]
        
        for metric in defaultMetrics {
            insertMetric(metric)
        }
    }
    
    func logEntry(metricId: String, value: Any) {
        let entry = GuestEntry(
            metricId: metricId,
            value: value,
            loggedAt: Date(),
            createdAt: Date()
        )
        
        insertEntry(entry)
        HapticFeedback.success()
        
        // Show success animation
        withAnimation(.spring()) {
            // Update UI
        }
    }
}
```

**Data Models:**
```swift
import Foundation

struct GuestSession: Codable, Identifiable {
    let id: String
    let createdAt: Date
    var lastAccessedAt: Date
    let retentionDays: Int
    
    init() {
        self.id = UUID().uuidString
        self.createdAt = Date()
        self.lastAccessedAt = Date()
        self.retentionDays = 30
    }
    
    var expirationDate: Date {
        Calendar.current.date(byAdding: .day, value: retentionDays, to: createdAt) ?? createdAt
    }
    
    var daysUntilExpiration: Int {
        Calendar.current.dateComponents([.day], from: Date(), to: expirationDate).day ?? 0
    }
}

struct GuestMetric: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let type: MetricType
    let configuration: String // JSON encoded configuration
    let icon: String
    let color: String
    let createdAt: Date
    let isCustom: Bool
    
    init(name: String, type: MetricType, configuration: MetricConfiguration, 
         icon: String, color: String) {
        self.id = UUID().uuidString
        self.name = name
        self.type = type
        self.configuration = try! JSONEncoder().encode(configuration).base64EncodedString()
        self.icon = icon
        self.color = color
        self.createdAt = Date()
        self.isCustom = false
    }
}

enum MetricType: String, Codable, CaseIterable {
    case numeric = "NUMERIC"
    case scale = "SCALE"
    case boolean = "BOOLEAN"
    case text = "TEXT"
    case duration = "DURATION"
    case photo = "PHOTO"
}

protocol MetricConfiguration: Codable {}

struct ScaleConfiguration: MetricConfiguration {
    let min: Int
    let max: Int
    let labels: [String]?
    
    init(min: Int, max: Int, labels: [String]? = nil) {
        self.min = min
        self.max = max
        self.labels = labels
    }
}

struct NumericConfiguration: MetricConfiguration {
    let unit: String
    let min: Double?
    let max: Double?
    let allowDecimals: Bool
    
    init(unit: String, min: Double? = nil, max: Double? = nil, allowDecimals: Bool = false) {
        self.unit = unit
        self.min = min
        self.max = max
        self.allowDecimals = allowDecimals
    }
}

struct BooleanConfiguration: MetricConfiguration {
    let trueLabel: String
    let falseLabel: String
    
    init(trueLabel: String = "Yes", falseLabel: String = "No") {
        self.trueLabel = trueLabel
        self.falseLabel = falseLabel
    }
}
```

### 2. SwiftUI Guest Interface

**Guest Onboarding Flow:**
```swift
import SwiftUI

struct GuestOnboardingView: View {
    @StateObject private var guestService = GuestDataService()
    @State private var selectedMetrics: Set<String> = []
    @State private var currentStep = 0
    
    let onboardingSteps = [
        "welcome",
        "metric_selection",
        "first_log",
        "dashboard_preview"
    ]
    
    var body: some View {
        NavigationView {
            VStack {
                // Progress indicator
                ProgressView(value: Double(currentStep), total: Double(onboardingSteps.count - 1))
                    .progressViewStyle(LinearProgressViewStyle(tint: .accentColor))
                    .padding()
                
                // Content based on current step
                Group {
                    switch onboardingSteps[currentStep] {
                    case "welcome":
                        WelcomeStepView()
                    case "metric_selection":
                        MetricSelectionStepView(selectedMetrics: $selectedMetrics)
                    case "first_log":
                        FirstLogStepView()
                    case "dashboard_preview":
                        DashboardPreviewStepView()
                    default:
                        EmptyView()
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                ))
                
                Spacer()
                
                // Navigation buttons
                HStack {
                    if currentStep > 0 {
                        Button("Back") {
                            withAnimation(.easeInOut) {
                                currentStep -= 1
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Spacer()
                    
                    Button(currentStep == onboardingSteps.count - 1 ? "Start Logging" : "Next") {
                        withAnimation(.easeInOut) {
                            if currentStep == onboardingSteps.count - 1 {
                                completeOnboarding()
                            } else {
                                currentStep += 1
                            }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(currentStep == 1 && selectedMetrics.isEmpty)
                }
                .padding()
            }
        }
        .environmentObject(guestService)
    }
    
    private func completeOnboarding() {
        // Initialize guest session with selected metrics
        guestService.createDefaultMetrics()
        UserDefaults.standard.set(true, forKey: "hasCompletedGuestOnboarding")
    }
}

struct MetricSelectionStepView: View {
    @Binding var selectedMetrics: Set<String>
    
    let availableMetrics = [
        ("Mood", "face.smiling", Color.red),
        ("Energy", "bolt.fill", Color.teal),
        ("Water", "drop.fill", Color.blue),
        ("Sleep Quality", "moon.fill", Color.purple),
        ("Exercise", "figure.run", Color.red)
    ]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Choose Your First Metrics")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Select 3-5 aspects of your life you'd like to track. You can add more later.")
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                ForEach(availableMetrics, id: \.0) { name, icon, color in
                    MetricSelectionCard(
                        name: name,
                        icon: icon,
                        color: color,
                        isSelected: selectedMetrics.contains(name)
                    ) {
                        toggleMetricSelection(name)
                    }
                }
            }
        }
        .padding()
    }
    
    private func toggleMetricSelection(_ metricName: String) {
        withAnimation(.spring()) {
            if selectedMetrics.contains(metricName) {
                selectedMetrics.remove(metricName)
            } else if selectedMetrics.count < 5 {
                selectedMetrics.insert(metricName)
            }
        }
        
        HapticFeedback.light()
    }
}

struct MetricSelectionCard: View {
    let name: String
    let icon: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 60, height: 60)
                    
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundColor(color)
                }
                
                Text(name)
                    .font(.callout)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemBackground))
                    .shadow(color: .primary.opacity(0.1), radius: isSelected ? 8 : 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? color : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
        .scaleEffect(isSelected ? 1.05 : 1.0)
    }
}
```

**Quick Logging Interface:**
```swift
import SwiftUI

struct QuickLogView: View {
    @EnvironmentObject var guestService: GuestDataService
    @State private var selectedTab = 0
    @State private var showingVoiceInput = false
    @State private var showingSuccessAnimation = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Tab Picker
                Picker("Input Method", selection: $selectedTab) {
                    Text("Quick Actions").tag(0)
                    Text("Voice").tag(1)
                    Text("Manual").tag(2)
                }
                .pickerStyle(.segmented)
                .padding()
                
                // Content based on selected tab
                TabView(selection: $selectedTab) {
                    QuickActionGridView()
                        .tag(0)
                    
                    VoiceInputView(showingInput: $showingVoiceInput)
                        .tag(1)
                    
                    ManualEntryView()
                        .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: selectedTab)
            }
            .navigationTitle("Quick Log")
            .navigationBarTitleDisplayMode(.inline)
            .overlay(
                // Success animation overlay
                SuccessAnimationView(isShowing: $showingSuccessAnimation)
            )
        }
        .environmentObject(guestService)
    }
}

struct QuickActionGridView: View {
    @EnvironmentObject var guestService: GuestDataService
    @State private var showingSuccessAnimation = false
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 16) {
                ForEach(guestService.metrics) { metric in
                    QuickActionButton(metric: metric) {
                        logQuickEntry(for: metric)
                    }
                }
            }
            .padding()
        }
    }
    
    private func logQuickEntry(for metric: GuestMetric) {
        let defaultValue = getDefaultValue(for: metric)
        guestService.logEntry(metricId: metric.id, value: defaultValue)
        
        withAnimation(.spring()) {
            showingSuccessAnimation = true
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeOut) {
                showingSuccessAnimation = false
            }
        }
    }
    
    private func getDefaultValue(for metric: GuestMetric) -> Any {
        switch metric.type {
        case .boolean:
            return true
        case .numeric:
            return 1
        case .scale:
            return 7 // Default to positive mid-range
        case .text:
            return "Quick entry"
        case .duration:
            return 30 // 30 minutes default
        case .photo:
            return ""
        }
    }
}

struct QuickActionButton: View {
    let metric: GuestMetric
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                isPressed = true
            }
            
            action()
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring()) {
                    isPressed = false
                }
            }
        }) {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color(hex: metric.color).opacity(0.2))
                        .frame(width: 60, height: 60)
                    
                    Image(systemName: metric.icon)
                        .font(.title2)
                        .foregroundColor(Color(hex: metric.color))
                }
                
                Text(metric.name)
                    .font(.callout)
                    .fontWeight(.medium)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemBackground))
                    .shadow(color: .primary.opacity(0.1), radius: isPressed ? 12 : 4)
            )
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 1.1 : 1.0)
    }
}
```

### 3. Voice Integration

**Speech Recognition Service:**
```swift
import Speech
import AVFoundation

class VoiceInputService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var transcript = ""
    @Published var isProcessing = false
    
    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    
    override init() {
        super.init()
        requestPermissions()
    }
    
    private func requestPermissions() {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                switch status {
                case .authorized:
                    break
                case .denied, .restricted, .notDetermined:
                    // Handle permission denied
                    break
                @unknown default:
                    break
                }
            }
        }
        
        AVAudioSession.sharedInstance().requestRecordPermission { allowed in
            // Handle microphone permission
        }
    }
    
    func startRecording() {
        guard let speechRecognizer = speechRecognizer,
              speechRecognizer.isAvailable else {
            return
        }
        
        // Cancel any ongoing recognition
        stopRecording()
        
        // Configure audio session
        let audioSession = AVAudioSession.sharedInstance()
        try? audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try? audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        
        // Create recognition request
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else { return }
        
        recognitionRequest.shouldReportPartialResults = true
        
        // Configure audio engine
        let inputNode = audioEngine.inputNode
        inputNode.removeTap(onBus: 0)
        
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            recognitionRequest.append(buffer)
        }
        
        // Start recognition
        recognitionTask = speechRecognizer.recognitionTask(with: recognitionRequest) { result, error in
            DispatchQueue.main.async {
                if let result = result {
                    self.transcript = result.bestTranscription.formattedString
                }
                
                if error != nil || result?.isFinal == true {
                    self.stopRecording()
                    if !self.transcript.isEmpty {
                        self.processVoiceInput(self.transcript)
                    }
                }
            }
        }
        
        // Start audio engine
        audioEngine.prepare()
        try? audioEngine.start()
        
        withAnimation {
            isRecording = true
        }
        
        HapticFeedback.start()
    }
    
    func stopRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        
        withAnimation {
            isRecording = false
        }
        
        HapticFeedback.end()
    }
    
    private func processVoiceInput(_ text: String) {
        isProcessing = true
        
        // Simple natural language processing
        let entries = parseVoiceInput(text)
        
        // Log parsed entries
        let guestService = GuestDataService.shared
        for entry in entries {
            guestService.logEntry(metricId: entry.metricId, value: entry.value)
        }
        
        withAnimation {
            isProcessing = false
            transcript = ""
        }
        
        // Show success message
        if !entries.isEmpty {
            HapticFeedback.success()
        }
    }
    
    private func parseVoiceInput(_ text: String) -> [(metricId: String, value: Any)] {
        // Simple pattern matching for common phrases
        let lowercaseText = text.lowercased()
        var entries: [(String, Any)] = []
        
        // Mood patterns
        if let moodValue = extractMoodValue(from: lowercaseText) {
            if let moodMetric = findMetric(named: "Mood") {
                entries.append((moodMetric.id, moodValue))
            }
        }
        
        // Water patterns
        if let waterValue = extractWaterValue(from: lowercaseText) {
            if let waterMetric = findMetric(named: "Water") {
                entries.append((waterMetric.id, waterValue))
            }
        }
        
        // Energy patterns
        if let energyValue = extractEnergyValue(from: lowercaseText) {
            if let energyMetric = findMetric(named: "Energy") {
                entries.append((energyMetric.id, energyValue))
            }
        }
        
        return entries
    }
    
    private func extractMoodValue(from text: String) -> Int? {
        // Pattern: "mood is 8", "feeling 7 out of 10", "mood 6"
        let patterns = [
            #"mood\s+(?:is\s+)?(\d+)"#,
            #"feeling\s+(\d+)"#,
            #"(\d+)\s+out\s+of\s+10"#
        ]
        
        for pattern in patterns {
            if let match = text.range(of: pattern, options: .regularExpression),
               let value = Int(String(text[match]).filter { $0.isNumber }) {
                return min(max(value, 1), 10) // Clamp between 1-10
            }
        }
        
        // Emotion word mapping
        let emotionMap: [String: Int] = [
            "terrible": 1, "awful": 2, "bad": 3, "okay": 5,
            "good": 7, "great": 8, "amazing": 9, "fantastic": 10
        ]
        
        for (emotion, value) in emotionMap {
            if text.contains(emotion) {
                return value
            }
        }
        
        return nil
    }
    
    private func findMetric(named name: String) -> GuestMetric? {
        return GuestDataService.shared.metrics.first { $0.name.lowercased() == name.lowercased() }
    }
}
```

### 4. Widget Implementation

**Home Screen Widgets:**
```swift
import WidgetKit
import SwiftUI

struct QuickLogWidget: Widget {
    let kind: String = "QuickLogWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickLogProvider()) { entry in
            QuickLogWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Quick Log")
        .description("Log your metrics instantly from your home screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct QuickLogProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickLogEntry {
        QuickLogEntry(date: Date(), metrics: sampleMetrics)
    }
    
    func getSnapshot(in context: Context, completion: @escaping (QuickLogEntry) -> ()) {
        let entry = QuickLogEntry(date: Date(), metrics: loadGuestMetrics())
        completion(entry)
    }
    
    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickLogEntry>) -> ()) {
        let metrics = loadGuestMetrics()
        let entry = QuickLogEntry(date: Date(), metrics: metrics)
        
        // Update every hour
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        
        completion(timeline)
    }
    
    private func loadGuestMetrics() -> [GuestMetric] {
        // Load from shared UserDefaults or Core Data
        return GuestDataService.shared.metrics
    }
}

struct QuickLogEntry: TimelineEntry {
    let date: Date
    let metrics: [GuestMetric]
}

struct QuickLogWidgetEntryView: View {
    var entry: QuickLogProvider.Entry
    @Environment(\.widgetFamily) var family
    
    var body: some View {
        switch family {
        case .systemSmall:
            SmallQuickLogWidget(metrics: entry.metrics)
        case .systemMedium:
            MediumQuickLogWidget(metrics: entry.metrics)
        case .systemLarge:
            LargeQuickLogWidget(metrics: entry.metrics)
        default:
            EmptyView()
        }
    }
}

struct SmallQuickLogWidget: View {
    let metrics: [GuestMetric]
    
    var body: some View {
        VStack {
            if let firstMetric = metrics.first {
                Link(destination: URL(string: "mlog://quick-log/\(firstMetric.id)")!) {
                    VStack(spacing: 8) {
                        Image(systemName: firstMetric.icon)
                            .font(.title)
                            .foregroundColor(Color(hex: firstMetric.color))
                        
                        Text(firstMetric.name)
                            .font(.caption)
                            .fontWeight(.medium)
                        
                        Text("Tap to Log")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            } else {
                Text("No Metrics")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

struct MediumQuickLogWidget: View {
    let metrics: [GuestMetric]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Log")
                .font(.headline)
                .fontWeight(.semibold)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                ForEach(metrics.prefix(4), id: \.id) { metric in
                    Link(destination: URL(string: "mlog://quick-log/\(metric.id)")!) {
                        VStack(spacing: 4) {
                            Image(systemName: metric.icon)
                                .font(.title3)
                                .foregroundColor(Color(hex: metric.color))
                            
                            Text(metric.name)
                                .font(.caption2)
                                .fontWeight(.medium)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color(hex: metric.color).opacity(0.1))
                        )
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}
```

### 5. Data Migration System

**Guest to User Migration:**
```swift
import CloudKit
import CoreData

class DataMigrationService: ObservableObject {
    @Published var migrationProgress: Double = 0
    @Published var migrationStatus: MigrationStatus = .idle
    
    enum MigrationStatus {
        case idle
        case preparing
        case migrating
        case completed
        case failed(Error)
    }
    
    func migrateGuestDataToUserAccount(userId: String) async throws {
        await MainActor.run {
            migrationStatus = .preparing
            migrationProgress = 0
        }
        
        let guestService = GuestDataService.shared
        let cloudKitService = CloudKitService.shared
        
        // Step 1: Prepare guest data
        await updateProgress(0.1, status: .migrating)
        let guestMetrics = guestService.metrics
        let guestEntries = guestService.entries
        
        // Step 2: Convert guest metrics to user metrics
        await updateProgress(0.3, status: .migrating)
        var metricIdMapping: [String: String] = [:]
        
        for guestMetric in guestMetrics {
            let userMetric = UserMetric(
                name: guestMetric.name,
                type: guestMetric.type,
                configuration: guestMetric.configuration,
                icon: guestMetric.icon,
                color: guestMetric.color,
                userId: userId
            )
            
            let savedMetric = try await cloudKitService.saveMetric(userMetric)
            metricIdMapping[guestMetric.id] = savedMetric.id
        }
        
        // Step 3: Convert guest entries to user entries
        await updateProgress(0.6, status: .migrating)
        let batchSize = 50
        let entryBatches = guestEntries.chunked(into: batchSize)
        
        for (index, batch) in entryBatches.enumerated() {
            let userEntries = batch.compactMap { guestEntry -> UserEntry? in
                guard let newMetricId = metricIdMapping[guestEntry.metricId] else {
                    return nil
                }
                
                return UserEntry(
                    metricId: newMetricId,
                    value: guestEntry.value,
                    loggedAt: guestEntry.loggedAt,
                    userId: userId
                )
            }
            
            try await cloudKitService.saveEntries(userEntries)
            
            let progress = 0.6 + (0.3 * Double(index + 1) / Double(entryBatches.count))
            await updateProgress(progress, status: .migrating)
        }
        
        // Step 4: Clean up guest data
        await updateProgress(0.95, status: .migrating)
        try await guestService.clearAllData()
        
        // Step 5: Complete migration
        await updateProgress(1.0, status: .completed)
        
        // Store migration completion flag
        UserDefaults.standard.set(true, forKey: "hasCompletedDataMigration")
        UserDefaults.standard.set(Date(), forKey: "migrationCompletedAt")
    }
    
    @MainActor
    private func updateProgress(_ progress: Double, status: MigrationStatus) {
        self.migrationProgress = progress
        self.migrationStatus = status
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
```

### 6. Performance Optimization

**Memory Management:**
```swift
import Combine

class PerformanceOptimizer {
    static let shared = PerformanceOptimizer()
    
    private var cancellables = Set<AnyCancellable>()
    private var memoryWarningObserver: NSObjectProtocol?
    
    init() {
        setupMemoryWarningObserver()
        setupPerformanceMonitoring()
    }
    
    private func setupMemoryWarningObserver() {
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            self.handleMemoryWarning()
        }
    }
    
    private func handleMemoryWarning() {
        // Clear image caches
        ImageCache.shared.clearMemoryCache()
        
        // Reduce guest data in memory
        GuestDataService.shared.reduceMemoryFootprint()
        
        // Force garbage collection
        DispatchQueue.global(qos: .utility).async {
            // Perform heavy cleanup on background queue
        }
    }
    
    private func setupPerformanceMonitoring() {
        // Monitor app launch time
        let launchTime = CFAbsoluteTimeGetCurrent()
        
        DispatchQueue.main.async {
            let totalLaunchTime = CFAbsoluteTimeGetCurrent() - launchTime
            
            // Log to analytics (anonymized)
            Analytics.track("app_launch_time", properties: [
                "duration": totalLaunchTime,
                "device_model": UIDevice.current.model,
                "ios_version": UIDevice.current.systemVersion
            ])
        }
    }
}

// Battery optimization
class BatteryOptimizer {
    static let shared = BatteryOptimizer()
    
    private var batteryMonitor: Timer?
    
    func startBatteryOptimization() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        
        batteryMonitor = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            self.adjustPerformanceBasedOnBattery()
        }
    }
    
    private func adjustPerformanceBasedOnBattery() {
        let batteryLevel = UIDevice.current.batteryLevel
        let batteryState = UIDevice.current.batteryState
        
        if batteryLevel < 0.2 || batteryState == .unplugged {
            // Reduce background sync frequency
            SyncManager.shared.setBatteryOptimizationMode(true)
            
            // Reduce animation frame rate
            AnimationSettings.shared.setLowPowerMode(true)
            
            // Disable non-essential features
            FeatureFlags.shared.enableLowPowerMode()
        } else {
            // Resume normal operation
            SyncManager.shared.setBatteryOptimizationMode(false)
            AnimationSettings.shared.setLowPowerMode(false)
            FeatureFlags.shared.disableLowPowerMode()
        }
    }
}
```

## Security & Privacy Implementation

### 1. Local Data Encryption

**Guest Data Security:**
```swift
import CryptoKit
import LocalAuthentication

class SecureStorage {
    static let shared = SecureStorage()
    
    private let keychain = Keychain(service: "com.mlog.app")
    private var encryptionKey: SymmetricKey?
    
    init() {
        setupEncryptionKey()
    }
    
    private func setupEncryptionKey() {
        // Try to load existing key from Keychain
        if let keyData = try? keychain.getData("encryption_key") {
            encryptionKey = SymmetricKey(data: keyData)
        } else {
            // Generate new key
            let newKey = SymmetricKey(size: .bits256)
            let keyData = newKey.withUnsafeBytes { Data($0) }
            
            try? keychain.set(keyData, key: "encryption_key")
            encryptionKey = newKey
        }
    }
    
    func encryptData(_ data: Data) throws -> Data {
        guard let key = encryptionKey else {
            throw SecurityError.noEncryptionKey
        }
        
        let sealedBox = try AES.GCM.seal(data, using: key)
        return sealedBox.combined!
    }
    
    func decryptData(_ encryptedData: Data) throws -> Data {
        guard let key = encryptionKey else {
            throw SecurityError.noEncryptionKey
        }
        
        let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
        return try AES.GCM.open(sealedBox, using: key)
    }
}

enum SecurityError: Error {
    case noEncryptionKey
    case encryptionFailed
    case decryptionFailed
    case biometricAuthenticationFailed
}
```

### 2. Biometric Authentication

**Face ID / Touch ID Integration:**
```swift
import LocalAuthentication

class BiometricAuthenticator: ObservableObject {
    @Published var isAuthenticated = false
    @Published var authenticationError: Error?
    
    func authenticateUser() async {
        let context = LAContext()
        var error: NSError?
        
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            await MainActor.run {
                self.authenticationError = error
            }
            return
        }
        
        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Authenticate to access your personal metrics"
            )
            
            await MainActor.run {
                self.isAuthenticated = success
            }
        } catch {
            await MainActor.run {
                self.authenticationError = error
            }
        }
    }
    
    func requiresAuthentication() -> Bool {
        return UserDefaults.standard.bool(forKey: "requiresBiometricAuth")
    }
}
```

## Testing Strategy

### 1. Unit Tests

**Guest Service Tests:**
```swift
import XCTest
@testable import mLog

class GuestDataServiceTests: XCTestCase {
    var guestService: GuestDataService!
    
    override func setUp() {
        super.setUp()
        guestService = GuestDataService()
        guestService.createTestSession()
    }
    
    override func tearDown() {
        guestService.clearAllData()
        super.tearDown()
    }
    
    func testCreateDefaultMetrics() {
        // Given
        XCTAssertEqual(guestService.metrics.count, 0)
        
        // When
        guestService.createDefaultMetrics()
        
        // Then
        XCTAssertEqual(guestService.metrics.count, 5)
        XCTAssertTrue(guestService.metrics.contains { $0.name == "Mood" })
        XCTAssertTrue(guestService.metrics.contains { $0.name == "Energy" })
    }
    
    func testLogEntry() {
        // Given
        guestService.createDefaultMetrics()
        let moodMetric = guestService.metrics.first { $0.name == "Mood" }!
        
        // When
        guestService.logEntry(metricId: moodMetric.id, value: 8)
        
        // Then
        XCTAssertEqual(guestService.entries.count, 1)
        XCTAssertEqual(guestService.entries.first?.metricId, moodMetric.id)
        XCTAssertEqual(guestService.entries.first?.value as? Int, 8)
    }
    
    func testDataRetention() {
        // Given
        guestService.createDefaultMetrics()
        let oldDate = Calendar.current.date(byAdding: .day, value: -35, to: Date())!
        
        // When
        guestService.addTestEntry(loggedAt: oldDate)
        guestService.performRetentionCleanup()
        
        // Then
        XCTAssertEqual(guestService.entries.count, 0)
    }
}
```

### 2. UI Tests

**Onboarding Flow Tests:**
```swift
import XCTest

class OnboardingUITests: XCTestCase {
    var app: XCUIApplication!
    
    override func setUp() {
        super.setUp()
        app = XCUIApplication()
        app.launchArguments = ["--uitesting"]
        app.launch()
    }
    
    func testGuestOnboardingFlow() {
        // Welcome screen
        XCTAssertTrue(app.staticTexts["Start logging your life instantly"].exists)
        app.buttons["Get Started"].tap()
        
        // Metric selection
        XCTAssertTrue(app.staticTexts["Choose Your First Metrics"].exists)
        
        // Select 3 metrics
        app.buttons["Mood"].tap()
        app.buttons["Energy"].tap()
        app.buttons["Water"].tap()
        
        XCTAssertTrue(app.buttons["Next"].isEnabled)
        app.buttons["Next"].tap()
        
        // First log tutorial
        XCTAssertTrue(app.staticTexts["Log Your First Entry"].exists)
        app.buttons["Mood"].tap()
        
        // Dashboard preview
        XCTAssertTrue(app.staticTexts["Your Insights"].exists)
        app.buttons["Start Logging"].tap()
        
        // Main app should be visible
        XCTAssertTrue(app.tabBars.buttons["Log"].exists)
    }
    
    func testQuickLogging() {
        completeOnboarding()
        
        // Test quick action logging
        app.tabBars.buttons["Log"].tap()
        app.buttons["Mood"].tap()
        
        // Should show success feedback
        XCTAssertTrue(app.staticTexts["Entry logged successfully!"].waitForExistence(timeout: 2))
        
        // Verify entry appears in dashboard
        app.tabBars.buttons["Insights"].tap()
        XCTAssertTrue(app.staticTexts["Mood: 7"].exists)
    }
    
    private func completeOnboarding() {
        if app.buttons["Get Started"].exists {
            app.buttons["Get Started"].tap()
            
            app.buttons["Mood"].tap()
            app.buttons["Energy"].tap()
            app.buttons["Water"].tap()
            app.buttons["Next"].tap()
            
            app.buttons["Mood"].tap()
            app.buttons["Start Logging"].tap()
        }
    }
}
```

This technical design provides a comprehensive foundation for building a high-performance, secure, and user-friendly iOS application that delivers the mLog vision while maintaining the guest-first approach for maximum accessibility and user adoption.