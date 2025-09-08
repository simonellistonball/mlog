//
//  mLogWidgetsBundle.swift
//  mLogWidgets
//
//  Created by Simon Elliston Ball on 07/08/2025.
//

import WidgetKit
import SwiftUI

@main
struct mLogWidgetsBundle: WidgetBundle {
    var body: some Widget {
        mLogWidgets()
        mLogWidgetsControl()
        mLogWidgetsLiveActivity()
    }
}
