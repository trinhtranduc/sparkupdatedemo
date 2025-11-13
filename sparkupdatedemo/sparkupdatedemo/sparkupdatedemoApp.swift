//
//  sparkupdatedemoApp.swift
//  sparkupdatedemo
//
//  Created by Trinh Tran on 11/11/25.
//

import SwiftUI
import Sparkle

@main
struct sparkupdatedemoApp: App {
    private let updaterController: SPUStandardUpdaterController

        init() {
            updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        }

        var body: some Scene {
            WindowGroup {
                ContentView()
            }
            .commands {
                CommandGroup(after: .appInfo) {
                    CheckForUpdatesView(updater: updaterController.updater)
                }
            }
        }
}
