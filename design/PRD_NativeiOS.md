# Native iOS Application - Product Requirements Document

## Executive Summary

The mLog native iOS application delivers the full power of universal life logging with native iOS performance, deep system integration, and Apple ecosystem features. Built with Swift and SwiftUI, the app provides sub-second logging experiences, comprehensive offline support, and seamless integration with Apple's health and productivity ecosystems. The app features a guest-first approach, allowing immediate value delivery before requiring any user commitment.

## Product Vision

Create the most intuitive and powerful life logging experience on iOS by leveraging native capabilities like Siri Shortcuts, HealthKit integration, Live Activities, and Lock Screen widgets to make data capture effortless and insights actionable. Users can experience the full value of life logging immediately, with optional account creation for advanced features and cross-device sync.

## Key Value Propositions

1. **Instant Value** - Start logging immediately without registration or setup friction
2. **Native Performance** - Swift/SwiftUI implementation for 60fps animations and instant responsiveness
3. **Apple Ecosystem Integration** - HealthKit, Siri, Shortcuts, Watch, and iCloud seamless connectivity
4. **Privacy Leadership** - Local data processing with on-device ML and user-controlled sync
5. **Accessibility Excellence** - Full VoiceOver, Dynamic Type, and assistive technology support
6. **Advanced iOS Features** - Live Activities, Lock Screen widgets, Focus modes, and Handoff

---

## Target Users

### Primary Segments
- **Health-conscious iOS users** (25-45) who already use Apple Health
- **Productivity enthusiasts** using Apple's ecosystem for work/life optimization
- **Privacy-focused individuals** who prefer on-device processing
- **Curious newcomers** who want to try life logging without commitment

### User Personas
- **Sarah, 32, Marketing Manager**: Uses iPhone, Apple Watch, tracks fitness with Apple Health, wants to add mood/energy tracking
- **David, 28, Software Engineer**: Power user of iOS shortcuts and automation, wants comprehensive life metrics
- **Lisa, 41, Health Coach**: Professional who needs client tracking capabilities, values privacy and data control
- **Mike, 24, College Student**: Curious about habit tracking but hesitant to create accounts, wants to try before committing

---

## Guest-First User Flow

### 1. Immediate Value Delivery

**App Launch Experience (Guest Mode):**
1. **Welcome Screen**: "Start logging your life in 3 seconds" with skip option
2. **Quick Metric Selection**: Choose 3-5 pre-built metrics (mood, energy, water, sleep, exercise)
3. **First Log Tutorial**: Interactive tutorial showing tap-to-log functionality
4. **Immediate Insights**: Show basic patterns after 3-5 entries
5. **Gradual Feature Discovery**: Unlock features through usage (voice, charts, trends)

**Guest Mode Capabilities:**
- Full logging functionality for up to 5 metrics
- 30-day data retention with local storage
- Basic analytics and trend visualization
- Voice logging and Siri shortcuts
- Widget creation and home screen integration
- Export data to Files app or share

### 2. Registration Incentives

**Progressive Registration Prompts:**
- **Day 3**: "Love your insights? Create account to never lose your data"
- **Day 7**: "Unlock unlimited metrics and advanced analytics"
- **Day 14**: "Add cross-device sync and backup your 2 weeks of data"
- **Data Export**: "Want to keep this data? Sign up to preserve your insights"

**Account Creation Benefits:**
- Preserve all guest data during registration
- Unlock unlimited custom metrics
- Cross-device synchronization
- Advanced AI insights and predictions
- HealthKit integration and data import
- Cloud backup and data export
- Family sharing and collaboration features

### 3. Seamless Data Migration

**Guest-to-User Transition:**
- One-tap Apple Sign In preserves all guest data
- Automatic migration of metrics, entries, and preferences
- Immediate sync setup with zero data loss
- Retroactive application of premium features to existing data
- Confirmation screen showing preserved data and new capabilities

---

## Core Features & Requirements

### 1. Quick Logging System

**1.1 Multi-Modal Input (Available in Guest Mode)**
- **Tap-to-Log**: One-tap logging for favorite metrics from home screen widgets
- **Voice Input**: Native Speech Recognition with on-device processing
- **Siri Integration**: "Hey Siri, log my mood as 8" natural language commands
- **Apple Watch**: Quick logging from wrist with haptic feedback (requires account)
- **Lock Screen Widgets**: iOS 16+ interactive widgets for instant access

