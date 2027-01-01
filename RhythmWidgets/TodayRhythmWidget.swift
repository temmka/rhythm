import SwiftUI
import WidgetKit

struct TodayWidgetEntry: TimelineEntry {
    let date: Date
    let data: PlannerData
}

struct TodayRhythmProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayWidgetEntry {
        TodayWidgetEntry(date: Date(), data: Self.sampleData())
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWidgetEntry) -> Void) {
        let data = context.isPreview ? Self.sampleData() : SharedStorage.load()
        completion(TodayWidgetEntry(date: Date(), data: data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWidgetEntry>) -> Void) {
        let now = Date()
        let data = SharedStorage.load()
        let entry = TodayWidgetEntry(date: now, data: data)

        let nextMidnight = DateKey.addDays(1, to: now)
        let in30Minutes = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? nextMidnight
        let refreshDate = min(nextMidnight, in30Minutes)

        completion(Timeline(entries: [entry], policy: .after(refreshDate)))
    }

    private static func sampleData() -> PlannerData {
        let today = DateKey.startOfDay(Date())
        let todayKey = DateKey.string(from: today)
        let task1 = PlannerTask(
            title: "Утренняя зарядка",
            schedule: .recurring(weekdays: Weekday.everyDaySet),
            color: .sage,
            defaultFocusMinutes: 15,
            reminder: TaskReminder(hour: 8, minute: 30),
            createdDateKey: todayKey
        )
        let task2 = PlannerTask(
            title: "Глубокая работа",
            schedule: .recurring(weekdays: Weekday.weekdaysSet),
            color: .indigo,
            defaultFocusMinutes: 25,
            reminder: TaskReminder(hour: 10, minute: 0),
            createdDateKey: todayKey
        )
        let task3 = PlannerTask(
            title: "Чтение без экрана",
            schedule: .oneTime(dateKey: todayKey),
            color: .amber,
            defaultFocusMinutes: 20,
            reminder: TaskReminder(hour: 21, minute: 30),
            createdDateKey: todayKey
        )
        return PlannerData(
            tasks: [task1, task2, task3],
            completions: [todayKey: [task1.id]],
            restDays: [],
            focusSessions: []
        )
    }
}

