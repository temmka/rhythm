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
            let formatter = DateFormatter()
            formatter.locale = DateKey.ruLocale
            formatter.calendar = DateKey.calendar
            formatter.dateFormat = "d MMM"
            return formatter.string(from: date)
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

struct PlannerTask: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var note: String
    var schedule: TaskSchedule
    var color: TaskColor
    var defaultFocusMinutes: Int?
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