**1.2 Smart Shortcuts Integration (Requires Account)**
- Pre-built Siri Shortcuts for common logging patterns
- Automated triggers based on location, time, or app usage
- Voice shortcuts with personalized phrases
- Integration with iOS Shortcuts app for complex workflows

**1.3 Context-Aware Logging (Progressive Unlock)**
- Location-based automatic logging (home, office, gym) - Premium
- Time-based suggestions (morning energy, bedtime mood) - Day 3+
- Activity correlation (workout detected → suggest energy level) - Premium
- Calendar integration for context-aware prompts - Premium

### 2. Guest Mode Features

**2.1 Core Functionality**
- 5 pre-built metrics with customizable names and scales
- Unlimited logging for included metrics
- 30-day data retention with local storage
- Basic trend visualization (line charts, weekly summaries)
- Data export to CSV or share as images
- Voice logging with on-device speech recognition

**2.2 Limited Analytics**
- Weekly and monthly trend views
- Simple correlations between metrics
- Basic streak tracking and achievements
- Pattern recognition (best/worst days)
- Goal setting with progress tracking

**2.3 Widget Support**
- Home screen widgets for quick logging
- Lock screen widgets (iOS 16+)
- Smart Stack integration
- Customizable widget appearance

### 3. Premium Features (Account Required)

**3.1 Apple Ecosystem Integration**
- Bi-directional HealthKit sync
- Apple Watch app with complications
- iCloud sync across devices
- Handoff and Continuity support
- Family sharing capabilities

**3.2 Advanced Analytics**
- Unlimited custom metrics
- Advanced correlation analysis
- Predictive insights with Core ML
- Automated pattern recognition
- Custom dashboard creation

**3.3 Productivity Features**
- Calendar integration
- Location-based automation
- Focus mode integration
- Advanced Siri Shortcuts
- Workflow automation

### 4. Native iOS UI/UX

**4.1 SwiftUI Interface**
- Modern iOS design language with dynamic colors
- Smooth 60fps animations and transitions
- Native iOS navigation patterns and gestures
- Adaptive layouts for all screen sizes

**4.2 Accessibility**
- Full VoiceOver support with custom labels
- Dynamic Type scaling for text
- High contrast and reduced motion support
- Voice Control compatibility
- Switch Control navigation support

**4.3 iOS-Specific Features**
- Live Activities for ongoing tracking sessions (Premium)
- Lock Screen widgets (iOS 16+)
- Focus mode integration and filtering (Premium)
- Spotlight search for metrics and entries
- Share Sheet integration for quick export

### 5. Data Management & Privacy

**5.1 Local-First Architecture**
- SQLite database with encryption at rest
- Full offline functionality with sync when available
- Local search and analysis capabilities
- Export in standard formats (CSV, JSON, PDF)

**5.2 Guest Privacy Protection**
- No account creation required for core functionality
- All data stored locally with device encryption
- No cloud storage or tracking in guest mode
- Clear privacy messaging about local-only data

**5.3 Premium Privacy Features**
- Granular data sharing permissions
- On-device processing for sensitive operations
- App Tracking Transparency compliance
- Biometric authentication (Face ID, Touch ID)
- iCloud backup with end-to-end encryption

---

## Guest Mode Technical Implementation

### 1. Local Data Architecture

**Guest Storage System:**
```swift
// Guest data stored in local SQLite with UUID-based identification
struct GuestSession {
    let sessionId: UUID
    let createdAt: Date
    let metrics: [GuestMetric]
    let entries: [GuestEntry]
    let preferences: GuestPreferences
}

// Migration-ready data structure
struct GuestMetric {
    let id: UUID
    let name: String
    let type: MetricType
    let config: MetricConfiguration
    let isCustom: Bool = false
}
```

**Data Retention Policy:**
- 30-day automatic cleanup for guest data
- Export warning at day 25 with registration prompt
- Grace period extension for active users
- Secure deletion after retention period

### 2. Feature Gating System

**Progressive Feature Unlock:**
```swift
enum FeatureGate {
    case guestMode
    case registeredUser
    case premiumUser
    
    func allows(_ feature: AppFeature) -> Bool {
        switch (self, feature) {
        case (.guestMode, .basicLogging): return true
        case (.guestMode, .voiceLogging): return true
        case (.guestMode, .basicAnalytics): return true
        case (.guestMode, .healthKitSync): return false
        case (.registeredUser, .unlimitedMetrics): return true
        case (.premiumUser, .advancedAnalytics): return true
        default: return false
        }
    }
}
```

**Upgrade Prompts:**
- Contextual feature discovery
- Non-intrusive upgrade suggestions
- Value-focused messaging
- Clear benefit communication

