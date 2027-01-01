import SwiftUI

struct TaskEditorSheet: View {
    @EnvironmentObject private var store: PlannerStore
    @Environment(\.dismiss) private var dismiss

    enum ScheduleMode: Int, CaseIterable {
        case oneTime
        case recurring

        var title: String {
            switch self {
            case .oneTime: return "Разовая"
            case .recurring: return "По дням недели"
            }
        }
    }

    let editingTask: PlannerTask?
    let initialDate: Date

    @State private var title: String = ""
    @State private var note: String = ""
    @State private var scheduleMode: ScheduleMode = .oneTime
    @State private var oneTimeDate: Date = Date()
    @State private var selectedWeekdays: Set<Weekday> = Weekday.weekdaysSet
    @State private var color: TaskColor = .sage
    @State private var focusEnabled: Bool = true
    @State private var focusMinutes: Int = 25
    @State private var showingDeleteConfirm = false

    private let focusPresets = [10, 15, 25, 45, 60]

    init(
        editingTask: PlannerTask? = nil,
        initialDate: Date = Date(),
        defaultRecurring: Bool = false
    ) {
        self.editingTask = editingTask
        self.initialDate = initialDate

        if let task = editingTask {
            _title = State(initialValue: task.title)
            _note = State(initialValue: task.note)
            _color = State(initialValue: task.color)
            if let mins = task.defaultFocusMinutes {
                _focusEnabled = State(initialValue: true)
                _focusMinutes = State(initialValue: mins)
            } else {
                _focusEnabled = State(initialValue: false)
                _focusMinutes = State(initialValue: 25)
            }
            switch task.schedule {
            case .oneTime(let key):
                _scheduleMode = State(initialValue: .oneTime)
                _oneTimeDate = State(initialValue: DateKey.date(from: key) ?? initialDate)
            case .recurring(let days):
                _scheduleMode = State(initialValue: .recurring)
                _selectedWeekdays = State(initialValue: days)
            }
        } else {
            _scheduleMode = State(initialValue: defaultRecurring ? .recurring : .oneTime)
            _oneTimeDate = State(initialValue: initialDate)
            _selectedWeekdays = State(initialValue: defaultRecurring ? Weekday.everyDaySet : [Weekday.from(date: initialDate)])
        }
    }

    private var canSave: Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        if scheduleMode == .recurring && selectedWeekdays.isEmpty { return false }
        return true
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        textFieldsSection
                        scheduleSection
                        focusSection
                        colorSection

