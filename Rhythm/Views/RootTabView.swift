import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var store: PlannerStore
    @EnvironmentObject private var timerManager: FocusTimerManager

    var body: some View {
        TabView(selection: $store.selectedTab) {
            TodayView()
                .tabItem {
                    Label("Сегодня", systemImage: "calendar")
                }
                .tag(AppTab.today)

            FocusView()
                .tabItem {
                    Label("Фокус", systemImage: "timer")
                }
                .tag(AppTab.focus)

            HabitsStatsView()
                .tabItem {
                    Label("Серии", systemImage: "flame")
                }
                .tag(AppTab.habits)
        }
        .tint(Theme.accent)
        .onAppear {
            timerManager.onFocusCompleted = { taskId, title, minutes in
                store.logFocusSession(taskId: taskId, taskTitle: title, durationMinutes: minutes)
            }
        }
    }
}
