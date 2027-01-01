import Foundation
import UserNotifications

enum NotificationManager {
    private static let timerIdentifier = "com.temmka.rhythm.timerEnd"
    static let taskIdentifierPrefix = "com.temmka.rhythm.task."
    static let snoozeIdentifierPrefix = "com.temmka.rhythm.snooze."

    static let taskCategoryIdentifier = "com.temmka.rhythm.taskReminder"
    static let actionMarkDone = "com.temmka.rhythm.action.markDone"
    static let actionSnooze15 = "com.temmka.rhythm.action.snooze15"
    static let actionSnooze60 = "com.temmka.rhythm.action.snooze60"

    private static let maxScheduledTaskNotifications = 58

    // MARK: - Categories & Authorization

    static func configureCategories() {
        let doneAction = UNNotificationAction(
            identifier: actionMarkDone,
            title: "Выполнено",
            options: []
        )
        let snooze15Action = UNNotificationAction(
            identifier: actionSnooze15,
            title: "Через 15 мин",
            options: []
        )
        let snooze60Action = UNNotificationAction(
            identifier: actionSnooze60,
            title: "Через 1 час",
            options: []
        )

        let taskCategory = UNNotificationCategory(
            identifier: taskCategoryIdentifier,
            actions: [doneAction, snooze15Action, snooze60Action],
            intentIdentifiers: [],
            options: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([taskCategory])
    }

    static func fetchAuthorizationStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            completion(settings.authorizationStatus)
        }
    }

    static func requestAuthorizationIfNeeded() {
        requestAuthorization(completion: nil)
    }

    static func requestAuthorization(completion: ((UNAuthorizationStatus) -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    completion?(granted ? .authorized : .denied)
                }
            default:
                completion?(settings.authorizationStatus)
            }
        }
    }

    // MARK: - Focus Timer Notifications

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

    // MARK: - Task Reminders

    static func syncTaskReminders(from data: PlannerData) {
        let center = UNUserNotificationCenter.current()
        let now = Date()

        center.getPendingNotificationRequests { pending in
            let staleTaskIds = pending
                .map(\.identifier)
                .filter { $0.hasPrefix(taskIdentifierPrefix) }
            if !staleTaskIds.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: staleTaskIds)
            }

            var scheduledCount = 0

            // 1. One-time tasks sorted chronologically so nearest reminders are prioritized
            var oneTimeCandidates: [(task: PlannerTask, fireDate: Date)] = []
            for task in data.tasks where !task.isArchived {
                guard case .oneTime(let taskDateKey) = task.schedule,
                      let reminder = task.reminder,
                      let fireDate = reminder.fireDate(forOneTimeTaskDateKey: taskDateKey),
                      fireDate > now else {
                    continue
                }
                let isDone = data.completions[taskDateKey]?.contains(task.id) ?? false
                if !isDone {
                    oneTimeCandidates.append((task, fireDate))
                }
            }
            oneTimeCandidates.sort { $0.fireDate < $1.fireDate }

            for item in oneTimeCandidates {
                guard scheduledCount < maxScheduledTaskNotifications else { break }
                let components = DateKey.calendar.dateComponents(
                    [.year, .month, .day, .hour, .minute],
                    from: item.fireDate
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let content = makeTaskContent(for: item.task)
                let identifier = "\(taskIdentifierPrefix)\(item.task.id.uuidString).once"
                let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
                center.add(request) { _ in }
                scheduledCount += 1
            }

            // 2. Recurring tasks (one weekly repeating trigger per selected weekday)
            let recurringTasks = data.tasks
                .filter { !$0.isArchived && $0.isRecurring && $0.reminder != nil }
                .sorted { $0.createdAt < $1.createdAt }

            for task in recurringTasks {
                guard case .recurring(let weekdays) = task.schedule,
                      let reminder = task.reminder else {
                    continue
                }
                let sortedDays = Weekday.orderedMondayFirst.filter { weekdays.contains($0) }
                for day in sortedDays {
                    guard scheduledCount < maxScheduledTaskNotifications else { break }
                    var components = DateComponents()
                    components.calendar = DateKey.calendar
                    components.weekday = day.rawValue
                    components.hour = reminder.hour
                    components.minute = reminder.minute

                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                    let content = makeTaskContent(for: task)
                    let identifier = "\(taskIdentifierPrefix)\(task.id.uuidString).wd\(day.rawValue)"
                    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
                    center.add(request) { _ in }
                    scheduledCount += 1
                }
            }
        }
    }

    static func scheduleSnooze(taskId: UUID, taskTitle: String, taskNote: String, minutes: Int) {
        cancelSnooze(taskId: taskId)
        let clampedMinutes = max(1, minutes)

        let content = UNMutableNotificationContent()
        content.title = taskTitle
        content.body = taskNote.isEmpty ? "Напоминание о задаче в Rhythm" : taskNote
        content.sound = .default
        content.categoryIdentifier = taskCategoryIdentifier
        content.userInfo = [
            "taskId": taskId.uuidString,
            "taskTitle": taskTitle,
            "taskNote": taskNote
        ]

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(clampedMinutes * 60),
            repeats: false
        )
        let identifier = "\(snoozeIdentifierPrefix)\(taskId.uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    static func cancelSnooze(taskId: UUID) {
        let identifier = "\(snoozeIdentifierPrefix)\(taskId.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    private static func makeTaskContent(for task: PlannerTask) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = task.title
        content.body = task.note.isEmpty ? "Время для задачи в Rhythm" : task.note
        content.sound = .default
        content.categoryIdentifier = taskCategoryIdentifier
        content.userInfo = [
            "taskId": task.id.uuidString,
            "taskTitle": task.title,
            "taskNote": task.note
        ]
        return content
    }
}

// MARK: - Notification Delegate

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    var onMarkTaskDone: ((UUID) -> Void)?
    var onOpenTask: ((UUID) -> Void)?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let taskId = (userInfo["taskId"] as? String).flatMap(UUID.init(uuidString:))
        let taskTitle = (userInfo["taskTitle"] as? String) ?? response.notification.request.content.title
        let taskNote = (userInfo["taskNote"] as? String) ?? ""

        switch response.actionIdentifier {
        case NotificationManager.actionMarkDone:
            if let taskId {
                Task { @MainActor [weak self] in
                    self?.onMarkTaskDone?(taskId)
                }
            }
        case NotificationManager.actionSnooze15:
            if let taskId {
                NotificationManager.scheduleSnooze(
                    taskId: taskId,
                    taskTitle: taskTitle,
                    taskNote: taskNote,
                    minutes: 15
                )
            }
        case NotificationManager.actionSnooze60:
            if let taskId {
                NotificationManager.scheduleSnooze(
                    taskId: taskId,
                    taskTitle: taskTitle,
                    taskNote: taskNote,
                    minutes: 60
                )
            }
        case UNNotificationDefaultActionIdentifier:
            if let taskId {
                Task { @MainActor [weak self] in
                    self?.onOpenTask?(taskId)
                }
            }
        default:
            break
        }

        completionHandler()
    }
}
