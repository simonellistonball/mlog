//
//  ContentView.swift
//  mLog
//
//  Created by mLog Development Team.
//  Copyright © 2024 mLog. All rights reserved.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Image(systemName: "heart.fill")
                .imageScale(.large)
                .foregroundStyle(.tint)
                .font(.system(size: 60))
            
            Text("mLog")
                .font(.largeTitle)
                .fontWeight(.bold)
                .padding(.top, 8)
            
            Text("Universal Life Logging")
                .font(.headline)
                .foregroundColor(.secondary)
                .padding(.bottom, 32)
            
            Text("Ready for development!")
                .font(.body)
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}