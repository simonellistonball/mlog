//
//  DependencyTest.swift
//  mLog
//
//  Created by mLog Development Team.
//  Test file to verify all dependencies are properly integrated
//

import Foundation
import SQLite
import KeychainAccess
import Lottie
import DGCharts

#if DEBUG
/// Test class to verify all dependencies can be imported and used
struct DependencyTest {
    
    static func verifyDependencies() -> Bool {
        var testsPassed = true
        
        // Test SQLite
        do {
            let _ = try Connection(":memory:")
            print("✅ SQLite dependency working")
        } catch {
            print("❌ SQLite dependency failed: \(error)")
            testsPassed = false
        }
        
        // Test KeychainAccess
        do {
            let keychain = Keychain(service: "com.mlog.test")
            keychain["test"] = "value"
            let _ = keychain["test"]
            print("✅ KeychainAccess dependency working")
        } catch {
            print("❌ KeychainAccess dependency failed: \(error)")
            testsPassed = false
        }
        
        // Test Lottie
        let animationView = LottieAnimationView()
        if animationView.animation == nil {
            print("✅ Lottie dependency working")
        } else {
            print("❌ Lottie dependency failed")
            testsPassed = false
        }
        
        // Test DGCharts
        let lineChart = DGCharts.LineChartView()
        if lineChart.data == nil {
            print("✅ DGCharts dependency working")
        } else {
            print("❌ DGCharts dependency failed")
            testsPassed = false
        }
        
        return testsPassed
    }
}
#endif