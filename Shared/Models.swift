import SwiftUI

enum DateKey {
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "ru_RU")
        cal.firstWeekday = 2 // Monday
        cal.minimumDaysInFirstWeek = 4
        return cal
    }()

    static let ruLocale = Locale(identifier: "ru_RU")

    static func string(from date: Date) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 2027
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func date(from key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return calendar.date(from: components)
    }

    static func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    static func addDays(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: startOfDay(date)) ?? date
    }

    static func addMonths(_ months: Int, to date: Date) -> Date {
        calendar.date(byAdding: .month, value: months, to: startOfDay(date)) ?? date
    }

    static func isSameDay(_ lhs: Date, _ rhs: Date) -> Bool {
        calendar.isDate(lhs, inSameDayAs: rhs)
    }

    static func isToday(_ date: Date) -> Bool {
        calendar.isDateInToday(date)
    }

    static func weekDays(containing date: Date) -> [Date] {
        let start = startOfDay(date)
        let weekday = calendar.component(.weekday, from: start)
        // Monday = 2 -> offset 0; Sunday = 1 -> offset 6
        let offsetToMonday = (weekday + 5) % 7
        let monday = addDays(-offsetToMonday, to: start)
        return (0..<7).map { addDays($0, to: monday) }
    }

    static func monthGrid(containing date: Date) -> [Date?] {
        let comps = calendar.dateComponents([.year, .month], from: date)
        guard let firstOfMonth = calendar.date(from: comps),
              let dayRange = calendar.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }

        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingEmpty = (firstWeekday + 5) % 7 // Monday-first

        var cells: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for dayOffset in 0..<dayRange.count {
            cells.append(addDays(dayOffset, to: firstOfMonth))
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    static func dayHeaderString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.calendar = calendar
        formatter.dateFormat = "EEEE, d MMMM"
        let text = formatter.string(from: date)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    static func monthYearString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.calendar = calendar
        formatter.dateFormat = "LLLL yyyy"
        let text = formatter.string(from: date)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    static func shortDayMonth(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = ruLocale
        formatter.calendar = calendar
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    static func shortWeekday(for date: Date) -> String {
        Weekday.from(date: date).shortTitle
    }

    static func dayNumber(for date: Date) -> Int {
        calendar.component(.day, from: date)
    }
}

enum Weekday: Int, CaseIterable, Codable, Hashable, Identifiable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    var id: Int { rawValue }

    static let orderedMondayFirst: [Weekday] = [
        .monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday
    ]

    static let weekdaysSet: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    static let weekendSet: Set<Weekday> = [.saturday, .sunday]
    static let everyDaySet: Set<Weekday> = Set(allCases)

    var shortTitle: String {
        switch self {
        case .monday: return "Пн"
        case .tuesday: return "Вт"
        case .wednesday: return "Ср"
        case .thursday: return "Чт"
        case .friday: return "Пт"
        case .saturday: return "Сб"
        case .sunday: return "Вс"
        }
    }

    var fullTitle: String {
        switch self {
        case .monday: return "Понедельник"
        case .tuesday: return "Вторник"
        case .wednesday: return "Среда"
        case .thursday: return "Четверг"
        case .friday: return "Пятница"
        case .saturday: return "Суббота"
        case .sunday: return "Воскресенье"
        }
    }

    static func from(date: Date) -> Weekday {
        let value = DateKey.calendar.component(.weekday, from: date)
        return Weekday(rawValue: value) ?? .monday
    }
}

enum TaskColor: String, CaseIterable, Codable, Identifiable {
    case sage
    case terracotta
    case indigo
    case amber
    case slate
    case rose

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sage: return "Шалфей"
        case .terracotta: return "Терракота"
        case .indigo: return "Индиго"
        case .amber: return "Янтарь"
        case .slate: return "Сланец"
        case .rose: return "Роза"
        }
    }

    var color: Color {
        switch self {
        case .sage:
            return Color(red: 0.275, green: 0.451, blue: 0.373)
        case .terracotta:
            return Color(red: 0.761, green: 0.420, blue: 0.322)
        case .indigo:
            return Color(red: 0.369, green: 0.424, blue: 0.678)
        case .amber:
            return Color(red: 0.808, green: 0.569, blue: 0.259)
        case .slate:
            return Color(red: 0.392, green: 0.471, blue: 0.545)
        case .rose:
            return Color(red: 0.725, green: 0.424, blue: 0.486)
        }
    }
}

enum TaskSchedule: Codable, Equatable {
    case oneTime(dateKey: String)
    case recurring(weekdays: Set<Weekday>)

