import Combine
import Foundation

@MainActor
final class PostProcessingSettingsStore: ObservableObject {
    @Published var selectedBackend: PostProcessingBackend {
        didSet {
            guard selectedBackend != oldValue else { return }
            defaults.set(selectedBackend.rawValue, forKey: Keys.selectedBackend)
        }
    }

    @Published var qwenConservativeMode: Bool {
        didSet {
            guard qwenConservativeMode != oldValue else { return }
            defaults.set(qwenConservativeMode, forKey: Keys.qwenConservativeMode)
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let rawValue = defaults.string(forKey: Keys.selectedBackend),
           let backend = PostProcessingBackend(rawValue: rawValue) {
            self.selectedBackend = backend
        } else {
            self.selectedBackend = .deterministic
        }
        if defaults.object(forKey: Keys.qwenConservativeMode) == nil {
            self.qwenConservativeMode = true
        } else {
            self.qwenConservativeMode = defaults.bool(forKey: Keys.qwenConservativeMode)
        }
    }
}

private enum Keys {
    static let selectedBackend = "selectedPostProcessingBackend"
    static let qwenConservativeMode = "qwenConservativeMode"
}