---

## User Experience Design

### 1. App Launch & Onboarding

**First Launch Experience (Guest Mode):**
1. **Instant Start**: "Start logging now" prominent button
2. **Quick Setup**: Choose 3-5 metrics from visual grid
3. **First Log**: Interactive tutorial with haptic feedback
4. **Immediate Value**: Show first data point and encourage second log
5. **Widget Setup**: Optional home screen widget creation

**Registration Flow (When Ready):**
1. Apple Sign In with data preservation messaging
2. Data migration confirmation screen
3. New feature unlock celebration
4. Optional HealthKit permissions
5. Premium feature tour

**Progressive Disclosure:**
- Core features available immediately
- Advanced features revealed through usage
- Contextual tips and feature discovery
- Optional tutorial videos for complex features

### 2. Navigation Structure

**Tab Bar Navigation:**
- **Log**: Quick logging interface (primary tab)
- **Insights**: Analytics and trends (limited in guest mode)
- **Metrics**: Metric management (limited to 5 in guest mode)
- **More**: Settings, upgrade, export (guest) / Profile (registered)

**Guest Mode Limitations:**
- "Upgrade" badges on premium features
- Clear value propositions for locked features
- Easy access to account creation
- Data preservation guarantees

### 3. Guest-to-Premium Migration

**Seamless Account Creation:**
- Apple Sign In integration
- "Keep your data" prominent messaging
- Instant feature unlock after registration
- Retroactive premium feature application
- Migration success confirmation

**Data Preservation:**
- Zero data loss during migration
- Existing widgets continue working
- Siri shortcuts remain functional
- Historical data maintains continuity

---

## Monetization Strategy

### Guest Mode Value Proposition
- **Free Forever**: Core logging with 5 metrics
- **No Time Limits**: Use guest mode indefinitely
- **Export Anytime**: Never lose your data
- **Privacy First**: No tracking or data collection

### Premium Upgrade Incentives
- **Unlimited Metrics**: Beyond the 5-metric limit
- **Advanced Analytics**: AI insights and predictions
- **Cross-Device Sync**: Access data anywhere
- **HealthKit Integration**: Comprehensive health picture
- **Premium Support**: Priority customer service

### Pricing Strategy
- **Free**: Guest mode with 5 metrics, 30-day retention
- **Pro**: $4.99/month - Unlimited metrics, sync, advanced analytics
- **Premium**: $9.99/month - AI insights, automation, team features
- **Lifetime**: $79.99 - One-time purchase for Pro features

---

## Guest Mode Success Metrics

### Engagement Metrics
- **Guest Activation**: 80% complete first log within 24 hours
- **Guest Retention**: 40% return on day 2, 25% on day 7
- **Feature Discovery**: 60% try voice logging within first week
- **Widget Adoption**: 30% add home screen widget

### Conversion Metrics
- **Registration Rate**: 15% of guests create accounts within 30 days
- **Conversion Timing**: Average 8 days from install to registration
- **Premium Upgrade**: 25% of registered users upgrade within 30 days
- **Data Migration**: 99% successful guest data preservation

### Usage Patterns
- **Daily Logs**: Average 3.2 logs per active day (guest mode)
- **Metric Usage**: Average 3.8 of 5 available metrics used
- **Session Length**: 45 seconds average logging session
- **Return Frequency**: 65% of 7-day active guests log 4+ days

---

## Risk Mitigation

### Guest Mode Risks
- **Data Loss Concerns**: Clear export options and migration guarantees
- **Feature Limitation Frustration**: Transparent upgrade benefits
- **Privacy Confusion**: Clear local-only messaging for guest mode
- **Abandoned Accounts**: Retention campaigns and value reinforcement

### Technical Risks
- **Data Migration Failures**: Extensive testing and rollback procedures
- **Storage Limitations**: Efficient local storage and cleanup
- **Performance Impact**: Optimized guest mode with minimal overhead
- **Security Concerns**: Local encryption and secure data handling

---

## Competitive Advantages

1. **Zero Friction Start**: Begin logging immediately without any setup
2. **Guest Mode Privacy**: Complete functionality without data collection
3. **Seamless Upgrade**: Preserve all data during account creation
4. **iOS Native Integration**: Deep system integration unavailable to competitors
5. **Transparent Value**: Clear benefits for each upgrade tier

---

This PRD establishes a guest-first approach that removes all barriers to trying mLog while providing clear incentives for account creation and premium upgrades, all while maintaining the deep iOS integration that sets the app apart from competitors.