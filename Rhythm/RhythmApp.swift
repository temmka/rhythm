import SwiftUI
import UserNotifications

@main
struct RhythmApp: App {
    @StateObject private var store = PlannerStore()
    @StateObject private var timerManager = FocusTimerManager()
    @Environment(\.scenePhase) private var scenePhase

    private let notificationDelegate = NotificationDelegate()

    init() {
        UNUserNotificationCenter.current().delegate = notificationDelegate
        NotificationManager.configureCategories()
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .environmentObject(timerManager)
                .onAppear {
                    notificationDelegate.onMarkTaskDone = { taskId in
                        store.markCompleted(taskId: taskId, on: Date())
                    }
                    notificationDelegate.onOpenTask = { taskId in
                        store.openTask(id: taskId)
                    }
                }
                .onChange(of: scenePhase) { newPhase in
                    if newPhase == .active {
                        store.reloadFromDisk()
                        NotificationManager.syncTaskReminders(from: store.data)
                    }
                }
                .onOpenURL { url in
                    store.handleDeepLink(url)
                }
        }
    }
}
