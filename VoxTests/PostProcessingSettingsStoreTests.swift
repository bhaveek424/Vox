import Foundation
import Testing
@testable import Vox

@MainActor
struct PostProcessingSettingsStoreTests {
    @Test
    func defaultsToDeterministicAndConservativeMode() {
        let defaults = makeDefaults()
        let store = PostProcessingSettingsStore(defaults: defaults)

        #expect(store.selectedBackend == .deterministic)
        #expect(store.qwenConservativeMode)
    }

    @Test
    func persistsBackendSelection() {
        let defaults = makeDefaults()
        let store = PostProcessingSettingsStore(defaults: defaults)

        store.selectedBackend = .apple

        let reloadedStore = PostProcessingSettingsStore(defaults: defaults)
        #expect(reloadedStore.selectedBackend == .apple)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "PostProcessingSettingsStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
