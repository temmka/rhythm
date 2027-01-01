import SwiftUI

struct FocusView: View {
    @EnvironmentObject private var store: PlannerStore
    @EnvironmentObject private var timerManager: FocusTimerManager

    @State private var showingTaskPicker = false

    private let presets = [10, 15, 25, 45, 60]

    private var todayTasks: [PlannerTask] {
        store.tasks(for: Date())
    }

    private var activeTask: PlannerTask? {
        guard let id = timerManager.activeTaskId else { return nil }
        return store.task(byId: id)
    }

    private var ringColor: Color {
        if timerManager.phase == .shortBreak {
            return Theme.restDay
        }
        return activeTask?.color.color ?? Theme.accent
    }

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            VStack(spacing: 24) {
                phaseBadge
                taskPickerPill

                Spacer(minLength: 4)

                timerRing

                if timerManager.state == .idle {
                    durationControls
                } else if timerManager.state == .finished {
                    finishedCard
                }

                Spacer(minLength: 4)

                if timerManager.state != .finished {
                    actionButtons
                }

                footerStats
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .sheet(isPresented: $showingTaskPicker) {
            FocusTaskPickerSheet(tasks: todayTasks)
        }
    }

    private var phaseBadge: some View {
        Text(timerManager.phase == .shortBreak ? "ПЕРЕРЫВ" : "ФОКУС")
            .font(.caption.weight(.bold))
            .tracking(1.6)
            .foregroundColor(ringColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(ringColor.opacity(0.14))
            .clipShape(Capsule())
    }

    private var taskPickerPill: some View {
        Button {
            if timerManager.state == .idle || timerManager.state == .finished {
                showingTaskPicker = true
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(ringColor)
                    .frame(width: 8, height: 8)
                Text(timerManager.activeTaskTitle.isEmpty ? "Свободный фокус" : timerManager.activeTaskTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)
                if timerManager.state == .idle || timerManager.state == .finished {
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(Theme.textSecondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Theme.surface)
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(Theme.surfaceSecondary, lineWidth: 14)

            Circle()
                .trim(from: 0, to: timerManager.progress)
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: 14, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.35), value: timerManager.progress)

            VStack(spacing: 6) {
                Text(timerManager.formattedTime)
                    .font(.system(size: 54, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(Theme.textPrimary)

                Text(statusCaption)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .frame(width: 260, height: 260)
    }

    private var statusCaption: String {
        switch timerManager.state {
        case .idle:
            return "Готов к старту"
        case .running:
            return timerManager.phase == .shortBreak ? "Выдохни и отдохни" : "Будь здесь и сейчас"
        case .paused:
            return "На паузе"
        case .finished:
            return timerManager.phase == .shortBreak ? "Перерыв окончен" : "Сессия завершена"
        }
    }

    private var durationControls: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { mins in
                    let isSelected = timerManager.durationMinutes == mins && timerManager.phase == .focus
                    Button {
                        timerManager.phase = .focus
                        timerManager.setDuration(minutes: mins)
                        HapticManager.selection()
                    } label: {
                        Text("\(mins)")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundColor(isSelected ? .white : Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(isSelected ? ringColor : Theme.surface)
                            .overlay(
                                Capsule().stroke(isSelected ? Color.clear : Theme.border, lineWidth: 1)
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 16) {
                Button {
                    timerManager.adjustDuration(byMinutes: -5)
                } label: {
                    Label("5 мин", systemImage: "minus")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Theme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.surfaceSecondary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    timerManager.adjustDuration(byMinutes: 5)
                } label: {
                    Label("5 мин", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Theme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.surfaceSecondary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 14) {
            if timerManager.state == .running || timerManager.state == .paused {
                Button {
                    timerManager.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .frame(width: 56, height: 56)
                        .background(Theme.surface)
                        .overlay(Circle().stroke(Theme.border, lineWidth: 1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Сбросить таймер")
            }

            Button {
                switch timerManager.state {
                case .idle:
                    timerManager.start()
                case .running:
                    timerManager.pause()
                case .paused:
                    timerManager.resume()
                case .finished:
                    timerManager.startNewFocusSession()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: primaryButtonIcon)
                        .font(.headline)
                    Text(primaryButtonTitle)
                        .font(.headline)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(ringColor)
                .cornerRadius(28)
            }
            .buttonStyle(.plain)
        }
    }

    private var primaryButtonTitle: String {
        switch timerManager.state {
        case .idle: return "Начать"
        case .running: return "Пауза"
        case .paused: return "Продолжить"
        case .finished: return "Новый фокус"
        }
    }

    private var primaryButtonIcon: String {
        switch timerManager.state {
        case .idle: return "play.fill"
        case .running: return "pause.fill"
        case .paused: return "play.fill"
        case .finished: return "arrow.clockwise"
        }
    }

    private var finishedCard: some View {
        VStack(spacing: 12) {
            Text(timerManager.phase == .focus ? "Отличная концентрация!" : "Перерыв завершён")
                .font(.headline)
                .foregroundColor(Theme.textPrimary)

            if timerManager.phase == .focus,
               let taskId = timerManager.activeTaskId,
               !store.isCompleted(taskId: taskId, on: Date()) {
                Button {
                    store.markCompleted(taskId: taskId, on: Date())
                } label: {
                    Label("Отметить задачу выполненной", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.accent)
                        .cornerRadius(14)
                }
            }

            HStack(spacing: 10) {
                if timerManager.phase == .focus {
                    Button {
                        timerManager.startBreak(minutes: 5)
                    } label: {
                        Text("Перерыв 5 мин")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(Theme.restDay)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Theme.restDay.opacity(0.14))
                            .cornerRadius(14)
                    }
                }

                Button {
                    timerManager.startNewFocusSession()
                } label: {
                    Text("Новый фокус")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.surfaceSecondary)
                        .cornerRadius(14)
                }
            }
        }
        .padding(16)
        .background(Theme.surface)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.border, lineWidth: 1))
    }

    private var footerStats: some View {
        let mins = store.focusMinutes(for: Date())
        return HStack(spacing: 6) {
            Image(systemName: "clock")
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
            Text("Сегодня в фокусе: \(mins) мин")
                .font(.caption.weight(.medium))
                .foregroundColor(Theme.textSecondary)
        }
        .padding(.bottom, 4)
    }
}

private struct FocusTaskPickerSheet: View {
    @EnvironmentObject private var timerManager: FocusTimerManager
    @Environment(\.dismiss) private var dismiss

    let tasks: [PlannerTask]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()

                List {
                    Section {
                        Button {
                            timerManager.selectTask(nil)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "sparkles")
                                    .foregroundColor(Theme.accent)
                                Text("Свободный фокус")
                                    .foregroundColor(Theme.textPrimary)
                                Spacer()
                                if timerManager.activeTaskId == nil {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(Theme.accent)
                                }
                            }
                        }
                    }

                    if !tasks.isEmpty {
                        Section("Задачи на сегодня") {
                            ForEach(tasks) { task in
                                Button {
                                    timerManager.selectTask(task)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Circle()
                                            .fill(task.color.color)
                                            .frame(width: 10, height: 10)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(task.title)
                                                .foregroundColor(Theme.textPrimary)
                                            if let mins = task.defaultFocusMinutes {
                                                Text("\(mins) мин")
                                                    .font(.caption)
                                                    .foregroundColor(Theme.textSecondary)
                                            }
                                        }
                                        Spacer()
                                        if timerManager.activeTaskId == task.id {
                                            Image(systemName: "checkmark")
                                                .foregroundColor(Theme.accent)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Выбор задачи")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