struct TodayRhythmWidget: Widget {
    let kind = "TodayRhythmWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayRhythmProvider()) { entry in
            TodayRhythmWidgetView(entry: entry)
        }
        .configurationDisplayName("План на сегодня")
        .description("Задачи на день, прогресс и быстрая отметка.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

struct TodayRhythmWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayWidgetEntry

    private var dayTasks: [PlannerTask] {
        entry.data.tasks(for: entry.date).sorted { lhs, rhs in
            let lhsDone = entry.data.isCompleted(lhs, on: entry.date)
            let rhsDone = entry.data.isCompleted(rhs, on: entry.date)
            if lhsDone != rhsDone {
                return !lhsDone
            }
            if lhs.isRecurring != rhs.isRecurring {
                return lhs.isRecurring
            }
            return lhs.createdAt < rhs.createdAt
        }
    }

    private var progress: (completed: Int, total: Int) {
        entry.data.completionProgress(for: entry.date)
    }

    private var ratio: Double {
        entry.data.dayCompletionRatio(for: entry.date)
    }

    private var isRestDay: Bool {
        entry.data.isRestDay(entry.date)
    }

    private var streak: Int {
        entry.data.overallStreak(referenceDate: entry.date)
    }

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
                .rhythmWidgetBackground { Theme.canvas }
                .widgetURL(URL(string: "rhythm://today"))
        case .systemMedium:
            mediumView
                .rhythmWidgetBackground { Theme.canvas }
                .widgetURL(URL(string: "rhythm://today"))
        case .systemLarge:
            largeView
                .rhythmWidgetBackground { Theme.canvas }
                .widgetURL(URL(string: "rhythm://today"))
        case .accessoryCircular:
            accessoryCircularView
                .rhythmWidgetBackground { Color.clear }
                .widgetURL(URL(string: "rhythm://today"))
        case .accessoryRectangular:
            accessoryRectangularView
                .rhythmWidgetBackground { Color.clear }
                .widgetURL(URL(string: "rhythm://today"))
        case .accessoryInline:
            accessoryInlineView
                .rhythmWidgetBackground { Color.clear }
                .widgetURL(URL(string: "rhythm://today"))
        default:
            smallView
                .rhythmWidgetBackground { Theme.canvas }
                .widgetURL(URL(string: "rhythm://today"))
        }
    }

    // MARK: - System Small

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                progressRing(size: 46, lineWidth: 5.5)
                Spacer()
                streakBadge
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 4) {
                Text(rhythmShortWidgetDate(for: entry.date))
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)

                if isRestDay {
                    Text("День отдыха")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.restDay)
                } else if progress.total == 0 {
                    Text("Свободный день")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.textPrimary)
                } else if progress.completed == progress.total {
                    Text("Всё сделано!")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.accent)
                } else if let nextTask = dayTasks.first(where: { !entry.data.isCompleted($0, on: entry.date) }) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(nextTask.color.color)
                            .frame(width: 6, height: 6)
                        Text(nextTask.title)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Theme.textPrimary)
                            .lineLimit(1)
                    }
                    let left = progress.total - progress.completed
                    Text("Осталось \(left) \(rhythmTaskWord(left))")
                        .font(.caption2)
                        .foregroundColor(Theme.textSecondary)
                }
            }
        }
        .padding(14)
    }

    // MARK: - System Medium

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Сегодня")
                    .font(.caption.weight(.bold))
                    .foregroundColor(Theme.textSecondary)
                    .textCase(.uppercase)

                progressRing(size: 58, lineWidth: 6.5)

                Spacer(minLength: 0)

                streakBadge
            }
            .frame(width: 82, alignment: .leading)

            Rectangle()
                .fill(Theme.border)
                .frame(width: 1)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 7) {
                if dayTasks.isEmpty {
                    emptyTasksPlaceholder
                } else {
                    ForEach(Array(dayTasks.prefix(3))) { task in
                        widgetTaskRow(task, compact: false)
                    }
                    if dayTasks.count > 3 {
                        Text("Ещё \(dayTasks.count - 3) \(rhythmTaskWord(dayTasks.count - 3))")
                            .font(.caption2.weight(.medium))
                            .foregroundColor(Theme.textSecondary)
                            .padding(.leading, 24)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
    }

    // MARK: - System Large

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                progressRing(size: 52, lineWidth: 6)

                VStack(alignment: .leading, spacing: 2) {
                    Text(rhythmShortWidgetDate(for: entry.date))
                        .font(.headline.weight(.bold))
                        .foregroundColor(Theme.textPrimary)
                    Text(statusSubtitle)
                        .font(.caption)
                        .foregroundColor(isRestDay ? Theme.restDay : Theme.textSecondary)
                }

                Spacer()

                streakBadge
            }

            Rectangle()
                .fill(Theme.border)
                .frame(height: 1)

            if dayTasks.isEmpty {
                Spacer()
                emptyTasksPlaceholder
                Spacer()
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(dayTasks.prefix(7))) { task in
                        widgetTaskRow(task, compact: false)
                    }
                }

                Spacer(minLength: 0)

                if dayTasks.count > 7 {
                    Text("И ещё \(dayTasks.count - 7) \(rhythmTaskWord(dayTasks.count - 7)) в Rhythm")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
        .padding(16)
    }

    // MARK: - Lock Screen Views

    private var accessoryCircularView: some View {
        Gauge(value: isRestDay ? 1 : ratio, in: 0...1) {
            Image(systemName: isRestDay ? "moon.fill" : "checkmark")
        } currentValueLabel: {
            if isRestDay {
                Image(systemName: "moon.fill")
                    .font(.caption)
            } else {
                Text("\(progress.completed)/\(progress.total)")
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
            }
        }
        .gaugeStyle(.accessoryCircular)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: isRestDay ? "moon.fill" : "calendar")
                    .font(.caption2)
                Text(isRestDay ? "День отдыха" : "Rhythm · \(progress.completed)/\(progress.total)")
                    .font(.caption.weight(.bold))
                Spacer()
                if streak > 0 {
                    Text("\(streak) дн.")
                        .font(.caption2.monospacedDigit())
                }
            }

            if dayTasks.isEmpty {
                Text("Свободный день")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            } else {
                ForEach(Array(dayTasks.prefix(2))) { task in
                    let done = entry.data.isCompleted(task, on: entry.date)
                    HStack(spacing: 4) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 9))
                        Text(task.title)
                            .font(.caption2)
                            .lineLimit(1)
                            .strikethrough(done)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var accessoryInlineView: some View {
        if isRestDay {
            Label("Rhythm · Отдых · \(streak) дн.", systemImage: "moon.fill")
        } else {
            Label("Rhythm \(progress.completed)/\(progress.total) · \(streak) дн.", systemImage: "flame.fill")
        }
    }

    // MARK: - Subviews

    private func progressRing(size: CGFloat, lineWidth: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(isRestDay ? Theme.restDay.opacity(0.25) : Theme.surfaceSecondary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: isRestDay ? 1 : ratio)
                .stroke(
                    isRestDay ? Theme.restDay : Theme.accent,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            if isRestDay {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: size * 0.34))
                    .foregroundColor(Theme.restDay)
            } else {
                Text(progress.total > 0 ? "\(progress.completed)/\(progress.total)" : "0")
                    .font(.system(size: size * 0.25, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(Theme.textPrimary)
            }
        }
        .frame(width: size, height: size)
    }

    private var streakBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill")
                .font(.caption2.weight(.semibold))
                .foregroundColor(streak > 0 ? Theme.streakWarm : Theme.textSecondary)
            Text("\(streak)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundColor(Theme.textPrimary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Theme.surface)
        .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
        .clipShape(Capsule())
    }

    @ViewBuilder
    private func widgetTaskRow(_ task: PlannerTask, compact: Bool) -> some View {
        let done = entry.data.isCompleted(task, on: entry.date)

        HStack(spacing: 8) {
            checkControl(task: task, done: done)

            Text(task.title)
                .font(compact ? .caption.weight(.medium) : .subheadline.weight(.medium))
                .foregroundColor(done ? Theme.textSecondary : Theme.textPrimary)
                .strikethrough(done, color: Theme.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let reminder = task.reminder, !done {
                HStack(spacing: 2) {
                    Image(systemName: "bell.fill")
                        .font(.system(size: 8))
                    Text(reminder.formattedTime)
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                }
                .foregroundColor(Theme.textSecondary)
            }
        }
    }

    @ViewBuilder
    private func checkControl(task: PlannerTask, done: Bool) -> some View {
        let circle = ZStack {
            Circle()
                .fill(done ? task.color.color : Color.clear)
                .frame(width: 18, height: 18)
            Circle()
                .stroke(done ? task.color.color : task.color.color.opacity(0.75), lineWidth: 1.75)
                .frame(width: 18, height: 18)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
            }
        }

        if #available(iOSApplicationExtension 17.0, *) {
            Button(intent: ToggleTaskIntent(taskId: task.id.uuidString)) {
                circle
            }
            .buttonStyle(.plain)
        } else {
            circle
        }
    }

    private var emptyTasksPlaceholder: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "leaf")
                .font(.subheadline)
                .foregroundColor(Theme.accent.opacity(0.85))
            Text("На сегодня тихо и свободно")
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.textPrimary)
            Text("Открой Rhythm, чтобы добавить задачу")
                .font(.caption2)
                .foregroundColor(Theme.textSecondary)
        }
    }

    private var statusSubtitle: String {
        if isRestDay {
            return "День восстановления"
        }
        if progress.total == 0 {
            return "Свободный день"
        }
        if progress.completed == progress.total {
            return "Всё на сегодня сделано"
        }
        let left = progress.total - progress.completed
        return "Осталось \(left) \(rhythmTaskWord(left))"
    }
}
