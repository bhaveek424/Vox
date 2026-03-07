import AppKit
import Combine
import Foundation

@MainActor
final class VoxAppModel: ObservableObject {
    let permissionGate: PermissionGate
    let coordinator: DictationCoordinator
    let modelManager: AsrModelManager
    let postProcessingSettings: PostProcessingSettingsStore
    let transcriptionHistoryStore: TranscriptionHistoryStore

    private let asrEngine: ParakeetAsrEngine
    private let retryPostProcessor = CompositePostProcessor()
    private var recordingOverlayController: RecordingOverlayController?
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
            recordingOverlayController = RecordingOverlayController(coordinator: self.coordinator)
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

    func playRecording(for record: TranscriptionRecord) {
        guard let recordingURL = record.recordingURL else { return }
        NSWorkspace.shared.open(recordingURL)
    }

    func showRecordingInFinder(for record: TranscriptionRecord) {
        guard let recordingURL = record.recordingURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([recordingURL])
    }

    func deleteRecording(for record: TranscriptionRecord) {
        transcriptionHistoryStore.deleteRecording(for: record.id)
    }

    func retryTranscription(for record: TranscriptionRecord) {
        guard let recordingURL = record.recordingURL else { return }

        Task {
            let startedAt = Date()

            do {
                let rawTranscript = try await asrEngine.transcribe(audioURL: recordingURL)
                let cleanedRaw = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)

                guard !cleanedRaw.isEmpty else {
                    transcriptionHistoryStore.append(
                        TranscriptionRecord(
                            id: UUID(),
                            createdAt: Date(),
                            recordingFilePath: recordingURL.path,
                            rawTranscript: "",
                            processedText: "",
                            selectedBackend: record.selectedBackend,
                            effectiveBackend: nil,
                            warning: "Speech recognition returned an empty transcript.",
                            error: nil,
                            recordingDuration: record.recordingDuration,
                            transcriptionDuration: Date().timeIntervalSince(startedAt),
                            processingDuration: nil,
                            pasteDuration: nil,
                            totalDuration: Date().timeIntervalSince(startedAt),
                            status: .dropped
                        )
                    )
                    return
                }

                let processingStartedAt = Date()
                let result = await retryPostProcessor.process(
                    raw: cleanedRaw,
                    backend: record.selectedBackend,
                    context: PostProcessingContext(
                        locale: Locale.current,
                        conservativeMode: false
                    )
                )

                let cleanedProcessed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleanedProcessed.isEmpty else {
                    transcriptionHistoryStore.append(
                        TranscriptionRecord(
                            id: UUID(),
                            createdAt: Date(),
                            recordingFilePath: recordingURL.path,
                            rawTranscript: cleanedRaw,
                            processedText: "",
                            selectedBackend: record.selectedBackend,
                            effectiveBackend: result.effectiveBackend,
                            warning: "Post-processing returned empty text.",
                            error: nil,
                            recordingDuration: record.recordingDuration,
                            transcriptionDuration: processingStartedAt.timeIntervalSince(startedAt),
                            processingDuration: Date().timeIntervalSince(processingStartedAt),
                            pasteDuration: nil,
                            totalDuration: Date().timeIntervalSince(startedAt),
                            status: .dropped
                        )
                    )
                    return
                }

                transcriptionHistoryStore.append(
                    TranscriptionRecord(
                        id: UUID(),
                        createdAt: Date(),
                        recordingFilePath: recordingURL.path,
                        rawTranscript: cleanedRaw,
                        processedText: cleanedProcessed,
                        selectedBackend: record.selectedBackend,
                        effectiveBackend: result.effectiveBackend,
                        warning: result.warning,
                        error: nil,
                        recordingDuration: record.recordingDuration,
                        transcriptionDuration: processingStartedAt.timeIntervalSince(startedAt),
                        processingDuration: Date().timeIntervalSince(processingStartedAt),
                        pasteDuration: nil,
                        totalDuration: Date().timeIntervalSince(startedAt),
                        status: .success
                    )
                )
            } catch {
                transcriptionHistoryStore.append(
                    TranscriptionRecord(
                        id: UUID(),
                        createdAt: Date(),
                        recordingFilePath: recordingURL.path,
                        rawTranscript: "",
                        processedText: "",
                        selectedBackend: record.selectedBackend,
                        effectiveBackend: nil,
                        warning: nil,
                        error: error.localizedDescription,
                        recordingDuration: record.recordingDuration,
                        transcriptionDuration: nil,
                        processingDuration: nil,
                        pasteDuration: nil,
                        totalDuration: Date().timeIntervalSince(startedAt),
                        status: .failed
                    )
                )
            }
        }
    }
}
