import Foundation
import SwiftUI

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

    private let fileURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.fileURL = docs.appendingPathComponent("rhythm_data.json")
        self.data = Self.loadData(from: fileURL) ?? PlannerData()
    }

    // MARK: - Persistence

    private static func loadData(from url: URL) -> PlannerData? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let raw = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(PlannerData.self, from: raw)
        } catch {
            return nil
        }
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let encoded = try encoder.encode(data)
            try encoded.write(to: fileURL, options: [.atomic])
        } catch {
            // Silently ignore write failures in non-critical context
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
        let key = DateKey.string(from: date)
        return data.completions[key]?.contains(task.id) ?? false
    }

    func isCompleted(taskId: UUID, on date: Date) -> Bool {
        let key = DateKey.string(from: date)
        return data.completions[key]?.contains(taskId) ?? false
    }

    func toggleCompletion(task: PlannerTask, on date: Date) {
        let key = DateKey.string(from: date)
        var set = data.completions[key] ?? []
        if set.contains(task.id) {
            set.remove(task.id)
            HapticManager.impact(.light)
        } else {
            set.insert(task.id)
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
        save()
        HapticManager.success()
    }

    func isRestDay(_ date: Date) -> Bool {
        data.restDays.contains(DateKey.string(from: date))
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

    // MARK: - Queries

    var recurringTasks: [PlannerTask] {
        data.tasks
            .filter { $0.isRecurring && !$0.isArchived }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func tasks(for date: Date) -> [PlannerTask] {
        data.tasks
            .filter { $0.isScheduled(on: date) }
            .sorted { lhs, rhs in
                if lhs.isRecurring != rhs.isRecurring {
                    return lhs.isRecurring
                }
                return lhs.createdAt < rhs.createdAt
            }
    }

    func habitTasks(for date: Date) -> [PlannerTask] {
        tasks(for: date).filter { $0.isRecurring }
    }

    func oneTimeTasks(for date: Date) -> [PlannerTask] {
        tasks(for: date).filter { !$0.isRecurring }
    }

    func completionProgress(for date: Date) -> (completed: Int, total: Int) {
        let dayTasks = tasks(for: date)
        let key = DateKey.string(from: date)
        let completedSet = data.completions[key] ?? []
        let completed = dayTasks.filter { completedSet.contains($0.id) }.count
        return (completed, dayTasks.count)
    }

    func dayCompletionRatio(for date: Date) -> Double {
        let progress = completionProgress(for: date)
        guard progress.total > 0 else { return 0 }
        return Double(progress.completed) / Double(progress.total)
    }

    func focusMinutes(for date: Date) -> Int {
        let key = DateKey.string(from: date)
        return data.focusSessions
            .filter { $0.dateKey == key }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    func focusMinutesThisWeek() -> Int {
        let keys = Set(DateKey.weekDays(containing: Date()).map { DateKey.string(from: $0) })
        return data.focusSessions
            .filter { keys.contains($0.dateKey) }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    func completedCountThisWeek() -> Int {
        let keys = DateKey.weekDays(containing: Date()).map { DateKey.string(from: $0) }
        return keys.reduce(0) { total, key in
            total + (data.completions[key]?.count ?? 0)
        }
    }

    func task(byId id: UUID) -> PlannerTask? {
        data.tasks.first { $0.id == id }
    }

    // MARK: - Anti-Burnout Streaks

    func habitStreak(for task: PlannerTask) -> Int {
        guard case .recurring(let weekdays) = task.schedule, !weekdays.isEmpty else {
            return 0
        }
        let today = DateKey.startOfDay(Date())
        let createdDate = DateKey.date(from: task.createdDateKey).map(DateKey.startOfDay) ?? today
        var streak = 0
        var cursor = today
        var guardDays = 0

        while cursor >= createdDate && guardDays < 366 {
            guardDays += 1
            let key = DateKey.string(from: cursor)
            let isScheduledDay = weekdays.contains(Weekday.from(date: cursor))

            if isScheduledDay {
                let completed = data.completions[key]?.contains(task.id) ?? false
                if completed {
                    streak += 1
                } else if data.restDays.contains(key) {
                    // Rest day gently preserves streak
                } else if DateKey.isSameDay(cursor, today) {
                    // Today isn't over yet
                } else {
                    break
                }
            }
            cursor = DateKey.addDays(-1, to: cursor)
        }
        return streak
    }

    func bestHabitStreak(for task: PlannerTask) -> Int {
        guard case .recurring(let weekdays) = task.schedule, !weekdays.isEmpty else {
            return 0
        }
        let today = DateKey.startOfDay(Date())
        let start = DateKey.date(from: task.createdDateKey).map(DateKey.startOfDay) ?? today
        guard start <= today else { return 0 }

        var best = 0
        var current = 0
        var cursor = start
        var guardDays = 0

        while cursor <= today && guardDays < 730 {
            guardDays += 1
            let key = DateKey.string(from: cursor)
            if weekdays.contains(Weekday.from(date: cursor)) {
                if data.completions[key]?.contains(task.id) ?? false {
                    current += 1
                    best = max(best, current)
                } else if data.restDays.contains(key) || DateKey.isSameDay(cursor, today) {
                    // Preserve streak on rest days and unfinished today
                } else {
                    current = 0
                }
            }
            cursor = DateKey.addDays(1, to: cursor)
        }
        return best
    }

    func overallStreak() -> Int {
        let today = DateKey.startOfDay(Date())
        guard let earliestDate = earliestRelevantDate() else { return 0 }

        var streak = 0
        var cursor = today
        var guardDays = 0

        while cursor >= earliestDate && guardDays < 366 {
            guardDays += 1
            let key = DateKey.string(from: cursor)
            let progress = completionProgress(for: cursor)

            if progress.completed > 0 {
                streak += 1
            } else if data.restDays.contains(key) || progress.total == 0 {
                // Rest days or unscheduled days bridge gently without resetting
            } else if DateKey.isSameDay(cursor, today) {
                // Today is still in progress
            } else {
                break
            }
            cursor = DateKey.addDays(-1, to: cursor)
        }
        return streak
    }

    func bestOverallStreak() -> Int {
        let today = DateKey.startOfDay(Date())
        guard let start = earliestRelevantDate(), start <= today else { return 0 }

        var best = 0
        var current = 0
        var cursor = start
        var guardDays = 0

        while cursor <= today && guardDays < 730 {
            guardDays += 1
            let key = DateKey.string(from: cursor)
            let progress = completionProgress(for: cursor)

            if progress.completed > 0 {
                current += 1
                best = max(best, current)
            } else if data.restDays.contains(key) || progress.total == 0 || DateKey.isSameDay(cursor, today) {
                // Preserve streak gently
            } else {
                current = 0
            }
            cursor = DateKey.addDays(1, to: cursor)
        }
        return best
    }

    private func earliestRelevantDate() -> Date? {
        var dates: [Date] = []
        for task in data.tasks {
            if let d = DateKey.date(from: task.createdDateKey) {
                dates.append(DateKey.startOfDay(d))
            }
        }
        for key in data.completions.keys where !(data.completions[key]?.isEmpty ?? true) {
            if let d = DateKey.date(from: key) {
                dates.append(DateKey.startOfDay(d))
            }
        }
        return dates.min()
    }
}
