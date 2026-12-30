// Made by design/tokens/build.mjs from design/tokens.json. Do not edit.
import SwiftUI

enum Tokens {
    enum Colors {
        /// background of every screen
        static let paper = Color(light: (0xFFFFFF, 1), dark: (0x0E0E10, 1))
        /// sheets, trays, popovers
        static let raised = Color(light: (0xFFFFFF, 1), dark: (0x1B1B1E, 1))
        /// sidebar
        static let side = Color(light: (0xF6F6F7, 1), dark: (0x161618, 1))
        /// text and icons
        static let ink = Color(light: (0x141416, 1), dark: (0xF5F5F7, 1))
        /// second text
        static let ink2 = Color(light: (0x67676D, 1), dark: (0xA1A1A8, 1))
        /// segmented control, selected row, empty place
        static let fill = Color(light: (0x141416, 0.055), dark: (0xFFFFFF, 0.102))
        /// only where space is not enough
        static let line = Color(light: (0x141416, 0.11), dark: (0xFFFFFF, 0.141))
        /// the one main action, the selected thing
        static let accent = Color(light: (0x8A2433, 1), dark: (0xF0687C, 1))
        /// text on accent
        static let onAccent = Color(light: (0xFFFFFF, 1), dark: (0x1A0B0E, 1))
        /// delete
        static let danger = Color(light: (0xC4232F, 1), dark: (0xFF6B6B, 1))
        /// camera background
        static let film = Color(light: (0x000000, 1), dark: (0x000000, 1))
        /// empty shot in the camera
        static let filmCell = Color(light: (0x1C1C1F, 1), dark: (0x1C1C1F, 1))
        /// text in the camera
        static let filmInk = Color(light: (0xFFFFFF, 1), dark: (0xFFFFFF, 1))
        /// second text in the camera
        static let filmInk2 = Color(light: (0x98989F, 1), dark: (0x98989F, 1))
        /// accent in the camera
        static let filmAccent = Color(light: (0xF0687C, 1), dark: (0xF0687C, 1))
    }
    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 40
    }
    enum Margin {
        static let phone: CGFloat = 20
        static let wide: CGFloat = 40
    }
    enum Gutter {
        static let phone: CGFloat = 8
        static let wide: CGFloat = 16
    }
    enum Radius {
        static let cell: CGFloat = 10
        static let row: CGFloat = 12
        static let picture: CGFloat = 28
        static let sheet: CGFloat = 34
    }
    enum Size {
        static let touch: CGFloat = 44
        static let touchMac: CGFloat = 32
        static let button: CGFloat = 54
        static let buttonMac: CGFloat = 44
        static let row: CGFloat = 56
        static let rowMac: CGFloat = 44
    }
    enum Fonts {
        static let family = "Asta Sans"
        static let brand = "Playfair Display"
    }
    enum Motion {
        static let spring = Animation.spring(response: 0.38, dampingFraction: 0.86)
        static let press = Animation.easeOut(duration: 0.14)
        static let fade = Animation.easeInOut(duration: 0.2)
    }
    enum TypeStyle: CaseIterable {
        case title, headline, body, label, small, tab

        struct Values { let phone: CGFloat; let wide: CGFloat; let mac: CGFloat; let weight: Font.Weight; let style: Font.TextStyle }
        var values: Values {
            switch self {
            case .title: Values(phone: 34, wide: 44, mac: 44, weight: .bold, style: .largeTitle)
            case .headline: Values(phone: 17, wide: 17, mac: 15, weight: .semibold, style: .headline)
            case .body: Values(phone: 17, wide: 17, mac: 14, weight: .regular, style: .body)
            case .label: Values(phone: 16, wide: 16, mac: 14, weight: .medium, style: .callout)
            case .small: Values(phone: 14, wide: 14, mac: 13, weight: .regular, style: .footnote)
            case .tab: Values(phone: 11, wide: 16, mac: 14, weight: .medium, style: .caption2)
            }
        }
    }
}
