import ActivityKit
import Foundation
import SwiftUI

@available(iOS 16.1, *)
struct FocusActivityAttributes: ActivityAttributes {
    var sessionId: String

    struct ContentState: Codable, Hashable {
        var taskTitle: String
        var isBreak: Bool
        var colorRawValue: String
        var startDate: Date
        var endDate: Date
        var totalDurationSeconds: Int
        var isPaused: Bool
        var pausedRemainingSeconds: Int
        var isFinished: Bool

        var displayTitle: String {
            if !taskTitle.isEmpty {
                return taskTitle
            }
            return isBreak ? "Короткий перерыв" : "Свободный фокус"
        }

        var accentColor: Color {
            if isBreak {
                return Theme.restDay
            }
            return TaskColor(rawValue: colorRawValue)?.color ?? Theme.accent
        }

        var safeTimerRange: ClosedRange<Date> {
            startDate...max(startDate, endDate)
        }

        var showsHours: Bool {
            totalDurationSeconds >= 3600
        }

        var formattedPausedTime: String {
            let clamped = max(0, pausedRemainingSeconds)
            let hours = clamped / 3600
            let minutes = (clamped % 3600) / 60
            let seconds = clamped % 60
            if hours > 0 {
                return String(format: "%d:%02d:%02d", hours, minutes, seconds)
            }
            return String(format: "%02d:%02d", minutes, seconds)
        }

        var pausedProgress: Double {
            let total = Double(max(totalDurationSeconds, 1))
            let elapsed = Double(totalDurationSeconds - max(0, pausedRemainingSeconds))
            return min(max(elapsed / total, 0), 1)
        }
    }
}
