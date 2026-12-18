import SwiftUI

@main
struct WorkToolsIOSApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(app)
        }
    }
}
