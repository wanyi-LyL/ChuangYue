import Foundation
import Combine

enum Feature: String, CaseIterable {
    case dockLaunch, dockShow, dockFocus, dockHide, dockHideAll
    case titleShow, hideOthers, titleMinimize

    var parent: Feature? {
        switch self {
        case .dockFocus: return .dockShow
        case .dockHideAll: return .dockHide
        case .hideOthers: return .titleShow
        default: return nil
        }
    }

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

    func active(_ feature: Feature) -> Bool {
        self[feature] && (feature.parent.map { self[$0] } ?? true)
    }

    func allows(_ swipe: Swipe, on hit: DockHit) -> Bool {
        switch hit {
        case .notRunning: return swipe.reveal ? self[.dockLaunch] : active(.dockHideAll)
        case .application: return self[swipe.reveal ? .dockShow : .dockHide]
        case .outside: return self[swipe.reveal ? .titleShow : .titleMinimize]
        case .ignore: return false
        }
    }
}
