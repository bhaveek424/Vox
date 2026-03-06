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

    @Test
    func completedSessionsArePersistedToHistoryStore() async throws {
        let hotkey = MockHotkeyMonitor()
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("history.json", isDirectory: false)
        let historyStore = TranscriptionHistoryStore(fileURL: fileURL, maxRecordCount: 10)
        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: MockRecorder(),
            asrEngine: MockAsrEngine(result: "raw transcript"),
            postProcessor: MockPostProcessor(result: "Processed transcript"),
            textInjector: MockTextInjector(),
            soundEffectsPlayer: MockSoundPlayer(),
            minimumHoldDurationForProcessing: 0
        )

        let appModel = VoxAppModel(
            coordinator: coordinator,
            transcriptionHistoryStore: historyStore
        )

        hotkey.simulateDown()
        try await Task.sleep(for: .milliseconds(20))
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(220))

        #expect(appModel.transcriptionHistoryStore.records.count == 1)
        #expect(appModel.transcriptionHistoryStore.records.first?.status == .success)
        #expect(appModel.transcriptionMetrics.successCount == 1)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "VoxAppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
