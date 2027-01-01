import ActivityKit
import Foundation

@MainActor
enum FocusLiveActivityManager {
    private static var currentActivityId: String?

    static func startOrUpdate(
        taskTitle: String,
        isBreak: Bool,
        color: TaskColor?,
        startDate: Date,
        endDate: Date,
        totalDurationSeconds: Int,
        isPaused: Bool,
        pausedRemainingSeconds: Int,
        isFinished: Bool
    ) {
        guard #available(iOS 16.2, *) else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let state = FocusActivityAttributes.ContentState(
            taskTitle: taskTitle,
            isBreak: isBreak,
            colorRawValue: color?.rawValue ?? TaskColor.sage.rawValue,
            startDate: startDate,
            endDate: endDate,
            totalDurationSeconds: totalDurationSeconds,
            isPaused: isPaused,
            pausedRemainingSeconds: pausedRemainingSeconds,
            isFinished: isFinished
        )

        let staleDate: Date? = (isPaused || isFinished) ? nil : endDate
        let content = ActivityContent(state: state, staleDate: staleDate)

        if let existing = activeActivity() {
            currentActivityId = existing.id
            Task {
                await existing.update(content)
            }
            return
        }

        let attributes = FocusActivityAttributes(sessionId: UUID().uuidString)
        do {
            let activity = try Activity<FocusActivityAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            currentActivityId = activity.id
        } catch {
            // Live Activities may be unavailable or rejected by system limits; keep timer running.
        }
    }

    static func finish(
        taskTitle: String,
        isBreak: Bool,
        color: TaskColor?,
        totalDurationSeconds: Int
    ) {
        guard #available(iOS 16.2, *) else { return }
        let now = Date()
        let state = FocusActivityAttributes.ContentState(
            taskTitle: taskTitle,
            isBreak: isBreak,
            colorRawValue: color?.rawValue ?? TaskColor.sage.rawValue,
            startDate: now,
            endDate: now,
            totalDurationSeconds: totalDurationSeconds,
            isPaused: false,
            pausedRemainingSeconds: 0,
            isFinished: true
        )
        let content = ActivityContent(state: state, staleDate: nil)
        let dismissalDate = now.addingTimeInterval(60)
        let activities = Activity<FocusActivityAttributes>.activities
        currentActivityId = nil

        Task {
            for activity in activities {
                await activity.end(content, dismissalPolicy: .after(dismissalDate))
            }
        }
    }

    static func endImmediately() {
        guard #available(iOS 16.2, *) else { return }
        let activities = Activity<FocusActivityAttributes>.activities
        currentActivityId = nil
        guard !activities.isEmpty else { return }

        Task {
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    static func cleanupOrphanedActivities() {
        endImmediately()
    }

    @available(iOS 16.2, *)
    private static func activeActivity() -> Activity<FocusActivityAttributes>? {
        let activities = Activity<FocusActivityAttributes>.activities
        if let id = currentActivityId,
           let matched = activities.first(where: { $0.id == id }) {
            return matched
        }
        return activities.first
    }
}
