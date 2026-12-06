#if DEBUG
import SwiftUI

enum SettingsDebugScreen: Hashable, Sendable {
    case settings
    case methodology
    case acknowledgements
}

/// Settings and its about pages on the fixture profile.
struct SettingsDebugView: View {
    let kind: SettingsDebugScreen

    var body: some View {
        switch kind {
        case .settings: SettingsScreen()
        case .methodology: NavigationStack { MethodologyView() }
        case .acknowledgements: NavigationStack { AcknowledgementsView() }
        }
    }
}
#endif
