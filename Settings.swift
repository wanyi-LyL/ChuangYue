import Foundation
import Combine

enum Feature: String, CaseIterable {
    case dockLaunch, dockShow, dockHide, titleShow, hideOthers, titleMinimize

    var key: String { "gesture." + rawValue }
}

final class GestureSettings: ObservableObject {
    private let defaults: UserDefaults
    @Published private var enabled: Set<Feature>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = Set(Feature.allCases.filter { defaults.object(forKey: $0.key) as? Bool ?? true })
    }

    subscript(_ feature: Feature) -> Bool {
        get { enabled.contains(feature) }
        set {
            defaults.set(newValue, forKey: feature.key)
            if newValue { enabled.insert(feature) } else { enabled.remove(feature) }
        }
    }

    func allows(_ swipe: Swipe, on hit: DockHit) -> Bool {
        switch hit {
        case .notRunning: return swipe.reveal && self[.dockLaunch]
        case .application: return self[swipe.reveal ? .dockShow : .dockHide]
        case .outside: return self[swipe.reveal ? .titleShow : .titleMinimize]
        case .ignore: return false
        }
    }
}
