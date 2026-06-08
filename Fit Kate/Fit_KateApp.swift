//
//  Fit_KateApp.swift
//  Fit Kate
//
//  Created by Dragomir Mindrescu on 08.06.2026.
//

import SwiftUI
import SwiftData

@main
struct Fit_KateApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(container)
                .environment(\.locale, container.settings.locale)
                .modelContainer(container.modelContainer)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .background:
                        container.sessionCoordinator.engine?.sceneDidEnterBackground()
                    case .active:
                        container.sessionCoordinator.engine?.sceneDidBecomeActive()
                    default:
                        break
                    }
                }
        }
    }
}
