import SwiftUI

extension View {
    @ViewBuilder
    func rhythmWidgetBackground<V: View>(@ViewBuilder _ background: () -> V) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) {
                background()
            }
        } else {
            self.background(background())
        }
    }
}

func rhythmTaskWord(_ count: Int) -> String {
    let mod10 = count % 10
    let mod100 = count % 100
    if mod10 == 1 && mod100 != 11 { return "дело" }
    if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "дела" }
    return "дел"
}

func rhythmDayWord(_ count: Int) -> String {
    let mod10 = count % 10
    let mod100 = count % 100
    if mod10 == 1 && mod100 != 11 { return "день" }
    if (2...4).contains(mod10) && !(12...14).contains(mod100) { return "дня" }
    return "дней"
}

func rhythmShortWidgetDate(for date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = DateKey.ruLocale
    formatter.calendar = DateKey.calendar
    formatter.dateFormat = "E, d MMM"
    let text = formatter.string(from: date)
    return text.prefix(1).uppercased() + text.dropFirst()
}
