import SwiftUI

@main
struct RhythmApp: App {
    @StateObject private var store = PlannerStore()
    @StateObject private var timerManager = FocusTimerManager()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .environmentObject(timerManager)
        }
    }
}
