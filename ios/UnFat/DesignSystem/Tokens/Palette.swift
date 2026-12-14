import SwiftUI
import UIKit

/// Color tokens (SPEC "Design decisions" > Color). One accent; everything else is a system semantic color.
/// Over target is never red: the overflow uses `overTarget` (an opaque secondary gray).
enum Palette {
    /// Coral accent #FF6A3D, from the `AccentColor` asset (same value in light and dark).
    static var accent: Color { Color("AccentColor") }

    /// Accent for small text on light grouped backgrounds: #C23B14 reaches 5.3:1 on white where the
    /// brand coral (2.9:1) does not. Dark mode keeps the brand coral. Not for graphite hero cards.
    static var accentText: Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(Palette.accent) : UIColor(red: 0.76, green: 0.23, blue: 0.08, alpha: 1) })
    }

    static var groupedBackground: Color { Color(uiColor: .systemGroupedBackground) }
    static var secondaryGroupedBackground: Color { Color(uiColor: .secondarySystemGroupedBackground) }
    static var label: Color { Color(uiColor: .label) }
    static var secondaryLabel: Color { Color(uiColor: .secondaryLabel) }
    static var tertiaryLabel: Color { Color(uiColor: .tertiaryLabel) }
    static var separator: Color { Color(uiColor: .separator) }

    /// Track of rings and bars; also the resting fill of chips and keypad keys.
    static var track: Color { Color(uiColor: .tertiarySystemFill) }
    /// Pressed state of filled controls (keypad keys).
    static var pressedFill: Color { Color(uiColor: .secondarySystemFill) }

    /// Second ring lap and "kcal fazla" text when over target. Opaque (`systemGray`), because the
    /// translucent `secondaryLabel` turns brown where the lap overlaps the accent stroke.
    static var overTarget: Color { Color(uiColor: .systemGray) }
    /// Text on accent-filled controls (selected chips).
    static var onAccent: Color { .white }
    /// Three tones of the accent family, so the macro bars read apart without a second hue.
    static var macroProtein: Color { Color(red: 0.90, green: 0.32, blue: 0.13) }
    static var macroCarbs: Color { accent }
    static var macroFat: Color { Color(red: 1.0, green: 0.69, blue: 0.30) }
    /// System red, for destructive actions only.
    static var destructive: Color { .red }
}