    private enum CodingKeys: String, CodingKey {
        case type
        case dateKey
        case weekdays
    }

    private enum ScheduleType: String, Codable {
        case oneTime
        case recurring
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(ScheduleType.self, forKey: .type)
        switch type {
        case .oneTime:
            let key = try container.decode(String.self, forKey: .dateKey)
            self = .oneTime(dateKey: key)
        case .recurring:
            let days = try container.decode([Weekday].self, forKey: .weekdays)
            self = .recurring(weekdays: Set(days))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .oneTime(let dateKey):
            try container.encode(ScheduleType.oneTime, forKey: .type)
            try container.encode(dateKey, forKey: .dateKey)
        case .recurring(let weekdays):
            try container.encode(ScheduleType.recurring, forKey: .type)
            let sorted = Weekday.orderedMondayFirst.filter { weekdays.contains($0) }
            try container.encode(sorted, forKey: .weekdays)
        }
    }

    var summary: String {
        switch self {
        case .oneTime(let dateKey):
            guard let date = DateKey.date(from: dateKey) else { return "Разовая" }
            if DateKey.isToday(date) {
                return "Сегодня"
            }
            return DateKey.shortDayMonth(for: date)
        case .recurring(let weekdays):
            if weekdays == Weekday.everyDaySet {
                return "Каждый день"
            }
            if weekdays == Weekday.weekdaysSet {
                return "Будни"
            }
            if weekdays == Weekday.weekendSet {
                return "Выходные"
            }
            let names = Weekday.orderedMondayFirst
                .filter { weekdays.contains($0) }
                .map { $0.shortTitle }
            return names.joined(separator: " · ")
        }
    }
}

struct TaskReminder: Codable, Equatable, Hashable {
    var hour: Int
    var minute: Int
    /// Optional custom date override (YYYY-MM-DD) for one-time tasks.
    /// `nil` means the reminder fires on the task's scheduled date.
    var dateKey: String?

    init(hour: Int, minute: Int, dateKey: String? = nil) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
        self.dateKey = dateKey
    }

    var formattedTime: String {
        String(format: "%02d:%02d", hour, minute)
    }

    func fireDate(forOneTimeTaskDateKey taskDateKey: String) -> Date? {
        let effectiveKey = dateKey ?? taskDateKey
        guard let baseDate = DateKey.date(from: effectiveKey) else { return nil }
        var components = DateKey.calendar.dateComponents([.year, .month, .day], from: baseDate)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return DateKey.calendar.date(from: components)
    }

    func summary(for schedule: TaskSchedule) -> String {
        switch schedule {
        case .recurring:
            return formattedTime
        case .oneTime(let taskDateKey):
            guard let customKey = dateKey, customKey != taskDateKey,
                  let customDate = DateKey.date(from: customKey) else {
                return formattedTime
            }
            if DateKey.isToday(customDate) {
                return "Сегодня, \(formattedTime)"
            }
            return "\(DateKey.shortDayMonth(for: customDate)), \(formattedTime)"
        }
    }
}

struct PlannerTask: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var note: String
    var schedule: TaskSchedule
    var color: TaskColor
    var defaultFocusMinutes: Int?
    var reminder: TaskReminder?
    var createdAt: Date
    var createdDateKey: String
    var isArchived: Bool

    init(
        id: UUID = UUID(),
        title: String,
        note: String = "",
        schedule: TaskSchedule,
        color: TaskColor = .sage,
        defaultFocusMinutes: Int? = 25,
        reminder: TaskReminder? = nil,
        createdAt: Date = Date(),
        createdDateKey: String? = nil,
        isArchived: Bool = false
    ) {
        self.id = id
        self.title = title
        self.note = note
        self.schedule = schedule
        self.color = color
        self.defaultFocusMinutes = defaultFocusMinutes
        self.reminder = reminder
        self.createdAt = createdAt
        self.createdDateKey = createdDateKey ?? DateKey.string(from: createdAt)
        self.isArchived = isArchived
    }

    var isRecurring: Bool {
        if case .recurring = schedule {
            return true
        }
        return false
    }

    func isScheduled(on date: Date) -> Bool {
        guard !isArchived else { return false }
        let key = DateKey.string(from: date)
        switch schedule {
        case .oneTime(let dateKey):
            return dateKey == key
        case .recurring(let weekdays):
            return weekdays.contains(Weekday.from(date: date))
        }
    }
}

