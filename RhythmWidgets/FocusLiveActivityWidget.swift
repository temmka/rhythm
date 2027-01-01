import ActivityKit
import SwiftUI
import WidgetKit

@available(iOS 16.1, *)
private func focusActivityIsDone(_ context: ActivityViewContext<FocusActivityAttributes>) -> Bool {
    if context.state.isFinished { return true }
    if #available(iOSApplicationExtension 16.2, *) {
        return context.isStale
    }
    return false
}

@available(iOS 16.1, *)
struct FocusLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusLockScreenView(context: context)
                .activityBackgroundTint(Theme.surface.opacity(0.92))
                .activitySystemActionForegroundColor(Theme.textPrimary)
                .widgetURL(URL(string: "rhythm://focus"))
        } dynamicIsland: { context in
            let isDone = focusActivityIsDone(context)
            let accent = context.state.accentColor

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: phaseIcon(state: context.state, isDone: isDone))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(accent)
                        Text(phaseShortLabel(state: context.state, isDone: isDone))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(accent)
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    islandCountdownText(state: context.state, isDone: isDone, accent: accent)
                        .font(.title2.weight(.bold).monospacedDigit())
                        .multilineTextAlignment(.trailing)
                        .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(context.state.displayTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        progressBar(state: context.state, isDone: isDone, accent: accent)
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 4)
                }
            } compactLeading: {
                Image(systemName: phaseIcon(state: context.state, isDone: isDone))
                    .font(.caption.weight(.bold))
                    .foregroundColor(accent)
            } compactTrailing: {
                compactTrailingView(state: context.state, isDone: isDone, accent: accent)
            } minimal: {
                Image(systemName: isDone ? "checkmark" : phaseIcon(state: context.state, isDone: isDone))
                    .font(.caption2.weight(.bold))
                    .foregroundColor(accent)
            }
            .widgetURL(URL(string: "rhythm://focus"))
            .keylineTint(accent)
        }
    }

    // MARK: - Helpers

    private func phaseIcon(state: FocusActivityAttributes.ContentState, isDone: Bool) -> String {
        if isDone { return "checkmark.circle.fill" }
        if state.isPaused { return "pause.fill" }
        return state.isBreak ? "moon.fill" : "timer"
    }

    private func phaseShortLabel(state: FocusActivityAttributes.ContentState, isDone: Bool) -> String {
        if isDone { return "Готово" }
        if state.isPaused { return "Пауза" }
        return state.isBreak ? "Перерыв" : "Фокус"
    }

    @ViewBuilder
    private func islandCountdownText(
        state: FocusActivityAttributes.ContentState,
        isDone: Bool,
        accent: Color
    ) -> some View {
        if isDone {
            Text("00:00")
                .foregroundColor(accent)
        } else if state.isPaused {
            Text(state.formattedPausedTime)
                .foregroundColor(.white.opacity(0.75))
        } else {
            Text(timerInterval: state.safeTimerRange, countsDown: true, showsHours: state.showsHours)
                .foregroundColor(.white)
        }
    }

    @ViewBuilder
    private func compactTrailingView(
        state: FocusActivityAttributes.ContentState,
        isDone: Bool,
        accent: Color
    ) -> some View {
        if isDone {
            Image(systemName: "checkmark")
                .font(.caption2.weight(.bold))
                .foregroundColor(accent)
        } else if state.isPaused {
            Text(state.formattedPausedTime)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundColor(.white.opacity(0.75))
                .frame(minWidth: 36, alignment: .trailing)
        } else {
            Text(timerInterval: state.safeTimerRange, countsDown: true, showsHours: state.showsHours)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundColor(accent)
                .multilineTextAlignment(.trailing)
                .frame(width: state.showsHours ? 54 : 40)
        }
    }

    @ViewBuilder
    private func progressBar(
        state: FocusActivityAttributes.ContentState,
        isDone: Bool,
        accent: Color
    ) -> some View {
        if isDone {
            ProgressView(value: 1.0)
                .tint(accent)
        } else if state.isPaused {
            ProgressView(value: state.pausedProgress)
                .tint(accent)
        } else {
            ProgressView(timerInterval: state.safeTimerRange, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(accent)
        }
    }
}

@available(iOS 16.1, *)
private struct FocusLockScreenView: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    private var isDone: Bool {
        focusActivityIsDone(context)
    }

    private var accent: Color {
        context.state.accentColor
    }

    private var badgeText: String {
        if isDone { return "ЗАВЕРШЕНО" }
        if context.state.isPaused { return "НА ПАУЗЕ" }
        return context.state.isBreak ? "ПЕРЕРЫВ" : "ФОКУС"
    }

    private var iconName: String {
        if isDone { return "checkmark" }
        if context.state.isPaused { return "pause.fill" }
        return context.state.isBreak ? "moon.fill" : "timer"
    }

    private var footerText: String {
        if isDone { return "Сессия завершена — открой Rhythm" }
        if context.state.isPaused { return "Таймер на паузе" }
        return context.state.isBreak ? "Выдохни и отдохни" : "Будь здесь и сейчас"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.18))
                        .frame(width: 38, height: 38)
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(badgeText)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundColor(accent)
                    Text(context.state.displayTitle)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                countdownView
                    .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.trailing)
            }

            progressView

            Text(footerText)
                .font(.caption2)
                .foregroundColor(Theme.textSecondary)
        }
        .padding(16)
    }

    @ViewBuilder
    private var countdownView: some View {
        if isDone {
            Text("00:00")
                .foregroundColor(accent)
        } else if context.state.isPaused {
            Text(context.state.formattedPausedTime)
                .foregroundColor(Theme.textSecondary)
        } else {
            Text(
                timerInterval: context.state.safeTimerRange,
                countsDown: true,
                showsHours: context.state.showsHours
            )
            .foregroundColor(Theme.textPrimary)
        }
    }

    @ViewBuilder
    private var progressView: some View {
        if isDone {
            ProgressView(value: 1.0)
                .tint(accent)
        } else if context.state.isPaused {
            ProgressView(value: context.state.pausedProgress)
                .tint(accent)
        } else {
            ProgressView(timerInterval: context.state.safeTimerRange, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(accent)
        }
    }
}
