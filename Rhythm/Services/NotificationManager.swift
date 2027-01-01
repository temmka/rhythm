import Foundation
import UserNotifications

enum NotificationManager {
    private static let timerIdentifier = "com.temmka.rhythm.timerEnd"

    static func requestAuthorizationIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    static func scheduleTimerEnd(in seconds: TimeInterval, taskTitle: String?, isBreak: Bool) {
        cancelTimerNotification()
        guard seconds >= 1 else { return }

        let content = UNMutableNotificationContent()
        if isBreak {
            content.title = "Перерыв завершён"
            content.body = "Когда будешь готов, можно вернуться к следующему шагу."
        } else {
            content.title = "Фокус завершён"
            if let taskTitle, !taskTitle.isEmpty {
                content.body = "Отличная работа над «\(taskTitle)». Сделай короткую паузу."
            } else {
                content.body = "Время фокуса вышло. Хороший ритм!"
            }
        }
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: timerIdentifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    static func cancelTimerNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timerIdentifier])
    }
}
