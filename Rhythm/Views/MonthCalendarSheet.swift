import SwiftUI

struct MonthCalendarSheet: View {
    @EnvironmentObject private var store: PlannerStore
    @Environment(\.dismiss) private var dismiss

    @State private var displayedMonth: Date = Date()

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.canvas.ignoresSafeArea()

                VStack(spacing: 18) {
                    monthHeader

                    HStack(spacing: 6) {
                        ForEach(Weekday.orderedMondayFirst) { day in
                            Text(day.shortTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(Theme.textSecondary)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    let cells = DateKey.monthGrid(containing: displayedMonth)
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                            if let date {
                                dayCell(for: date)
                            } else {
                                Color.clear.frame(height: 44)
                            }
                        }
                    }

                    legend
                    Spacer()
                }
                .padding(16)
            }
            .navigationTitle("Календарь")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сегодня") {
                        store.selectedDate = DateKey.startOfDay(Date())
                        dismiss()
                    }
                }
            }
            .onAppear {
                displayedMonth = store.selectedDate
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var monthHeader: some View {
        HStack {
            Button {
                displayedMonth = DateKey.addMonths(-1, to: displayedMonth)
                HapticManager.selection()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundColor(Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(Theme.surface)
                    .clipShape(Circle())
            }

            Spacer()

            Text(DateKey.monthYearString(for: displayedMonth))
                .font(.title3.weight(.bold))
                .foregroundColor(Theme.textPrimary)

            Spacer()

            Button {
                displayedMonth = DateKey.addMonths(1, to: displayedMonth)
                HapticManager.selection()
            } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .foregroundColor(Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(Theme.surface)
                    .clipShape(Circle())
            }
        }
    }

    private func dayCell(for date: Date) -> some View {
        let isSelected = DateKey.isSameDay(date, store.selectedDate)
        let isToday = DateKey.isToday(date)
        let isRest = store.isRestDay(date)
        let ratio = store.dayCompletionRatio(for: date)

        return Button {
            store.selectedDate = DateKey.startOfDay(date)
            HapticManager.selection()
            dismiss()
        } label: {
            VStack(spacing: 3) {
                Text("\(DateKey.dayNumber(for: date))")
                    .font(.system(size: 15, weight: isToday || isSelected ? .bold : .medium, design: .rounded))
                    .foregroundColor(textColor(isSelected: isSelected, isRest: isRest, ratio: ratio))

                if isRest {
                    Circle()
                        .fill(Theme.restDay)
                        .frame(width: 5, height: 5)
                } else if isToday {
                    Circle()
                        .fill(isSelected ? .white : Theme.accent)
                        .frame(width: 5, height: 5)
                } else {
                    Color.clear.frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(backgroundColor(isSelected: isSelected, isRest: isRest, ratio: ratio))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Theme.accent : (isToday ? Theme.accent.opacity(0.6) : Theme.border.opacity(0.5)), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func backgroundColor(isSelected: Bool, isRest: Bool, ratio: Double) -> Color {
        if isSelected {
            return Theme.accent
        }
        if isRest {
            return Theme.restDay.opacity(0.18)
        }
        if ratio >= 1 {
            return Theme.accent.opacity(0.45)
        } else if ratio >= 0.5 {
            return Theme.accent.opacity(0.26)
        } else if ratio > 0 {
            return Theme.accent.opacity(0.12)
        }
        return Theme.surface
    }

    private func textColor(isSelected: Bool, isRest: Bool, ratio: Double) -> Color {
        if isSelected {
            return .white
        }
        if isRest {
            return Theme.restDay
        }
        return Theme.textPrimary
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(color: Theme.accent.opacity(0.18), label: "Часть")
            legendItem(color: Theme.accent.opacity(0.48), label: "Всё")
            legendItem(color: Theme.restDay.opacity(0.25), label: "Отдых")
        }
        .font(.caption)
        .foregroundColor(Theme.textSecondary)
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4)
                .fill(color)
                .frame(width: 14, height: 14)
            Text(label)
        }
    }
}
