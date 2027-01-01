import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: PlannerStore
    @EnvironmentObject private var timerManager: FocusTimerManager

    @State private var showingNewTask = false
    @State private var editingTask: PlannerTask?
    @State private var showingMonthCalendar = false

    private var habits: [PlannerTask] {
        store.habitTasks(for: store.selectedDate)
    }

    private var oneTimeTasks: [PlannerTask] {
        store.oneTimeTasks(for: store.selectedDate)
    }

    private var progress: (completed: Int, total: Int) {
        store.completionProgress(for: store.selectedDate)
    }

    private var isRestDay: Bool {
        store.isRestDay(store.selectedDate)
    }

    private var overallStreak: Int {
        store.overallStreak()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        headerBar
                        weekStrip
                        progressCard

                        if habits.isEmpty && oneTimeTasks.isEmpty {
                            emptyStateCard
                        } else {
                            if !habits.isEmpty {
                                taskSection(title: "Привычки", tasks: habits)
                            }
                            if !oneTimeTasks.isEmpty {
                                taskSection(title: "Задачи", tasks: oneTimeTasks)
                            }
                        }

                        Spacer(minLength: 24)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingNewTask) {
                TaskEditorSheet(initialDate: store.selectedDate)
            }
            .sheet(item: $editingTask) { task in
                TaskEditorSheet(editingTask: task, initialDate: store.selectedDate)
            }
            .sheet(isPresented: $showingMonthCalendar) {
                MonthCalendarSheet()
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button {
                    showingMonthCalendar = true
                } label: {
                    HStack(spacing: 6) {
                        Text(DateKey.monthYearString(for: store.selectedDate))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                if !DateKey.isToday(store.selectedDate) {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            store.selectedDate = DateKey.startOfDay(Date())
                        }
                        HapticManager.selection()
                    } label: {
                        Text("Сегодня")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Theme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Theme.accent.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }

                Button {
                    store.selectedTab = .habits
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(overallStreak > 0 ? Theme.streakWarm : Theme.textSecondary)
                        Text("\(overallStreak)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundColor(Theme.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.surface)
                    .overlay(
                        Capsule().stroke(Theme.border, lineWidth: 1)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    showingNewTask = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Theme.accent)
                        .clipShape(Circle())
                }
                .accessibilityLabel("Добавить задачу")
            }

            Text(DateKey.dayHeaderString(for: store.selectedDate))
                .font(.subheadline)
                .foregroundColor(Theme.textSecondary)
        }
    }

    // MARK: - Week Strip

    private var weekStrip: some View {
        let days = DateKey.weekDays(containing: store.selectedDate)

        return HStack(spacing: 4) {
            Button {
                shiftWeek(by: -7)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)
                    .frame(width: 24, height: 52)
            }
            .buttonStyle(.plain)

            HStack(spacing: 4) {
                ForEach(days, id: \.self) { day in
                    weekDayCell(for: day)
                }
            }

            Button {
                shiftWeek(by: 7)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.textSecondary)
                    .frame(width: 24, height: 52)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(Theme.surface)
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Theme.border, lineWidth: 1)
        )
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if value.translation.width < -40 {
                        shiftWeek(by: 7)
                    } else if value.translation.width > 40 {
                        shiftWeek(by: -7)
                    }
                }
        )
    }

    private func weekDayCell(for day: Date) -> some View {
        let isSelected = DateKey.isSameDay(day, store.selectedDate)
        let isToday = DateKey.isToday(day)
        let rest = store.isRestDay(day)
        let ratio = store.dayCompletionRatio(for: day)
        let dayProgress = store.completionProgress(for: day)

        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                store.selectedDate = DateKey.startOfDay(day)
            }
            HapticManager.selection()
        } label: {
            VStack(spacing: 6) {
                Text(DateKey.shortWeekday(for: day))
                    .font(.caption2.weight(.medium))
                    .foregroundColor(isSelected ? .white.opacity(0.85) : Theme.textSecondary)

                Text("\(DateKey.dayNumber(for: day))")
                    .font(.system(size: 16, weight: isSelected || isToday ? .bold : .medium, design: .rounded))
                    .foregroundColor(isSelected ? .white : (isToday ? Theme.accent : Theme.textPrimary))

                if rest {
                    Image(systemName: "moon.fill")
                        .font(.system(size: 7))
                        .foregroundColor(isSelected ? .white : Theme.restDay)
                        .frame(height: 8)
                } else if dayProgress.total > 0 {
                    Circle()
                        .fill(dotColor(isSelected: isSelected, ratio: ratio))
                        .frame(width: 6, height: 6)
                        .frame(height: 8)
                } else {
                    Color.clear
                        .frame(width: 6, height: 8)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Theme.accent : (isToday ? Theme.accent.opacity(0.08) : Color.clear))
            )
        }
        .buttonStyle(.plain)
    }

    private func dotColor(isSelected: Bool, ratio: Double) -> Color {
        if isSelected {
            return ratio >= 1 ? .white : .white.opacity(0.6)
        }
        if ratio >= 1 {
            return Theme.accent
        } else if ratio > 0 {
            return Theme.streakWarm
        }
        return Theme.border
    }

    private func shiftWeek(by days: Int) {
        withAnimation(.easeInOut(duration: 0.22)) {
            store.selectedDate = DateKey.addDays(days, to: store.selectedDate)
        }
        HapticManager.selection()
    }

    // MARK: - Progress Card

    private var progressCard: some View {
        let ratio: Double = progress.total > 0 ? Double(progress.completed) / Double(progress.total) : 0
        let focusMins = store.focusMinutes(for: store.selectedDate)

        return HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(isRestDay ? Theme.restDay.opacity(0.22) : Theme.surfaceSecondary, lineWidth: 7)
                Circle()
                    .trim(from: 0, to: isRestDay ? 1 : ratio)
                    .stroke(
                        isRestDay ? Theme.restDay : Theme.accent,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: ratio)

                if isRestDay {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 20))
                        .foregroundColor(Theme.restDay)
                } else {
                    Text(progress.total > 0 ? "\(progress.completed)/\(progress.total)" : "0")
                        .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(Theme.textPrimary)
                }
            }
            .frame(width: 62, height: 62)

            VStack(alignment: .leading, spacing: 6) {
                Text(encouragementTitle)
                    .font(.headline)
                    .foregroundColor(Theme.textPrimary)

                Text(encouragementSubtitle)
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    if focusMins > 0 {
                        Label("\(focusMins) мин", systemImage: "timer")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(Theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Theme.accent.opacity(0.12))
                            .clipShape(Capsule())
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            store.toggleRestDay(on: store.selectedDate)
                        }
                    } label: {
                        Label(
                            isRestDay ? "Отдых включён" : "День отдыха",
                            systemImage: isRestDay ? "moon.fill" : "moon"
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(isRestDay ? .white : Theme.restDay)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(isRestDay ? Theme.restDay : Theme.restDay.opacity(0.12))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.surface)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    private var encouragementTitle: String {
        if isRestDay {
            return "День восстановления"
        }
        if progress.total == 0 {
            return "Свободный день"
        }
        if progress.completed == progress.total {
            return "Всё на сегодня сделано"
        }
        if progress.completed == 0 {
            return "Начни с одного шага"
        }
        return "Хороший ритм"
    }

    private var encouragementSubtitle: String {
        if isRestDay {
            return "Серия бережно сохраняется. Можно просто отдохнуть."
        }
        if progress.total == 0 {
            return "Добавь задачу или привычку — даже маленькое дело имеет значение."
        }
        if progress.completed == progress.total {
            return "Отличный баланс. Не забудь сделать паузу и похвалить себя."
        }
        let left = progress.total - progress.completed
        return "Осталось \(left) \(taskWord(left)). Без спешки, шаг за шагом."
    }

    private func taskWord(_ count: Int) -> String {
        let mod10 = count % 10
        let mod100 = count % 100
        if mod10 == 1 && mod100 != 11 { return "дело" }
        if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "дела" }
        return "дел"
    }

    // MARK: - Task Sections

    private func taskSection(title: String, tasks: [PlannerTask]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.textSecondary)
                .tracking(0.8)
                .padding(.horizontal, 4)

            VStack(spacing: 10) {
                ForEach(tasks) { task in
                    taskRow(task)
                        .contextMenu {
                            Button {
                                editingTask = task
                            } label: {
                                Label("Редактировать", systemImage: "pencil")
                            }
                            if !store.isCompleted(task, on: store.selectedDate) {
                                Button {
                                    timerManager.startForTask(task)
                                    store.selectedTab = .focus
                                } label: {
                                    Label("Запустить фокус", systemImage: "play.fill")
                                }
                                Button {
                                    NotificationManager.requestAuthorization()
                                    NotificationManager.scheduleSnooze(
                                        taskId: task.id,
                                        taskTitle: task.title,
                                        taskNote: task.note,
                                        minutes: 15
                                    )
                                    HapticManager.success()
                                } label: {
                                    Label("Напомнить через 15 мин", systemImage: "bell.badge")
                                }
                                Button {
                                    NotificationManager.requestAuthorization()
                                    NotificationManager.scheduleSnooze(
                                        taskId: task.id,
                                        taskTitle: task.title,
                                        taskNote: task.note,
                                        minutes: 60
                                    )
                                    HapticManager.success()
                                } label: {
                                    Label("Напомнить через 1 час", systemImage: "bell")
                                }
                            }
                            Button(role: .destructive) {
                                withAnimation {
                                    store.deleteTask(task)
                                }
                            } label: {
                                Label("Удалить", systemImage: "trash")
                            }
                        }
                }
            }
        }
    }

    private func taskRow(_ task: PlannerTask) -> some View {
        let completed = store.isCompleted(task, on: store.selectedDate)
        let streak = task.isRecurring ? store.habitStreak(for: task) : 0

        return HStack(spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    store.toggleCompletion(task: task, on: store.selectedDate)
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(completed ? task.color.color : Color.clear)
                        .frame(width: 28, height: 28)
                    Circle()
                        .stroke(completed ? task.color.color : task.color.color.opacity(0.65), lineWidth: 2)
                        .frame(width: 28, height: 28)
                    if completed {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                editingTask = task
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(.body.weight(.medium))
                        .foregroundColor(completed ? Theme.textSecondary : Theme.textPrimary)
                        .strikethrough(completed, color: Theme.textSecondary)
                        .multilineTextAlignment(.leading)

                    if !task.note.isEmpty {
                        Text(task.note)
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 8) {
                        if let reminder = task.reminder {
                            Label(reminder.summary(for: task.schedule), systemImage: "bell.fill")
                                .font(.caption2.weight(.medium))
                                .foregroundColor(completed ? Theme.textSecondary : Theme.accent)
                        }

                        if task.isRecurring {
                            Label(task.schedule.summary, systemImage: "repeat")
                                .font(.caption2)
                                .foregroundColor(Theme.textSecondary)
                        }

                        if let mins = task.defaultFocusMinutes {
                            Label("\(mins) мин", systemImage: "timer")
                                .font(.caption2)
                                .foregroundColor(Theme.textSecondary)
                        }

                        if streak > 0 {
                            Label("\(streak)", systemImage: "flame.fill")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(Theme.streakWarm)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !completed {
                Button {
                    timerManager.startForTask(task)
                    store.selectedTab = .focus
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(task.color.color)
                        .frame(width: 34, height: 34)
                        .background(task.color.color.opacity(0.14))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Начать фокус")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.surface)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Theme.border, lineWidth: 1)
        )
    }

    // MARK: - Empty State

    private var emptyStateCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "leaf")
                .font(.system(size: 32))
                .foregroundColor(Theme.accent.opacity(0.8))

            Text("Пока здесь спокойно и пусто")
                .font(.headline)
                .foregroundColor(Theme.textPrimary)

            Text("Добавь первую задачу или повторяющуюся привычку, чтобы задать комфортный ритм дня.")
                .font(.subheadline)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            VStack(spacing: 10) {
                Button {
                    showingNewTask = true
                } label: {
                    Label("Добавить задачу", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.accent)
                        .cornerRadius(14)
                }

                if store.data.tasks.isEmpty {
                    Button {
                        withAnimation {
                            store.addStarterHabits()
                        }
                    } label: {
                        Text("Попробовать с 3 привычками")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Theme.accent.opacity(0.12))
                            .cornerRadius(14)
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .background(Theme.surface)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Theme.border, lineWidth: 1)
        )
    }
}
