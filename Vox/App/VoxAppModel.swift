import Foundation
import Combine

@MainActor
final class VoxAppModel: ObservableObject {
    let permissionGate: PermissionGate
    let coordinator: DictationCoordinator
    let modelManager: AsrModelManager
    let postProcessingSettings: PostProcessingSettingsStore
    let transcriptionHistoryStore: TranscriptionHistoryStore

    private let asrEngine: ParakeetAsrEngine
    private var subscriptions = Set<AnyCancellable>()

    init(
        permissionGate: PermissionGate? = nil,
        coordinator: DictationCoordinator? = nil,
        modelManager: AsrModelManager? = nil,
        postProcessingSettings: PostProcessingSettingsStore? = nil,
        transcriptionHistoryStore: TranscriptionHistoryStore? = nil
    ) {
        self.permissionGate = permissionGate ?? PermissionGate()

        let manager = modelManager ?? AsrModelManager()
        self.modelManager = manager
        self.postProcessingSettings = postProcessingSettings ?? PostProcessingSettingsStore()
        self.transcriptionHistoryStore = transcriptionHistoryStore ?? TranscriptionHistoryStore()

        if let coordinator {
            self.coordinator = coordinator
            self.asrEngine = ParakeetAsrEngine()
        } else {
            let hotkeyMonitor = AccessibilityHotkeyMonitor()
            let recorder = AudioRecorderService()
            let engine = ParakeetAsrEngine(runtime: manager.runtime)
            let postProcessor = CompositePostProcessor()
            let textInjector = PasteboardTextInjector()
            let soundEffectsPlayer = SoundEffectsPlayer()

            self.asrEngine = engine
            self.coordinator = DictationCoordinator(
                hotkeyMonitor: hotkeyMonitor,
                recorder: recorder,
                asrEngine: engine,
                postProcessor: postProcessor,
                textInjector: textInjector,
                soundEffectsPlayer: soundEffectsPlayer
            )
        }

        self.coordinator.selectedBackend = self.postProcessingSettings.selectedBackend
        self.coordinator.prepareSelectedPostProcessingBackend()

        // Forward objectWillChange from nested ObservableObjects so the
        // view re-renders when permissions, coordinator state, or model
        // state change.
        self.permissionGate.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)

        self.coordinator.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)

        self.transcriptionHistoryStore.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)

        self.postProcessingSettings.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &subscriptions)

        self.postProcessingSettings.$selectedBackend
            .receive(on: DispatchQueue.main)
            .sink { [weak self] backend in
                self?.coordinator.selectedBackend = backend
                self?.coordinator.prepareSelectedPostProcessingBackend()
            }
            .store(in: &subscriptions)

        self.coordinator.$lastCompletedSession
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] outcome in
                self?.transcriptionHistoryStore.append(TranscriptionRecord(outcome: outcome))
            }
            .store(in: &subscriptions)

        manager.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.objectWillChange.send()
                guard let self else { return }
                if state.isReady {
                    self.asrEngine.updateRuntime(manager.runtime)
                }
            }
            .store(in: &subscriptions)

        // Activate immediately so hotkey, permissions, and model loading
        // start on cold launch — not deferred until the menu popover opens.
        // Skip during UI tests: the global event tap blocks XCTest automation.
        let env = ProcessInfo.processInfo.environment
        let isTestMode = env["XCTestConfigurationFilePath"] != nil
            || env["VOX_UI_TEST_MODE"] != nil
        if !isTestMode {
            activate()
        }
    }

    func activate() {
        modelManager.loadModelsIfNeeded()
        refreshPermissionsAndCoordinator()
    }

    func refreshPermissionsAndCoordinator() {
        permissionGate.refresh()

        if permissionGate.isReadyForDictation {
            coordinator.start()
        } else {
            coordinator.stop()
        }
    }

    func requestMicrophoneAccess() {
        Task {
            await permissionGate.requestMicrophoneAccess()
            refreshPermissionsAndCoordinator()
        }
    }

    func requestAccessibilityAccess() {
        permissionGate.requestAccessibilityPrompt()
        refreshPermissionsAndCoordinator()
    }

    var transcriptionMetrics: TranscriptionMetrics {
        transcriptionHistoryStore.metrics
    }
}
