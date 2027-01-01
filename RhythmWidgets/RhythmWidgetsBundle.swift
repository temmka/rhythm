import SwiftUI
import WidgetKit

@main
struct RhythmWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayRhythmWidget()
        StreakHeatmapWidget()
        if #available(iOSApplicationExtension 16.1, *) {
            FocusLiveActivityWidget()
        }
    }
}
