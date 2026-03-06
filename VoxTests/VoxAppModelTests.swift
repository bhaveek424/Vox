import Foundation
import Testing
@testable import Vox

@MainActor
struct VoxAppModelTests {
    @Test
    func settingsSelectionUpdatesCoordinatorBackend() async throws {
        let defaults = makeDefaults()
        let settings = PostProcessingSettingsStore(defaults: defaults)
        settings.selectedBackend = .apple

        let coordinator = DictationCoordinator(
            hotkeyMonitor: MockHotkeyMonitor(),
            recorder: MockRecorder(),
            asrEngine: MockAsrEngine(result: "raw transcript"),
            postProcessor: MockPostProcessor(result: "Processed transcript"),
            textInjector: MockTextInjector(),
            soundEffectsPlayer: MockSoundPlayer()
        )

        let appModel = VoxAppModel(
            coordinator: coordinator,
            postProcessingSettings: settings
        )

        #expect(appModel.coordinator.selectedBackend == .apple)

        appModel.postProcessingSettings.selectedBackend = .deterministic
        try await Task.sleep(for: .milliseconds(20))

        #expect(appModel.coordinator.selectedBackend == .deterministic)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "VoxAppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
