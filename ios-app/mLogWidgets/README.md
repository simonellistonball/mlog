# mLog Widgets Implementation

This directory contains the complete WidgetKit implementation for the mLog iOS app, providing users with powerful Home Screen widgets for quick metric logging and activity overview.

## Architecture Overview

The widget implementation follows WidgetKit best practices and integrates seamlessly with the existing guest-mode architecture of the main app.

### Key Components

1. **Main Widget Bundle** (`mLogWidgets.swift`)
   - Entry point defining all three widget types
   - Small, Medium, and Large widget configurations
   - Preview providers for development

2. **Data Layer** (`Data/`)
   - `SharedWidgetData.swift`: Optimized data models for widgets
   - `WidgetDataManager.swift`: App Groups-based data sharing manager

3. **Timeline Providers** (`Providers/`)
   - Smart refresh logic for different widget types
   - Battery-efficient update scheduling
   - Context-aware data loading

4. **Views** (`Views/`)
   - `SmallWidget.swift`: Single metric quick-log button
   - `MediumWidget.swift`: 2x2 grid of favorite metrics
   - `LargeWidget.swift`: Activity overview with recent entries
   - `WidgetPlaceholders.swift`: Gallery and loading states

5. **Configuration** (`Configuration/`)
   - Intent-based widget customization
   - User preference management
   - Validation and error handling

6. **Deep Linking** (`Intents/`)
   - URL scheme handling for widget interactions
   - App intents for iOS 16+ interactive features
   - Legacy intent support for iOS 14-15

## Widget Types

### Small Widget (Quick Log)
- Single metric display with quick-log functionality
- Shows last logged value and time since last log
- Configurable metric selection via widget editing
- Privacy-aware value display

### Medium Widget (Metrics Grid)
- 2x2 grid of up to 4 favorite metrics
- Progress indicators for today's logging
- Smart prioritization of unlogged metrics
- Quick action buttons for each metric

### Large Widget (Activity Overview)
- Recent entries timeline (last 3 entries)
- Quick action buttons for favorite metrics
- Daily statistics and streak information
- Motivational empty state for new users

## Data Sharing Architecture

### App Groups Configuration
The widgets share data with the main app using App Groups:
- **App Group ID**: `group.com.mlog.app.shared`
- **Shared Container**: Used for JSON data files and preferences
- **UserDefaults Suite**: For quick preference access

### Data Flow
1. **Main App → Widget**:
   - App saves widget data using `WidgetDataManager.shared.updateFromGuestData()`
   - Data includes metrics, recent entries, favorites, and statistics
   - Widget timelines refresh automatically

2. **Widget → Main App**:
   - Widget interactions create deep links with URL schemes
   - Main app handles URLs through `WidgetURLHandler`
   - Actions trigger appropriate navigation and logging

## URL Scheme Handling

The widgets use a comprehensive URL scheme for deep linking:

- `mlog://quicklog?metricId=<id>` - Quick log a metric
- `mlog://increment?metricId=<id>&amount=<value>` - Increment numeric metric
- `mlog://decrement?metricId=<id>&amount=<value>` - Decrement numeric metric
- `mlog://metric?id=<id>` - Open specific metric detail
- `mlog://open` - Open main app
- `mlog://logging` - Open logging screen
- `mlog://analytics` - Open analytics screen

## Setup Instructions

### 1. Xcode Project Configuration

Add a new Widget Extension target to the project:

```bash
# In Xcode:
1. File → New → Target
2. Select "Widget Extension"
3. Product Name: "mLogWidgets"
4. Include Configuration Intent: Yes
```

### 2. App Groups Setup

Configure App Groups for data sharing:

```swift
// In both main app and widget targets:
1. Capabilities → App Groups → Enable
2. Add group: "group.com.mlog.app.shared"
```

### 3. Info.plist Configuration

Add URL schemes to the main app's Info.plist:

```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLName</key>
        <string>com.mlog.widget-actions</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>mlog</string>
        </array>
    </dict>
</array>
```

### 4. Integration with Main App

Add this code to your main app's initialization:

```swift
// In mLogApp.swift or similar
func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
    return WidgetURLHandler.shared.handleURL(url)
}

// Set up widget URL handling in your SceneDelegate or App
.onOpenURL { url in
    _ = WidgetURLHandler.shared.handleURL(url)
}
```

### 5. Data Integration

Integrate widget data updates in your existing data flow:

```swift
// When metrics or entries change:
let dataManager = WidgetDataManager.shared
dataManager.updateFromGuestData(
    metrics: guestMetrics,
    entries: guestEntries, 
    favoriteMetricIds: favoriteMetricIds
)

// This will automatically update widget timelines
```

## Privacy and Security

### Privacy Considerations
- **Lock Screen Privacy**: Widget values can be hidden in privacy mode
- **Sensitive Data**: Only display appropriate metric values on lock screen
- **Data Minimization**: Widgets only store essential display data

### Security Measures
- **App Groups Sandboxing**: Data isolated within app group container
- **Intent Validation**: All widget actions validated before execution
- **URL Scheme Security**: Deep links validated and sanitized

## Performance Optimization

### Battery Efficiency
- **Smart Refresh**: Widgets refresh based on usage patterns
- **Minimal Data**: Only essential data stored for widget display
- **Timeline Management**: Efficient timeline entry generation

### Memory Management
- **Data Compression**: Optimized data structures for widgets
- **Cache Management**: Automatic cleanup of stale data
- **Resource Limits**: Respects widget memory constraints

## Testing and Development

### Widget Preview
Use the provided preview providers for development:

```swift
struct Widget_Previews: PreviewProvider {
    static var previews: some View {
        // Use existing preview implementations
        SmallWidgetView(entry: sampleEntry)
            .previewContext(WidgetPreviewContext(family: .systemSmall))
    }
}
```

### Testing Deep Links
Test widget interactions using URL schemes:

```swift
// Test in simulator or device
if let url = URL(string: "mlog://quicklog?metricId=test-id") {
    UIApplication.shared.open(url)
}
```

### Debug Data Flow
Monitor widget data updates:

```swift
// Add logging to WidgetDataManager for debugging
let data = WidgetDataManager.shared.loadWidgetData()
print("Widget data loaded: \(data?.metrics.count ?? 0) metrics")
```

## Future Enhancements

### Interactive Widgets (iOS 17+)
- Button-based interactions for quick logging
- In-widget value adjustments
- Real-time feedback without app launch

### Advanced Features
- Smart suggestions based on time and location
- Trend indicators and insights
- Multiple widget configurations per user

### Integration Opportunities
- Siri Shortcuts integration
- Apple Watch complications
- Focus mode awareness

## Troubleshooting

### Common Issues

1. **Widget Not Updating**:
   - Check App Groups configuration
   - Verify data is being saved to shared container
   - Ensure timeline refresh is called after data updates

2. **Deep Links Not Working**:
   - Verify URL scheme registration in Info.plist
   - Check WidgetURLHandler is properly integrated
   - Test URL format and parameters

3. **Configuration Intent Issues**:
   - Ensure Intent Definition file is properly configured
   - Verify intent handler implementation
   - Check data availability for intent options

### Debugging Commands

```bash
# Check App Groups container
xcrun simctl get_app_container booted com.mlog.app data

# Monitor widget timeline updates
log stream --predicate 'subsystem == "com.apple.chronod"'
```

## File Structure

```
mLogWidgets/
├── mLogWidgets.swift              # Main widget bundle
├── Data/
│   ├── SharedWidgetData.swift     # Data models
│   └── WidgetDataManager.swift    # Data sharing manager
├── Providers/
│   └── WidgetTimelineProvider.swift # Timeline management
├── Views/
│   ├── SmallWidget.swift          # Small widget view
│   ├── MediumWidget.swift         # Medium widget view
│   ├── LargeWidget.swift          # Large widget view
│   └── WidgetPlaceholders.swift   # Gallery and placeholders
├── Configuration/
│   └── WidgetConfiguration.swift  # Intent configuration
├── Intents/
│   └── QuickLogIntent.swift       # Deep linking and intents
└── README.md                      # This documentation
```

This implementation provides a comprehensive, production-ready widget system that enhances the mLog app's usability and engagement through native iOS Home Screen integration.