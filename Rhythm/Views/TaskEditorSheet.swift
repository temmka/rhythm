import SwiftUI
import UIKit
import UserNotifications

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

    enum ReminderDayChoice: Int, CaseIterable {
        case sameDay
        case dayBefore
        case custom

        var title: String {
            switch self {
            case .sameDay: return "В день задачи"
            case .dayBefore: return "За 1 день"
            case .custom: return "Своя дата"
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
    @State private var reminderEnabled: Bool = false
    @State private var reminderTime: Date = Self.defaultReminderTime(hour: 9, minute: 0)
    @State private var reminderDayChoice: ReminderDayChoice = .sameDay
    @State private var customReminderDate: Date = Date()
    @State private var notificationAuthStatus: UNAuthorizationStatus = .notDetermined
    @State private var showingDeleteConfirm = false

    private let focusPresets = [10, 15, 25, 45, 60]
    private let reminderPresets: [(label: String, hour: Int, minute: Int)] = [
        ("09:00", 9, 0),
        ("12:00", 12, 0),
        ("18:00", 18, 0),
        ("21:00", 21, 0)
    ]

    private static func defaultReminderTime(hour: Int, minute: Int) -> Date {
        var components = DateKey.calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = hour
        components.minute = minute
        components.second = 0
        return DateKey.calendar.date(from: components) ?? Date()
    }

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
            let baseDate: Date
            switch task.schedule {
            case .oneTime(let key):
                _scheduleMode = State(initialValue: .oneTime)
                let parsed = DateKey.date(from: key) ?? initialDate
                _oneTimeDate = State(initialValue: parsed)
                baseDate = parsed
            case .recurring(let days):
                _scheduleMode = State(initialValue: .recurring)
                _selectedWeekdays = State(initialValue: days)
                baseDate = initialDate
            }

            if let reminder = task.reminder {
                _reminderEnabled = State(initialValue: true)
                _reminderTime = State(initialValue: Self.defaultReminderTime(hour: reminder.hour, minute: reminder.minute))
                if case .oneTime(let taskKey) = task.schedule, let customKey = reminder.dateKey, customKey != taskKey {
                    let dayBeforeKey = DateKey.string(from: DateKey.addDays(-1, to: baseDate))
                    if customKey == dayBeforeKey {
                        _reminderDayChoice = State(initialValue: .dayBefore)
                        _customReminderDate = State(initialValue: DateKey.addDays(-1, to: baseDate))
                    } else {
                        _reminderDayChoice = State(initialValue: .custom)
                        _customReminderDate = State(initialValue: DateKey.date(from: customKey) ?? baseDate)
                    }
                } else {
                    _reminderDayChoice = State(initialValue: .sameDay)
                    _customReminderDate = State(initialValue: baseDate)
                }
            } else {
                _customReminderDate = State(initialValue: baseDate)
            }
        } else {
            _scheduleMode = State(initialValue: defaultRecurring ? .recurring : .oneTime)
            _oneTimeDate = State(initialValue: initialDate)
            _customReminderDate = State(initialValue: initialDate)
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
                        reminderSection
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
            .onAppear {
                NotificationManager.fetchAuthorizationStatus { status in
                    DispatchQueue.main.async {
                        notificationAuthStatus = status
                    }
                }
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

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("НАПОМИНАНИЕ")
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.textSecondary)
                .tracking(0.8)

            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $reminderEnabled.animation(.easeInOut(duration: 0.2))) {
                    Label {
                        Text("Напомнить о задаче")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(Theme.textPrimary)
                    } icon: {
                        Image(systemName: reminderEnabled ? "bell.fill" : "bell")
                            .foregroundColor(reminderEnabled ? color.color : Theme.textSecondary)
                    }
                }
                .tint(color.color)
                .onChange(of: reminderEnabled) { enabled in
                    if enabled {
                        NotificationManager.requestAuthorization { status in
                            DispatchQueue.main.async {
                                notificationAuthStatus = status
                            }
                        }
                    }
                    HapticManager.selection()
                }

                if reminderEnabled {
                    if notificationAuthStatus == .denied {
                        HStack(spacing: 10) {
                            Image(systemName: "bell.slash.fill")
                                .font(.caption)
                                .foregroundColor(Theme.streakWarm)
                            Text("Уведомления отключены в настройках iPhone")
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                            Spacer(minLength: 4)
                            Button("Настройки") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Theme.accent)
                        }
                        .padding(10)
                        .background(Theme.streakWarm.opacity(0.12))
                        .cornerRadius(10)
                    }

                    if scheduleMode == .oneTime {
                        HStack(spacing: 6) {
                            ForEach(ReminderDayChoice.allCases, id: \.self) { choice in
                                let active = reminderDayChoice == choice
                                Button {
                                    reminderDayChoice = choice
                                    if choice == .custom {
                                        customReminderDate = oneTimeDate
                                    }
                                    HapticManager.selection()
                                } label: {
                                    Text(choice.title)
                                        .font(.caption.weight(.medium))
                                        .foregroundColor(active ? .white : Theme.textSecondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 7)
                                        .frame(maxWidth: .infinity)
                                        .background(active ? color.color : Theme.surfaceSecondary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if reminderDayChoice == .custom {
                            DatePicker(
                                "Дата",
                                selection: $customReminderDate,
                                displayedComponents: .date
                            )
                            .environment(\.locale, DateKey.ruLocale)
                            .font(.subheadline)
                        }
                    } else {
                        Text("Напоминание в выбранные дни недели")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }

                    HStack(spacing: 8) {
                        ForEach(reminderPresets, id: \.label) { preset in
                            let comps = DateKey.calendar.dateComponents([.hour, .minute], from: reminderTime)
                            let isSelected = comps.hour == preset.hour && comps.minute == preset.minute
                            Button {
                                reminderTime = Self.defaultReminderTime(hour: preset.hour, minute: preset.minute)
                                HapticManager.selection()
                            } label: {
                                Text(preset.label)
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundColor(isSelected ? .white : Theme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(isSelected ? color.color : Theme.surfaceSecondary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    DatePicker(
                        "Время",
                        selection: $reminderTime,
                        displayedComponents: .hourAndMinute
                    )
                    .environment(\.locale, DateKey.ruLocale)
                    .font(.subheadline)

                    if scheduleMode == .oneTime, let fireDate = resolvedOneTimeReminderDate(), fireDate <= Date() {
                        Label("Выбранное время уже прошло", systemImage: "exclamationmark.circle")
                            .font(.caption)
                            .foregroundColor(Theme.streakWarm)
                    }
                }
            }
            .padding(12)
            .background(Theme.surface)
            .cornerRadius(14)
        }
    }

    private func resolvedOneTimeReminderDate() -> Date? {
        let comps = DateKey.calendar.dateComponents([.hour, .minute], from: reminderTime)
        let hour = comps.hour ?? 9
        let minute = comps.minute ?? 0
        let taskDateKey = DateKey.string(from: oneTimeDate)
        let overrideKey: String?
        switch reminderDayChoice {
        case .sameDay:
            overrideKey = nil
        case .dayBefore:
            overrideKey = DateKey.string(from: DateKey.addDays(-1, to: oneTimeDate))
        case .custom:
            overrideKey = DateKey.string(from: customReminderDate)
        }
        return TaskReminder(hour: hour, minute: minute, dateKey: overrideKey)
            .fireDate(forOneTimeTaskDateKey: taskDateKey)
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
        let reminderValue: TaskReminder? = {
            guard reminderEnabled else { return nil }
            let comps = DateKey.calendar.dateComponents([.hour, .minute], from: reminderTime)
            let hour = comps.hour ?? 9
            let minute = comps.minute ?? 0
            if scheduleMode == .oneTime {
                let taskDateKey = DateKey.string(from: oneTimeDate)
                let customKey: String?
                switch reminderDayChoice {
                case .sameDay:
                    customKey = nil
                case .dayBefore:
                    customKey = DateKey.string(from: DateKey.addDays(-1, to: oneTimeDate))
                case .custom:
                    let key = DateKey.string(from: customReminderDate)
                    customKey = (key == taskDateKey) ? nil : key
                }
                return TaskReminder(hour: hour, minute: minute, dateKey: customKey)
            } else {
                return TaskReminder(hour: hour, minute: minute, dateKey: nil)
            }
        }()

        if var existing = editingTask {
            existing.title = trimmedTitle
            existing.note = trimmedNote
            existing.schedule = schedule
            existing.color = color
            existing.defaultFocusMinutes = focusValue
            existing.reminder = reminderValue
            store.updateTask(existing)
        } else {
            let newTask = PlannerTask(
                title: trimmedTitle,
                note: trimmedNote,
                schedule: schedule,
                color: color,
                defaultFocusMinutes: focusValue,
                reminder: reminderValue,
                createdAt: Date(),
                createdDateKey: DateKey.string(from: Date())
            )
            store.addTask(newTask)
        }
        HapticManager.success()
        dismiss()
    }
}
