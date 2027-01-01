import Foundation
import UIKit

enum TimerPhase {
    case focus
    case shortBreak
}

enum TimerState {
    case idle
    case running
    case paused
    case finished
}

@MainActor
final class FocusTimerManager: ObservableObject {
    @Published var phase: TimerPhase = .focus
    @Published var state: TimerState = .idle
    @Published var totalDurationSeconds: Int = 25 * 60
    @Published var remainingSeconds: Int = 25 * 60
    @Published var activeTaskId: UUID?
    @Published var activeTaskTitle: String = ""
    @Published var activeTaskColor: TaskColor?

    var onFocusCompleted: ((UUID?, String, Int) -> Void)?

    private var targetEndDate: Date?
    private var timer: Timer?

    var progress: Double {
        guard totalDurationSeconds > 0 else { return 0 }
        let elapsed = Double(totalDurationSeconds - remainingSeconds)
        return min(max(elapsed / Double(totalDurationSeconds), 0), 1)
    }

    var formattedTime: String {
        let clamped = max(0, remainingSeconds)
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var durationMinutes: Int {
        max(1, totalDurationSeconds / 60)
    }

    func selectTask(_ task: PlannerTask?) {
        activeTaskId = task?.id
        activeTaskTitle = task?.title ?? ""
        activeTaskColor = task?.color
        if let minutes = task?.defaultFocusMinutes, state == .idle, phase == .focus {
            setDuration(minutes: minutes)
        }
    }

    func startForTask(_ task: PlannerTask) {
        stopTicker()
        phase = .focus
        activeTaskId = task.id
        activeTaskTitle = task.title
        activeTaskColor = task.color
        let minutes = task.defaultFocusMinutes ?? 25
        totalDurationSeconds = minutes * 60
        remainingSeconds = totalDurationSeconds
        start()
    }

    func handleAppBecameActive() {
        if state == .running {
            tick()
        }
    }

    func setDuration(minutes: Int) {
        let clamped = min(max(minutes, 1), 120)
        stopTicker()
        state = .idle
        totalDurationSeconds = clamped * 60
        remainingSeconds = totalDurationSeconds
        targetEndDate = nil
        NotificationManager.cancelTimerNotification()
        FocusLiveActivityManager.endImmediately()
        updateIdleTimer(disabled: false)
    }

    func adjustDuration(byMinutes delta: Int) {
        guard state == .idle else { return }
        let next = min(max(durationMinutes + delta, 5), 120)
        setDuration(minutes: next)
        HapticManager.selection()
    }

    func start() {
        NotificationManager.requestAuthorizationIfNeeded()
        if remainingSeconds <= 0 {
            remainingSeconds = totalDurationSeconds
        }
        let now = Date()
        let endDate = now.addingTimeInterval(TimeInterval(remainingSeconds))
        let elapsed = max(0, totalDurationSeconds - remainingSeconds)
        let startDate = now.addingTimeInterval(-TimeInterval(elapsed))
        targetEndDate = endDate
        state = .running
        NotificationManager.scheduleTimerEnd(
            in: TimeInterval(remainingSeconds),
            taskTitle: activeTaskTitle.isEmpty ? nil : activeTaskTitle,
            isBreak: phase == .shortBreak
        )
        FocusLiveActivityManager.startOrUpdate(
            taskTitle: activeTaskTitle,
            isBreak: phase == .shortBreak,
            color: activeTaskColor,
            startDate: startDate,
            endDate: endDate,
            totalDurationSeconds: totalDurationSeconds,
            isPaused: false,
            pausedRemainingSeconds: remainingSeconds,
            isFinished: false
        )
        updateIdleTimer(disabled: true)
        startTicker()
        HapticManager.impact(.medium)
    }

    func pause() {
        guard state == .running else { return }
        if let end = targetEndDate {
            remainingSeconds = max(0, Int(ceil(end.timeIntervalSinceNow)))
        }
        targetEndDate = nil
        state = .paused
        stopTicker()
        NotificationManager.cancelTimerNotification()
        let now = Date()
        FocusLiveActivityManager.startOrUpdate(
            taskTitle: activeTaskTitle,
            isBreak: phase == .shortBreak,
            color: activeTaskColor,
            startDate: now,
            endDate: now,
            totalDurationSeconds: totalDurationSeconds,
            isPaused: true,
            pausedRemainingSeconds: remainingSeconds,
            isFinished: false
        )
        updateIdleTimer(disabled: false)
        HapticManager.impact(.light)
    }

    func resume() {
        guard state == .paused else { return }
        start()
    }

    func reset() {
        stopTicker()
        targetEndDate = nil
        phase = .focus
        state = .idle
        remainingSeconds = totalDurationSeconds
        NotificationManager.cancelTimerNotification()
        FocusLiveActivityManager.endImmediately()
        updateIdleTimer(disabled: false)
        HapticManager.impact(.light)
    }

    func startBreak(minutes: Int = 5) {
        stopTicker()
        phase = .shortBreak
        totalDurationSeconds = minutes * 60
        remainingSeconds = totalDurationSeconds
        start()
    }

    func startNewFocusSession() {
        stopTicker()
        phase = .focus
        state = .idle
        let defaultMinutes = totalDurationSeconds == 5 * 60 ? 25 * 60 : totalDurationSeconds
        totalDurationSeconds = defaultMinutes
        remainingSeconds = defaultMinutes
        targetEndDate = nil
        NotificationManager.cancelTimerNotification()
        FocusLiveActivityManager.endImmediately()
        updateIdleTimer(disabled: false)
    }

    // MARK: - Ticker

    private func startTicker() {
        stopTicker()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    private func stopTicker() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard state == .running, let end = targetEndDate else { return }
        let remaining = Int(ceil(end.timeIntervalSinceNow))
        if remaining <= 0 {
            completeTimer()
        } else if remaining != remainingSeconds {
            remainingSeconds = remaining
        }
    }

    private func completeTimer() {
        stopTicker()
        targetEndDate = nil
        remainingSeconds = 0
        state = .finished
        NotificationManager.cancelTimerNotification()
        FocusLiveActivityManager.finish(
            taskTitle: activeTaskTitle,
            isBreak: phase == .shortBreak,
            color: activeTaskColor,
            totalDurationSeconds: totalDurationSeconds
        )
        updateIdleTimer(disabled: false)
        HapticManager.success()

        if phase == .focus {
            let title = activeTaskTitle.isEmpty ? "Свободный фокус" : activeTaskTitle
            onFocusCompleted?(activeTaskId, title, durationMinutes)
        }
    }

    private func updateIdleTimer(disabled: Bool) {
        UIApplication.shared.isIdleTimerDisabled = disabled
    }
}
