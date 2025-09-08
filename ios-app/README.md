# mLog iOS

Universal Life Logging iOS Application

## Overview

mLog is a native iOS application built with SwiftUI that enables users to track any aspect of their life with minimal friction. The app features a guest-first approach, allowing immediate value delivery before requiring account creation.

## Requirements

- Xcode 15.0 or later
- iOS 15.0 or later
- Swift 5.8 or later

## Project Setup

1. Clone the repository:
   ```bash
   git clone <repository-url>
   cd mlog-ios
   ```

2. Open the project in Xcode:
   ```bash
   open mLog.xcodeproj
   ```

3. Configure signing:
   - Select the mLog target
   - Set your development team in Signing & Capabilities
   - Ensure Bundle Identifier is set to `com.mlog.ios`

4. Build and run the project:
   - Select a simulator or connected device
   - Press Cmd+R to build and run

## Architecture

The app follows MVVM architecture with:
- **SwiftUI** for declarative UI
- **Combine** for reactive programming
- **SQLite + SQLCipher** for encrypted guest data storage
- **Core Data + CloudKit** for registered user sync

## Project Structure

```
mLog/
├── App/                    # App lifecycle and configuration
├── Core/                   # Shared infrastructure
│   ├── Architecture/       # MVVM base classes and DI
│   ├── Data/              # Database and networking
│   ├── Utils/             # Helper utilities
│   └── Extensions/        # Swift extensions
├── Features/              # Feature modules
│   ├── Guest/             # Guest mode functionality
│   ├── Logging/           # Entry logging
│   ├── Analytics/         # Data visualization
│   ├── Settings/          # App settings
│   └── Onboarding/        # User onboarding
├── UI/                    # UI components and theme
│   ├── Theme/             # Colors, typography, spacing
│   ├── Components/        # Reusable UI components
│   └── Navigation/        # Navigation infrastructure
├── Widgets/               # Home screen widgets
└── Tests/                 # Unit, UI, and performance tests
```

## Features

### Phase 1 (Current)
- ✅ Project setup and configuration
- 🚧 Guest mode with local data storage
- 🚧 Basic logging interface
- 🚧 Simple analytics dashboard

### Phase 2 (Planned)
- Voice input with Speech framework
- Natural language processing
- Home screen widgets
- Quick action improvements

### Phase 3 (Planned)
- Advanced analytics with Core ML
- Apple ecosystem integration
- HealthKit sync
- Siri Shortcuts

## Development Guidelines

### Code Style
- Follow Swift API Design Guidelines
- Use SwiftLint for consistent formatting
- Prefer value types over reference types
- Use meaningful variable and function names

### Architecture Patterns
- ViewModels should not import UIKit
- Use Combine for reactive data flow
- Keep Views lightweight and declarative
- Implement proper error handling

### Testing
- Maintain >85% unit test coverage
- Write UI tests for critical user flows
- Include performance tests for database operations

## Contributing

1. Create a feature branch from `develop`
2. Follow the coding standards and architecture patterns
3. Write tests for new functionality
4. Update documentation as needed
5. Submit a pull request for review

## License

Copyright © 2024 mLog. All rights reserved.