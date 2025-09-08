#!/usr/bin/env swift

import Foundation

// Simple validation script to verify project structure and files
print("🔍 Validating mLog iOS Project Setup...")

let fileManager = FileManager.default
let currentPath = fileManager.currentDirectoryPath

// Check essential files exist
let requiredFiles = [
    "mLog.xcodeproj/project.pbxproj",
    "mLog/mLogApp.swift", 
    "mLog/ContentView.swift",
    "mLog/Assets.xcassets/Contents.json",
    "Package.swift",
    ".gitignore",
    "README.md"
]

var validationPassed = true

for file in requiredFiles {
    let filePath = "\(currentPath)/\(file)"
    if fileManager.fileExists(atPath: filePath) {
        print("✅ Found: \(file)")
    } else {
        print("❌ Missing: \(file)")
        validationPassed = false
    }
}

// Check folder structure
let requiredDirectories = [
    "mLog/Core/Architecture",
    "mLog/Core/Data", 
    "mLog/Core/Utils",
    "mLog/Features/Guest/Views",
    "mLog/Features/Logging/Views",
    "mLog/UI/Theme",
    "mLog/UI/Components",
    "Tests/UnitTests"
]

for directory in requiredDirectories {
    let dirPath = "\(currentPath)/\(directory)"
    var isDirectory: ObjCBool = false
    if fileManager.fileExists(atPath: dirPath, isDirectory: &isDirectory) && isDirectory.boolValue {
        print("✅ Directory: \(directory)")
    } else {
        print("❌ Missing directory: \(directory)")
        validationPassed = false
    }
}

if validationPassed {
    print("\n🎉 Project setup validation PASSED!")
    print("✨ mLog iOS project is properly configured")
} else {
    print("\n❌ Project setup validation FAILED!")
    exit(1)
}