                        if editingTask != nil {
                            deleteButton
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(editingTask == nil ? "Новая задача" : "Редактирование")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .confirmationDialog(
                "Удалить задачу?",
                isPresented: $showingDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Удалить", role: .destructive) {
                    if let editingTask {
                        store.deleteTask(editingTask)
                    }
                    dismiss()
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Задача и её история отметок будут удалены.")
            }
        }
    }

    private var textFieldsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Название задачи или привычки", text: $title)
                .font(.body)
                .foregroundColor(Theme.textPrimary)
                .padding(14)
                .background(Theme.surface)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.border, lineWidth: 1))

            TextField("Короткая заметка (необязательно)", text: $note)
                .font(.subheadline)
                .foregroundColor(Theme.textPrimary)
                .padding(14)
                .background(Theme.surface)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.border, lineWidth: 1))
        }
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("РАСПИСАНИЕ")
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.textSecondary)
                .tracking(0.8)

            Picker("Тип", selection: $scheduleMode) {
                ForEach(ScheduleMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if scheduleMode == .oneTime {
                DatePicker(
                    "Дата",
                    selection: $oneTimeDate,
                    displayedComponents: .date
                )
                .environment(\.locale, DateKey.ruLocale)
                .padding(12)
                .background(Theme.surface)
                .cornerRadius(14)
            } else {
                VStack(spacing: 12) {
                    HStack(spacing: 6) {
                        ForEach(Weekday.orderedMondayFirst) { day in
                            let selected = selectedWeekdays.contains(day)
                            Button {
                                if selected {
                                    selectedWeekdays.remove(day)
                                } else {
                                    selectedWeekdays.insert(day)
                                }
                                HapticManager.selection()
                            } label: {
                                Text(day.shortTitle)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(selected ? .white : Theme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 42)
                                    .background(selected ? color.color : Theme.surfaceSecondary)
                                    .cornerRadius(11)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 8) {
                        presetPill(title: "Каждый день", days: Weekday.everyDaySet)
                        presetPill(title: "Будни", days: Weekday.weekdaysSet)
                        presetPill(title: "Выходные", days: Weekday.weekendSet)
                    }
                }
                .padding(12)
                .background(Theme.surface)
                .cornerRadius(14)
            }
        }
    }

    private func presetPill(title: String, days: Set<Weekday>) -> some View {
        let active = selectedWeekdays == days
        return Button {
            selectedWeekdays = days
            HapticManager.selection()
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundColor(active ? .white : Theme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(active ? color.color : Theme.surfaceSecondary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var focusSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ТАЙМЕР ФОКУСА")
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.textSecondary)
                .tracking(0.8)

            VStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        durationChip(label: "Нет", isSelected: !focusEnabled) {
                            focusEnabled = false
                            HapticManager.selection()
                        }
                        ForEach(focusPresets, id: \.self) { mins in
                            durationChip(label: "\(mins) мин", isSelected: focusEnabled && focusMinutes == mins) {
                                focusEnabled = true
                                focusMinutes = mins
                                HapticManager.selection()
                            }
                        }
                    }
                }

                if focusEnabled {
                    Stepper(value: $focusMinutes, in: 5...120, step: 5) {
                        HStack {
                            Text("Длительность")
                                .font(.subheadline)
                                .foregroundColor(Theme.textSecondary)
                            Spacer()
                            Text("\(focusMinutes) мин")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundColor(Theme.textPrimary)
                        }
                    }
                }
            }
            .padding(12)
            .background(Theme.surface)
            .cornerRadius(14)
        }
    }

    private func durationChip(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(isSelected ? .white : Theme.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? color.color : Theme.surfaceSecondary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ЦВЕТ")
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.textSecondary)
                .tracking(0.8)

            HStack(spacing: 12) {
                ForEach(TaskColor.allCases) { swatch in
                    let isSelected = color == swatch
                    Button {
                        color = swatch
                        HapticManager.selection()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(swatch.color)
                                .frame(width: 34, height: 34)
                            if isSelected {
                                Circle()
                                    .stroke(Theme.textPrimary, lineWidth: 2.5)
                                    .frame(width: 42, height: 42)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.title)
                }
            }
            .padding(12)
            .background(Theme.surface)
            .cornerRadius(14)
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteConfirm = true
        } label: {
            Label("Удалить задачу", systemImage: "trash")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.red.opacity(0.1))
                .cornerRadius(14)
        }
        .padding(.top, 4)
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let schedule: TaskSchedule = scheduleMode == .oneTime
            ? .oneTime(dateKey: DateKey.string(from: oneTimeDate))
            : .recurring(weekdays: selectedWeekdays)
        let focusValue: Int? = focusEnabled ? focusMinutes : nil

        if var existing = editingTask {
            existing.title = trimmedTitle
            existing.note = trimmedNote
            existing.schedule = schedule
            existing.color = color
            existing.defaultFocusMinutes = focusValue
            store.updateTask(existing)
        } else {
            let newTask = PlannerTask(
                title: trimmedTitle,
                note: trimmedNote,
                schedule: schedule,
                color: color,
                defaultFocusMinutes: focusValue,
                createdAt: Date(),
                createdDateKey: DateKey.string(from: Date())
            )
            store.addTask(newTask)
        }
        HapticManager.success()
        dismiss()
    }
}
