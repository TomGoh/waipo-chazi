import SwiftUI
import UIKit

/// 适老化设计基线：高对比、大尺寸、单一强调色。深/浅色自适应。
enum Theme {
    private static func dyn(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    // 颜色（深/浅都保持高对比）
    static let bg = dyn(light: UIColor(red: 0xFA/255, green: 0xFA/255, blue: 0xF7/255, alpha: 1),
                        dark: UIColor(white: 0.07, alpha: 1))
    static let ink = dyn(light: UIColor(white: 0.10, alpha: 1),
                         dark: UIColor(white: 0.96, alpha: 1))
    static let accent = dyn(light: UIColor(red: 0x2E/255, green: 0x7D/255, blue: 0x32/255, alpha: 1),
                            dark: UIColor(red: 0x55/255, green: 0xC0/255, blue: 0x5C/255, alpha: 1))
    static let card = dyn(light: .white, dark: UIColor(white: 0.16, alpha: 1))
    static let cardStroke = dyn(light: UIColor(white: 0.85, alpha: 1),
                                dark: UIColor(white: 0.32, alpha: 1))
    static let clear = dyn(light: UIColor(red: 0.46, green: 0.42, blue: 0.42, alpha: 1),
                           dark: UIColor(red: 0.82, green: 0.62, blue: 0.58, alpha: 1))
    static let buttonFill = dyn(light: UIColor(white: 0.93, alpha: 1),
                                dark: UIColor(white: 0.22, alpha: 1))
    static let dangerFill = dyn(light: UIColor(white: 0.95, alpha: 1),
                                dark: UIColor(white: 0.20, alpha: 1))
    static let warn = dyn(light: UIColor(red: 0.72, green: 0.45, blue: 0.0, alpha: 1),
                          dark: UIColor(red: 0.98, green: 0.72, blue: 0.30, alpha: 1))

    // 尺寸
    static let bigButtonHeight: CGFloat = 70
    static let primaryPlayHeight: CGFloat = 90
    static let minTapTarget: CGFloat = 70
    static let corner: CGFloat = 16
    static let cellSize: CGFloat = 84

    // 字号
    static let heroCharacter: CGFloat = 200
    static let candidateCharacter: CGFloat = 60
    static let homophoneCharacter: CGFloat = 48
}
