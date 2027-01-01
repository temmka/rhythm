import SwiftUI

struct HabitsStatsView: View {
    @EnvironmentObject private var store: PlannerStore

    @State private var showingNewHabit = false
    @State private var editingHabit: PlannerTask?

    private var recurringHabits: [PlannerTask] {
        store.recurringTasks
    }

    private var last14Days: [Date] {
        let today = DateKey.startOfDay(Date())
        return (-13...0).map { DateKey.addDays($0, to: today) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        summaryGrid
                        monthHeatmapCard
                        habitsSection
                        Spacer(minLength: 24)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .navigationTitle("Серии")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingNewHabit = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                }
            }
            .sheet(isPresented: $showingNewHabit) {
                TaskEditorSheet(initialDate: store.selectedDate, defaultRecurring: true)
            }
            .sheet(item: $editingHabit) { habit in
                TaskEditorSheet(editingTask: habit, initialDate: store.selectedDate)
            }
        }
    }

    // MARK: - Summary 2x2 Grid

    private var summaryGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]

        return LazyVGrid(columns: columns, spacing: 12) {
            statCard(
                title: "Текущая серия",
                value: "\(store.overallStreak())",
                unit: "дн.",
                icon: "flame.fill",
                tint: Theme.streakWarm
            )
            statCard(
                title: "Лучшая серия",
                value: "\(store.bestOverallStreak())",
                unit: "дн.",
                icon: "trophy.fill",
                tint: Theme.accent
            )
            statCard(
                title: "За неделю",
                value: "\(store.completedCountThisWeek())",
                unit: "вып.",
                icon: "checkmark.circle.fill",
                tint: Theme.accent
            )
            statCard(
                title: "В фокусе",
                value: "\(store.focusMinutesThisWeek())",
                unit: "мин",
                icon: "timer",
                tint: Theme.restDay
            )
        }
    }

    private func statCard(title: String, value: String, unit: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(tint)
                Spacer()
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(Theme.textPrimary)
                Text(unit)
                    .font(.caption.weight(.medium))
                    .foregroundColor(Theme.textSecondary)
            }

            Text(title)
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
        }
        .padding(14)
        .background(Theme.surface)
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    // MARK: - Month Heatmap

    private var monthHeatmapCard: some View {
        let cells = DateKey.monthGrid(containing: Date())
        let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Ритм месяца")
                    .font(.headline)
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Text(DateKey.monthYearString(for: Date()))
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
            }

            HStack(spacing: 5) {
                ForEach(Weekday.orderedMondayFirst) { day in
                    Text(day.shortTitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                    if let date {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(heatmapColor(for: date))
                            .frame(height: 22)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(DateKey.isToday(date) ? Theme.textPrimary.opacity(0.6) : Color.clear, lineWidth: 1.5)
                            )
                    } else {
                        Color.clear.frame(height: 22)
                    }
                }
            }

            HStack(spacing: 12) {
                heatmapLegend(color: Theme.surfaceSecondary, label: "Нет")
                heatmapLegend(color: Theme.accent.opacity(0.35), label: "Часть")
                heatmapLegend(color: Theme.accent, label: "Всё")
                heatmapLegend(color: Theme.restDay.opacity(0.55), label: "Отдых")
            }
            .font(.caption2)
            .foregroundColor(Theme.textSecondary)
        }
        .padding(16)
        .background(Theme.surface)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    private func heatmapColor(for date: Date) -> Color {
        if store.isRestDay(date) {
            return Theme.restDay.opacity(0.55)
        }
        let ratio = store.dayCompletionRatio(for: date)
        if ratio >= 1 {
            return Theme.accent
        } else if ratio >= 0.5 {
            return Theme.accent.opacity(0.6)
        } else if ratio > 0 {
            return Theme.accent.opacity(0.28)
        }
        return Theme.surfaceSecondary
    }

    private func heatmapLegend(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
        }
    }

    // MARK: - Recurring Habits

    private var habitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("ПРИВЫЧКИ")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)
                    .tracking(0.8)
                Spacer()
                Button {
                    showingNewHabit = true
                } label: {
                    Label("Новая привычка", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Theme.accent)
                }
            }
            .padding(.horizontal, 4)

            if recurringHabits.isEmpty {
                VStack(spacing: 12) {
                    Text("Пока нет повторяющихся привычек")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(Theme.textPrimary)
                    Text("Создай регулярную привычку на нужные дни недели, чтобы мягко отслеживать свою серию.")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                    Button {
                        showingNewHabit = true
                    } label: {
                        Text("+ Новая привычка")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Theme.accent)
                            .cornerRadius(12)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(Theme.surface)
                .cornerRadius(18)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.border, lineWidth: 1))
            } else {
                VStack(spacing: 12) {
                    ForEach(recurringHabits) { habit in
                        habitCard(habit)
                    }
                }
            }
        }
    }

    private func habitCard(_ habit: PlannerTask) -> some View {
        let current = store.habitStreak(for: habit)
        let best = store.bestHabitStreak(for: habit)

        return Button {
            editingHabit = habit
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(habit.color.color)
                        .frame(width: 10, height: 10)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(habit.title)
                            .font(.body.weight(.semibold))
                            .foregroundColor(Theme.textPrimary)
                        HStack(spacing: 8) {
                            Text(habit.schedule.summary)
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                            if let reminder = habit.reminder {
                                Label(reminder.formattedTime, systemImage: "bell.fill")
                                    .font(.caption2.weight(.medium))
                                    .foregroundColor(Theme.accent)
                            }
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill")
                                .font(.caption)
                                .foregroundColor(current > 0 ? Theme.streakWarm : Theme.textSecondary)
                            Text("\(current)")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(Theme.textPrimary)
                        }
                        Text("Лучшая: \(best)")
                            .font(.caption2)
                            .foregroundColor(Theme.textSecondary)
                    }
                }

                // Last 14 days dot bar
                HStack(spacing: 5) {
                    ForEach(last14Days, id: \.self) { day in
                        let scheduled = habit.isScheduled(on: day)
                        let completed = store.isCompleted(habit, on: day)
                        let rest = store.isRestDay(day)

                        RoundedRectangle(cornerRadius: 3)
                            .fill(dotFill(scheduled: scheduled, completed: completed, rest: rest, color: habit.color.color))
                            .frame(maxWidth: .infinity)
                            .frame(height: 10)
                    }
                }
            }
            .padding(14)
            .background(Theme.surface)
            .cornerRadius(18)
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func dotFill(scheduled: Bool, completed: Bool, rest: Bool, color: Color) -> Color {
        if completed {
            return color
        }
        if rest && scheduled {
            return Theme.restDay.opacity(0.45)
        }
        if scheduled {
            return Theme.surfaceSecondary
        }
        return Theme.surfaceSecondary.opacity(0.4)
    }
}
