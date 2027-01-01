import AppIntents
import Foundation
import WidgetKit

@available(iOS 17.0, *)
struct ToggleTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Отметить задачу"
    static var description = IntentDescription("Переключает выполнение задачи на сегодня.")

    @Parameter(title: "ID задачи")
    var taskId: String

    init() {}

    init(taskId: String) {
        self.taskId = taskId
    }

    func perform() async throws -> some IntentResult {
        if let uuid = UUID(uuidString: taskId) {
            SharedStorage.toggleCompletion(taskId: uuid, on: Date())
            WidgetCenter.shared.reloadAllTimelines()
        }
        return .result()
    }
}
