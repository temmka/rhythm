import SwiftUI
import WidgetKit

struct StreakWidgetEntry: TimelineEntry {
    let date: Date
    let data: PlannerData
}

struct StreakHeatmapProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakWidgetEntry {
        StreakWidgetEntry(date: Date(), data: Self.sampleData())
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakWidgetEntry) -> Void) {
        let data = context.isPreview ? Self.sampleData() : SharedStorage.load()
        completion(StreakWidgetEntry(date: Date(), data: data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakWidgetEntry>) -> Void) {
        let now = Date()
        let data = SharedStorage.load()
        let entry = StreakWidgetEntry(date: now, data: data)

        let nextMidnight = DateKey.addDays(1, to: now)
        let in30Minutes = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? nextMidnight
        let refreshDate = min(nextMidnight, in30Minutes)

        completion(Timeline(entries: [entry], policy: .after(refreshDate)))
    }

    private static func sampleData() -> PlannerData {
        let today = DateKey.startOfDay(Date())
        let startKey = DateKey.string(from: DateKey.addDays(-10, to: today))
        let h1 = PlannerTask(
            title: "Зарядка",
            schedule: .recurring(weekdays: Weekday.everyDaySet),
            color: .sage,
            createdDateKey: startKey
        )
        let h2 = PlannerTask(
            title: "Чтение",
            schedule: .recurring(weekdays: Weekday.everyDaySet),
            color: .amber,
            createdDateKey: startKey
        )
        var completions: [String: Set<UUID>] = [:]
        for offset in -9...0 {
            let key = DateKey.string(from: DateKey.addDays(offset, to: today))
            if offset == -4 {
                continue
            }
            completions[key] = offset % 2 == 0 ? [h1.id, h2.id] : [h1.id]
        }
        let restKey = DateKey.string(from: DateKey.addDays(-4, to: today))
        let focus = [
            FocusSessionRecord(
                taskId: h1.id,
                taskTitle: h1.title,
                dateKey: DateKey.string(from: today),
                durationMinutes: 50
            )
        ]
        return PlannerData(
            tasks: [h1, h2],
            completions: completions,
            restDays: [restKey],
            focusSessions: focus
        )
    }
}

struct StreakHeatmapWidget: Widget {
    let kind = "StreakHeatmapWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StreakHeatmapProvider()) { entry in
            StreakHeatmapWidgetView(entry: entry)
        }
        .configurationDisplayName("Серия и ритм")
        .description("Текущая серия, фокус за неделю и ритм последних 14 дней.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct StreakHeatmapWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StreakWidgetEntry

    private var currentStreak: Int {
        entry.data.overallStreak(referenceDate: entry.date)
    }

    private var bestStreak: Int {
        entry.data.bestOverallStreak(referenceDate: entry.date)
    }

    private var focusMinutesWeek: Int {
        entry.data.focusMinutesThisWeek(referenceDate: entry.date)
    }

    private var last14Days: [Date] {
        let today = DateKey.startOfDay(entry.date)
        return (-13...0).map { DateKey.addDays($0, to: today) }
    }

    private var weekDays: [Date] {
        DateKey.weekDays(containing: entry.date)
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumView
            default:
                smallView
            }
        }
        .rhythmWidgetBackground { Theme.canvas }
        .widgetURL(URL(string: "rhythm://habits"))
    }

    // MARK: - Small

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: "flame.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(currentStreak > 0 ? Theme.streakWarm : Theme.textSecondary)
                Text("\(currentStreak)")
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(Theme.textPrimary)
                Text(rhythmDayWord(currentStreak))
                    .font(.caption.weight(.medium))
                    .foregroundColor(Theme.textSecondary)
            }

            Text("Лучшая серия: \(bestStreak)")
                .font(.caption2)
                .foregroundColor(Theme.textSecondary)

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 5) {
                Text("Неделя")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Theme.textSecondary)
                    .textCase(.uppercase)

                HStack(spacing: 4) {
                    ForEach(weekDays, id: \.self) { day in
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(heatmapColor(for: day))
                                .frame(height: 16)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(
                                            DateKey.isSameDay(day, entry.date) ? Theme.textPrimary.opacity(0.6) : Color.clear,
                                            lineWidth: 1.2
                                        )
                                )
                            Text(String(DateKey.shortWeekday(for: day).prefix(1)))
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(14)
    }

    // MARK: - Medium

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(currentStreak > 0 ? Theme.streakWarm : Theme.textSecondary)
                    Text("Серия")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Theme.textSecondary)
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(currentStreak)")
                        .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(Theme.textPrimary)
                    Text(rhythmDayWord(currentStreak))
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }

                Text("Лучшая: \(bestStreak)")
                    .font(.caption2)
                    .foregroundColor(Theme.textSecondary)

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    Image(systemName: "timer")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.restDay)
                    Text("\(focusMinutesWeek) мин / нед.")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundColor(Theme.textPrimary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Theme.surface)
                .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                .clipShape(Capsule())
            }
            .frame(width: 112, alignment: .leading)

            Rectangle()
                .fill(Theme.border)
                .frame(width: 1)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 8) {
                Text("Ритм за 14 дней")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)

                let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
                LazyVGrid(columns: columns, spacing: 5) {
                    ForEach(last14Days, id: \.self) { day in
                        RoundedRectangle(cornerRadius: 5)
                            .fill(heatmapColor(for: day))
                            .frame(height: 18)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .stroke(
                                        DateKey.isSameDay(day, entry.date) ? Theme.textPrimary.opacity(0.65) : Color.clear,
                                        lineWidth: 1.2
                                    )
                            )
                    }
                }

                if !entry.data.recurringTasks.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(entry.data.recurringTasks.prefix(2))) { habit in
                            let hStreak = entry.data.habitStreak(for: habit, referenceDate: entry.date)
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(habit.color.color)
                                    .frame(width: 6, height: 6)
                                Text(habit.title)
                                    .font(.caption2.weight(.medium))
                                    .foregroundColor(Theme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text("\(hStreak)")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .foregroundColor(hStreak > 0 ? Theme.streakWarm : Theme.textSecondary)
                            }
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
    }

    private func heatmapColor(for date: Date) -> Color {
        if entry.data.isRestDay(date) {
            return Theme.restDay.opacity(0.55)
        }
        let ratio = entry.data.dayCompletionRatio(for: date)
        if ratio >= 1 {
            return Theme.accent
        } else if ratio >= 0.5 {
            return Theme.accent.opacity(0.6)
        } else if ratio > 0 {
            return Theme.accent.opacity(0.28)
        }
        return Theme.surfaceSecondary
    }
}
