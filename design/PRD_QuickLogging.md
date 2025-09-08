# Quick Logging - Feature PRD

## Overview
Quick Logging is the core feature that enables users to capture any type of data with minimal friction. This feature set encompasses all input methods and the logging flow from intent to storage.

## User Stories

### As a user, I want to:
1. Log data in under 3 seconds from app open
2. Use voice to log without typing
3. Log multiple metrics in one action
4. Access logging from anywhere (widget, notification, shortcuts)
5. Log retroactively (past events)
6. Have smart defaults based on context (time, location)
7. Quickly repeat common logs

## Feature Requirements

### 1. Input Methods

#### 1.1 Quick Actions Grid
- **Description:** Home screen grid of customizable quick-log buttons
- **Specifications:**
  - 2x3 default grid, expandable to 3x4
  - Each button represents a metric + common value
  - Long press to customize
  - Drag to reorder
  - Visual indicators (icons, colors)
- **Examples:**
  - "Water +1 glass" button
  - "Mood: Good" button
  - "Exercise: 30 min run" button

#### 1.2 Voice Input
- **Description:** Speak to log naturally
- **Specifications:**
  - Activated via mic button or "Hey [AppName]"
  - Natural language processing
  - Multi-metric parsing ("Had coffee at 9am and feeling energetic")
  - Confirmation before saving
  - Background listening option (with permission)
- **Supported Phrases:**
  - "Log 8 hours of sleep"
  - "Ate pizza for lunch, 7 out of 10 mood"
  - "Ran 5 miles in 45 minutes"

#### 1.3 Chat Interface
- **Description:** Conversational logging via text
- **Specifications:**
  - AI-powered chat bot
  - Understands context and follows up
  - Suggests metrics based on input
  - Batch logging support
- **Example Flow:**
  - User: "Just finished workout"
  - Bot: "Great! What type of exercise?"
  - User: "30 min weights"
  - Bot: "Logged! How do you feel? (1-10)"

#### 1.4 Photo Capture
- **Description:** Visual logging with automatic tagging
- **Specifications:**
  - Quick camera access
  - AI recognition for food, activities
  - Manual tagging option
  - Multiple photos per entry
  - Text overlay capability

#### 1.5 Gesture & Shortcuts
- **Description:** System-level quick access
- **Specifications:**
  - iOS: Shortcuts app integration, Back Tap
  - Android: Quick Settings tile, Assistant routines
  - Force Touch / Long press from app icon
  - Share sheet extension
  - URL scheme support

### 2. Smart Features

#### 2.1 Predictive Input
- **Algorithm:** ML-based on user patterns
- **Features:**
  - Time-based suggestions (morning = sleep log)
  - Location-based (gym = workout log)
  - Sequence detection (coffee → energy level)
  - Pre-filled values based on history

#### 2.2 Batch Logging
- **Description:** Log multiple related items together
- **Features:**
  - Multi-select mode
  - Template creation
  - "Log my morning routine" shortcuts
  - Undo/redo support

#### 2.3 Retroactive Logging
- **Description:** Log events from the past
- **Features:**
  - Time picker with smart defaults
  - Calendar view for date selection
  - "Yesterday", "This morning" quick options
  - Bulk historical import

### 3. UI/UX Specifications

#### 3.1 Speed Optimizations
- Instant launch to logging screen
- Predictive loading of common metrics
- Offline-first with background sync
- Haptic feedback for confirmations
- Auto-dismiss after successful log

#### 3.2 Visual Design
- High contrast for outdoor use
- Dark mode support
- Customizable themes per metric
- Clear visual confirmations
- Accessibility compliant (VoiceOver, TalkBack)

#### 3.3 Input Validation
- Smart number parsing ("five" → 5)
- Unit conversion ("1h 30m" → 90 minutes)
- Range validation with warnings
- Duplicate detection
- Required field indicators

### 4. Widget Specifications

#### iOS Widget
- Small: Single metric quick log
- Medium: 3-metric grid
- Large: 6-metric grid with recent logs
- Lockscreen widget support

#### Android Widget
- 1x1: Single metric
- 2x2: 4-metric grid
- 4x2: Scrollable metric list
- Resizable with adaptive layout

### 5. Notification-Based Logging
- **Smart Reminders:**
  - Time-based ("Log your mood")
  - Location-based ("At gym? Log workout")
  - Pattern-based ("Usually log water by now")
- **Interactive Notifications:**
  - Quick reply to log
  - Action buttons for common values
  - Snooze options

## Technical Specifications

### Performance Requirements
- App launch to log: <1 second
- Voice processing: <2 seconds
- Sync time: <500ms per entry
- Offline queue: Unlimited
- Battery impact: <2% daily

### API Endpoints
```
POST /api/v1/logs/quick
POST /api/v1/logs/batch
POST /api/v1/logs/voice
GET /api/v1/logs/suggestions
```

### Data Model
```json
{
  "log_id": "uuid",
  "user_id": "uuid",
  "metric_id": "uuid",
  "value": "mixed",
  "timestamp": "iso8601",
  "input_method": "enum",
  "location": "geojson",
  "attachments": ["urls"],
  "tags": ["strings"],
  "device_context": {}
}
```

## Success Metrics
- Time to log: <3 seconds for 90% of logs
- Input method adoption: 30% voice, 50% quick actions
- Widget usage: 40% of DAU
- Log success rate: >95%
- User satisfaction: 4.5+ star rating

## A/B Testing Plan
1. Quick action grid sizes (2x3 vs 3x4)
2. Voice activation methods
3. Confirmation screens vs auto-save
4. Widget layouts
5. Reminder frequencies

## Privacy & Security
- Voice data processed on-device when possible
- Location data optional and obfuscated
- All logs encrypted at rest
- No logs in analytics/crashlytics
- Clear data retention policies

## Launch Plan
1. Beta: Core quick actions + voice
2. V1: Add widgets and notifications
3. V2: Chat interface and photo capture
4. V3: Advanced shortcuts and automation