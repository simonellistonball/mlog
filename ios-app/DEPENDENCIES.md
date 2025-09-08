# mLog iOS Dependencies

## Core Dependencies

This document lists all third-party dependencies used in the mLog iOS application.

### Database & Storage
- **SQLite.swift** (0.14.1+)
  - Purpose: SQLite database wrapper with type-safe queries
  - License: MIT
  - Usage: Guest mode data storage with encryption support
  - Repository: https://github.com/stephencelis/SQLite.swift

### Security
- **KeychainAccess** (4.2.2+)
  - Purpose: Simple wrapper for iOS Keychain Services
  - License: MIT
  - Usage: Secure storage of encryption keys and tokens
  - Repository: https://github.com/kishikawakatsumi/KeychainAccess

### UI & Animation
- **Lottie for iOS** (4.3.4+)
  - Purpose: Render After Effects animations natively
  - License: Apache 2.0
  - Usage: Onboarding animations and loading states
  - Repository: https://github.com/airbnb/lottie-ios

### Data Visualization
- **DGCharts** (5.0.0+)
  - Purpose: Beautiful charts for iOS/tvOS/macOS
  - License: Apache 2.0
  - Usage: Analytics dashboard and data visualization
  - Repository: https://github.com/danielgindi/Charts
  - Note: Fallback for iOS 15 since Swift Charts requires iOS 16+

## Native Frameworks Used

### Apple Frameworks
- **SwiftUI** - Declarative UI framework
- **Combine** - Reactive programming framework
- **Foundation** - Core utilities and data types
- **UIKit** - UI bridges where SwiftUI limitations exist
- **Speech** - Voice recognition (Phase 2)
- **WidgetKit** - Home screen widgets (Phase 2)
- **CloudKit** - User data sync (Phase 5)
- **HealthKit** - Health data integration (Phase 5)
- **SiriKit** - Siri shortcuts integration (Phase 4)

## Update Policy

### Automatic Updates
- Patch versions (x.x.X) are automatically accepted
- Minor versions (x.X.x) require manual review

### Major Version Updates
- Major versions (X.x.x) require thorough testing
- All dependencies should be updated together when possible
- Update iOS deployment target only when necessary

## Security Considerations

### SQLite.swift
- Supports encryption via SQLCipher
- Regular security updates monitored
- No known vulnerabilities in current version

### KeychainAccess
- Wrapper around iOS Keychain (system security)
- Minimal attack surface
- Regular maintenance and updates

### Lottie
- Animation files should be validated before inclusion
- No network access required for local animations
- Well-maintained by Airbnb

### DGCharts
- Pure UI library with no network access
- Large community and active maintenance
- No sensitive data handling

## Build Performance Impact

| Dependency | Build Time Impact | Binary Size Impact |
|------------|-------------------|-------------------|
| SQLite.swift | Low | ~500KB |
| KeychainAccess | Minimal | ~50KB |
| Lottie | Medium | ~2MB |
| DGCharts | Medium | ~1.5MB |

## Testing Strategy

Dependencies are tested through:
1. Basic import verification in `DependencyTest.swift`
2. Integration tests for critical functionality
3. Performance benchmarks for database operations
4. UI tests for chart rendering

## Troubleshooting

### Common Issues
1. **Build failures**: Clean build folder and reset package caches
2. **Version conflicts**: Check minimum iOS version requirements
3. **Missing symbols**: Verify all dependencies are properly linked

### Resolution Steps
```bash
# Clean and rebuild
Product > Clean Build Folder
File > Packages > Reset Package Caches

# Update packages
File > Packages > Update to Latest Package Versions
```