struct FocusSessionRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var taskId: UUID?
    var taskTitle: String
    var dateKey: String
    var durationMinutes: Int
    var completedAt: Date

    init(
        id: UUID = UUID(),
        taskId: UUID?,
        taskTitle: String,
        dateKey: String,
        durationMinutes: Int,
        completedAt: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.taskTitle = taskTitle
        self.dateKey = dateKey
        self.durationMinutes = durationMinutes
        self.completedAt = completedAt
    }
}

struct PlannerData: Codable {
    var tasks: [PlannerTask] = []
    var completions: [String: Set<UUID>] = [:]
    var restDays: Set<String> = []
    var focusSessions: [FocusSessionRecord] = []
}

// MARK: - Shared Extension-Safe Queries & Anti-Burnout Streaks

extension PlannerData {
    var recurringTasks: [PlannerTask] {
        tasks
            .filter { $0.isRecurring && !$0.isArchived }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func tasks(for date: Date) -> [PlannerTask] {
        tasks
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

    func isCompleted(_ task: PlannerTask, on date: Date) -> Bool {
        isCompleted(taskId: task.id, on: date)
    }

    func isCompleted(taskId: UUID, on date: Date) -> Bool {
        let key = DateKey.string(from: date)
        return completions[key]?.contains(taskId) ?? false
    }

    func isRestDay(_ date: Date) -> Bool {
        restDays.contains(DateKey.string(from: date))
    }

    func completionProgress(for date: Date) -> (completed: Int, total: Int) {
        let dayTasks = tasks(for: date)
        let key = DateKey.string(from: date)
        let completedSet = completions[key] ?? []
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
        return focusSessions
            .filter { $0.dateKey == key }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    func focusMinutesThisWeek(referenceDate: Date = Date()) -> Int {
        let keys = Set(DateKey.weekDays(containing: referenceDate).map { DateKey.string(from: $0) })
        return focusSessions
            .filter { keys.contains($0.dateKey) }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    func completedCountThisWeek(referenceDate: Date = Date()) -> Int {
        let keys = DateKey.weekDays(containing: referenceDate).map { DateKey.string(from: $0) }
        return keys.reduce(0) { total, key in
            total + (completions[key]?.count ?? 0)
        }
    }

    func task(byId id: UUID) -> PlannerTask? {
        tasks.first { $0.id == id }
    }

    func habitStreak(for task: PlannerTask, referenceDate: Date = Date()) -> Int {
        guard case .recurring(let weekdays) = task.schedule, !weekdays.isEmpty else {
            return 0
        }
        let today = DateKey.startOfDay(referenceDate)
        let createdDate = DateKey.date(from: task.createdDateKey).map(DateKey.startOfDay) ?? today
        var streak = 0
        var cursor = today
        var guardDays = 0

        while cursor >= createdDate && guardDays < 366 {
            guardDays += 1
            let key = DateKey.string(from: cursor)
            let isScheduledDay = weekdays.contains(Weekday.from(date: cursor))

            if isScheduledDay {
                let completed = completions[key]?.contains(task.id) ?? false
                if completed {
                    streak += 1
                } else if restDays.contains(key) {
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

    func bestHabitStreak(for task: PlannerTask, referenceDate: Date = Date()) -> Int {
        guard case .recurring(let weekdays) = task.schedule, !weekdays.isEmpty else {
            return 0
        }
        let today = DateKey.startOfDay(referenceDate)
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
                if completions[key]?.contains(task.id) ?? false {
                    current += 1
                    best = max(best, current)
                } else if restDays.contains(key) || DateKey.isSameDay(cursor, today) {
                    // Preserve streak on rest days and unfinished today
                } else {
                    current = 0
                }
            }
            cursor = DateKey.addDays(1, to: cursor)
        }
        return best
    }

    func overallStreak(referenceDate: Date = Date()) -> Int {
        let today = DateKey.startOfDay(referenceDate)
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
            } else if restDays.contains(key) || progress.total == 0 {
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

    func bestOverallStreak(referenceDate: Date = Date()) -> Int {
        let today = DateKey.startOfDay(referenceDate)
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
            } else if restDays.contains(key) || progress.total == 0 || DateKey.isSameDay(cursor, today) {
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
        for task in tasks {
            if let d = DateKey.date(from: task.createdDateKey) {
                dates.append(DateKey.startOfDay(d))
            }
        }
        for key in completions.keys where !(completions[key]?.isEmpty ?? true) {
            if let d = DateKey.date(from: key) {
                dates.append(DateKey.startOfDay(d))
            }
        }
        return dates.min()
    }
}
