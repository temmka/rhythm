import Foundation
import SwiftUI
import WidgetKit

enum AppTab: Int, Hashable {
    case today
    case focus
    case habits
}

@MainActor
final class PlannerStore: ObservableObject {
    @Published var data: PlannerData
    @Published var selectedDate: Date = DateKey.startOfDay(Date())
    @Published var selectedTab: AppTab = .today

    init() {
        self.data = SharedStorage.load()
        NotificationManager.syncTaskReminders(from: data)
    }

    // MARK: - Persistence & Sync

    func reloadFromDisk() {
        let latest = SharedStorage.load()
        data = latest
    }

    private func save() {
        SharedStorage.save(data)
        WidgetCenter.shared.reloadAllTimelines()
        NotificationManager.syncTaskReminders(from: data)
    }

    // MARK: - Deep Links

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "rhythm" else { return }
        switch url.host {
        case "today":
            selectedDate = DateKey.startOfDay(Date())
            selectedTab = .today
        case "focus":
            selectedTab = .focus
        case "habits":
            selectedTab = .habits
        case "task":
            let idString = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if let id = UUID(uuidString: idString) {
                openTask(id: id)
            } else {
                selectedTab = .today
            }
        default:
            selectedTab = .today
        }
    }

    func openTask(id: UUID) {
        selectedTab = .today
        if let task = data.task(byId: id),
           case .oneTime(let dateKey) = task.schedule,
           let taskDate = DateKey.date(from: dateKey) {
            selectedDate = DateKey.startOfDay(taskDate)
        } else {
            selectedDate = DateKey.startOfDay(Date())
        }
    }

    // MARK: - Task CRUD

    func addTask(_ task: PlannerTask) {
        data.tasks.append(task)
        save()
    }

    func updateTask(_ task: PlannerTask) {
        guard let index = data.tasks.firstIndex(where: { $0.id == task.id }) else { return }
        data.tasks[index] = task
        save()
    }

    func deleteTask(_ task: PlannerTask) {
        data.tasks.removeAll { $0.id == task.id }
        for key in data.completions.keys {
            data.completions[key]?.remove(task.id)
        }
        NotificationManager.cancelSnooze(taskId: task.id)
        save()
    }

    func addStarterHabits() {
        let todayKey = DateKey.string(from: Date())
        let starters: [PlannerTask] = [
            PlannerTask(
                title: "Утренняя зарядка",
                note: "Лёгкая разминка для бодрого старта",
                schedule: .recurring(weekdays: Weekday.everyDaySet),
                color: .sage,
                defaultFocusMinutes: 15,
                createdDateKey: todayKey
            ),
            PlannerTask(
                title: "Глубокая работа",
                note: "Один блок без отвлечений",
                schedule: .recurring(weekdays: Weekday.weekdaysSet),
                color: .indigo,
                defaultFocusMinutes: 25,
                createdDateKey: todayKey
            ),
            PlannerTask(
                title: "Чтение без экрана",
                note: "Несколько страниц перед сном",
                schedule: .recurring(weekdays: [.monday, .wednesday, .friday, .sunday]),
                color: .amber,
                defaultFocusMinutes: 20,
                createdDateKey: todayKey
            )
        ]
        data.tasks.append(contentsOf: starters)
        save()
        HapticManager.success()
    }

    // MARK: - Completions & Rest Days

    func isCompleted(_ task: PlannerTask, on date: Date) -> Bool {
        data.isCompleted(task, on: date)
    }

    func isCompleted(taskId: UUID, on date: Date) -> Bool {
        data.isCompleted(taskId: taskId, on: date)
    }

    func toggleCompletion(task: PlannerTask, on date: Date) {
        let key = DateKey.string(from: date)
        var set = data.completions[key] ?? []
        if set.contains(task.id) {
            set.remove(task.id)
            HapticManager.impact(.light)
        } else {
            set.insert(task.id)
            NotificationManager.cancelSnooze(taskId: task.id)
            HapticManager.success()
        }
        data.completions[key] = set
        save()
    }

    func markCompleted(taskId: UUID, on date: Date) {
        let key = DateKey.string(from: date)
        var set = data.completions[key] ?? []
        set.insert(taskId)
        data.completions[key] = set
        NotificationManager.cancelSnooze(taskId: taskId)
        save()
        HapticManager.success()
    }

    func isRestDay(_ date: Date) -> Bool {
        data.isRestDay(date)
    }

    func toggleRestDay(on date: Date) {
        let key = DateKey.string(from: date)
        if data.restDays.contains(key) {
            data.restDays.remove(key)
        } else {
            data.restDays.insert(key)
        }
        save()
        HapticManager.selection()
    }

    func logFocusSession(taskId: UUID?, taskTitle: String, durationMinutes: Int) {
        let record = FocusSessionRecord(
            taskId: taskId,
            taskTitle: taskTitle,
            dateKey: DateKey.string(from: Date()),
            durationMinutes: max(1, durationMinutes),
            completedAt: Date()
        )
        data.focusSessions.append(record)
        save()
    }

    // MARK: - Queries (delegated to shared PlannerData extensions)

    var recurringTasks: [PlannerTask] {
        data.recurringTasks
    }

    func tasks(for date: Date) -> [PlannerTask] {
        data.tasks(for: date)
    }

    func habitTasks(for date: Date) -> [PlannerTask] {
        data.habitTasks(for: date)
    }

    func oneTimeTasks(for date: Date) -> [PlannerTask] {
        data.oneTimeTasks(for: date)
    }

    func completionProgress(for date: Date) -> (completed: Int, total: Int) {
        data.completionProgress(for: date)
    }

    func dayCompletionRatio(for date: Date) -> Double {
        data.dayCompletionRatio(for: date)
    }

    func focusMinutes(for date: Date) -> Int {
        data.focusMinutes(for: date)
    }

    func focusMinutesThisWeek() -> Int {
        data.focusMinutesThisWeek()
    }

    func completedCountThisWeek() -> Int {
        data.completedCountThisWeek()
    }

    func task(byId id: UUID) -> PlannerTask? {
        data.task(byId: id)
    }

    func habitStreak(for task: PlannerTask) -> Int {
        data.habitStreak(for: task)
    }

    func bestHabitStreak(for task: PlannerTask) -> Int {
        data.bestHabitStreak(for: task)
    }

    func overallStreak() -> Int {
        data.overallStreak()
    }

    func bestOverallStreak() -> Int {
        data.bestOverallStreak()
    }
}
