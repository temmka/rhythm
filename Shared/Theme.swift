import SwiftUI
import UIKit

enum Theme {
    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let canvas = adaptive(
        light: UIColor(red: 0.969, green: 0.961, blue: 0.941, alpha: 1), // warm #F7F5F0
        dark: UIColor(red: 0.086, green: 0.098, blue: 0.094, alpha: 1)   // deep #161918
    )

    static let surface = adaptive(
        light: UIColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1),
        dark: UIColor(red: 0.133, green: 0.149, blue: 0.141, alpha: 1)   // #222624
    )

    static let surfaceSecondary = adaptive(
        light: UIColor(red: 0.933, green: 0.922, blue: 0.894, alpha: 1), // #EEEBE4
        dark: UIColor(red: 0.176, green: 0.196, blue: 0.188, alpha: 1)   // #2D3230
    )

    static let border = adaptive(
        light: UIColor(red: 0.875, green: 0.859, blue: 0.824, alpha: 1), // #DFDBD2
        dark: UIColor(red: 0.235, green: 0.263, blue: 0.251, alpha: 1)   // #3C4340
    )

    static let textPrimary = adaptive(
        light: UIColor(red: 0.125, green: 0.149, blue: 0.137, alpha: 1), // #202623
        dark: UIColor(red: 0.933, green: 0.925, blue: 0.902, alpha: 1)   // #EEECE6
    )

    static let textSecondary = adaptive(
        light: UIColor(red: 0.431, green: 0.455, blue: 0.435, alpha: 1), // #6E746F
        dark: UIColor(red: 0.620, green: 0.651, blue: 0.631, alpha: 1)   // #9EA6A1
    )

    static let accent = adaptive(
        light: UIColor(red: 0.275, green: 0.451, blue: 0.373, alpha: 1), // #46735F
        dark: UIColor(red: 0.427, green: 0.639, blue: 0.541, alpha: 1)   // #6DA38A
    )

    static let restDay = adaptive(
        light: UIColor(red: 0.380, green: 0.514, blue: 0.639, alpha: 1), // calm blue
        dark: UIColor(red: 0.525, green: 0.678, blue: 0.816, alpha: 1)
    )

    static let streakWarm = adaptive(
        light: UIColor(red: 0.824, green: 0.522, blue: 0.263, alpha: 1), // warm amber
        dark: UIColor(red: 0.910, green: 0.659, blue: 0.396, alpha: 1)
    )
}
