import Foundation
import OSLog
import Combine

@MainActor
final class DictationCoordinator: ObservableObject {
    @Published private(set) var state: DictationState = .idle
    @Published private(set) var lastRawTranscript: String = ""
    @Published private(set) var lastProcessedText: String = ""
    @Published private(set) var lastError: String?
    @Published private(set) var lastTimings: DictationStageTimings?
    @Published private(set) var lastPostProcessingResult: PostProcessingResult?
    @Published private(set) var lastCompletedSession: DictationSessionOutcome?
    @Published private(set) var overlayLevelSamples = Array(repeating: 0.08, count: 14)

    private let logger = Logger(subsystem: "Vox", category: "Coordinator")

    private let hotkeyMonitor: HotkeyMonitor
    private let recorder: Recorder
    private let asrEngine: AsrEngine
    private let postProcessor: PostProcessor
    private let textInjector: TextInjector
    private let soundEffectsPlayer: SoundPlaying

    private let minimumHoldDurationForProcessing: TimeInterval

    /// The backend to use for the next dictation request.
    var selectedBackend: PostProcessingBackend = .deterministic

    private var pipelineTask: Task<Void, Never>?
    private var recordingStartedAt: Date?
    private var sessionStartedAt: Date?
    private var transcriptionStartedAt: Date?
    private var processingStartedAt: Date?
    private var outputStartedAt: Date?
    private var currentRawTranscript: String = ""
    private var currentProcessedText: String = ""
    private var currentPostProcessingResult: PostProcessingResult?

    init(
        hotkeyMonitor: HotkeyMonitor,
        recorder: Recorder,
        asrEngine: AsrEngine,
        postProcessor: PostProcessor,
        textInjector: TextInjector,
        soundEffectsPlayer: SoundPlaying,
        minimumHoldDurationForProcessing: TimeInterval = 0.4
    ) {
        self.hotkeyMonitor = hotkeyMonitor
        self.recorder = recorder
        self.asrEngine = asrEngine
        self.postProcessor = postProcessor
        self.textInjector = textInjector
        self.soundEffectsPlayer = soundEffectsPlayer
        self.minimumHoldDurationForProcessing = minimumHoldDurationForProcessing

        recorder.onLevelUpdate = { [weak self] level in
            guard let self else { return }
            Task { @MainActor in
                self.pushOverlayLevel(level)
            }
        }

        hotkeyMonitor.onHotkeyDown = { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.handleHotkeyDown()
            }
        }

        hotkeyMonitor.onHotkeyUp = { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.handleHotkeyUp()
            }
        }

        hotkeyMonitor.onCancel = { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                await self.handleCancel()
            }
        }
    }

    func start() {
        do {
            try hotkeyMonitor.start()
        } catch {
            fail(with: "Unable to start hotkey monitor. Check Accessibility permissions.")
        }
    }

    func stop() {
        pipelineTask?.cancel()
        pipelineTask = nil
        hotkeyMonitor.stop()
        transition(to: .idle)
    }

    func prepareSelectedPostProcessingBackend() {
        let context = PostProcessingContext(
            locale: Locale.current,
            conservativeMode: false
        )

        Task {
            await postProcessor.prepare(
                backend: selectedBackend,
                context: context
            )
        }
    }

    private func handleHotkeyDown() {
        guard state == .idle else { return }

        sessionStartedAt = Date()
        recordingStartedAt = Date()
        transcriptionStartedAt = nil
        processingStartedAt = nil
        outputStartedAt = nil
        currentRawTranscript = ""
        currentProcessedText = ""
        currentPostProcessingResult = nil
        lastError = nil
        lastPostProcessingResult = nil
        resetOverlayLevels()

        transition(to: .recording)
        soundEffectsPlayer.play(.start)
        recorder.start(microphoneID: nil)
    }

    private func handleHotkeyUp() {
        guard state == .recording, pipelineTask == nil else { return }

        pipelineTask = Task { [weak self] in
            guard let self else { return }
            await self.finishRecordingAndRunPipeline()
            await MainActor.run {
                self.pipelineTask = nil
            }
        }
    }

    private func finishRecordingAndRunPipeline() async {
        transcriptionStartedAt = Date()
        var recordingURL: URL?

        do {
            let audioURL = try await recorder.stop()
            recordingURL = audioURL
            soundEffectsPlayer.play(.stop)

            let recordingDuration = Date().timeIntervalSince(recordingStartedAt ?? self.transcriptionStartedAt ?? Date())

            if recordingDuration < minimumHoldDurationForProcessing {
                try? FileManager.default.removeItem(at: audioURL)
                logger.info("Recording dropped as too short: \(recordingDuration, privacy: .public)s")
                publishCompletedSession(
                    status: .dropped,
                    warning: "Recording was too short to process."
                )
                transition(to: .idle)
                return
            }

            transition(to: .transcribing)
            let rawTranscript = try await asrEngine.transcribe(audioURL: audioURL)

            if Task.isCancelled { return }

            let cleanedRaw = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanedRaw.isEmpty else {
                currentRawTranscript = ""
                publishCompletedSession(
                    status: .dropped,
                    warning: "Speech recognition returned an empty transcript.",
                    recordingURL: recordingURL
                )
                transition(to: .idle)
                return
            }

            currentRawTranscript = cleanedRaw
            lastRawTranscript = cleanedRaw

            processingStartedAt = Date()
            transition(to: .processing)

            let context = PostProcessingContext(
                locale: Locale.current,
                conservativeMode: false
            )
            let result = await postProcessor.process(
                raw: cleanedRaw,
                backend: selectedBackend,
                context: context
            )
            currentPostProcessingResult = result
            lastPostProcessingResult = result

            let cleanedProcessed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanedProcessed.isEmpty else {
                publishCompletedSession(
                    status: .dropped,
                    warning: "Post-processing returned empty text.",
                    recordingURL: recordingURL
                )
                transition(to: .idle)
                return
            }

            currentProcessedText = cleanedProcessed
            lastProcessedText = cleanedProcessed

            outputStartedAt = Date()
            transition(to: .outputting)
            try await textInjector.paste(text: cleanedProcessed)
            soundEffectsPlayer.play(.paste)

            let total = Date().timeIntervalSince(sessionStartedAt ?? self.transcriptionStartedAt ?? Date())
            let timings = DictationStageTimings(
                recordingSeconds: recordingDuration,
                transcriptionSeconds: (processingStartedAt ?? Date()).timeIntervalSince(self.transcriptionStartedAt ?? Date()),
                processingSeconds: (outputStartedAt ?? Date()).timeIntervalSince(processingStartedAt ?? Date()),
                pasteSeconds: Date().timeIntervalSince(outputStartedAt ?? Date()),
                totalSeconds: total
            )
            lastTimings = timings

            logger.info(
                "Dictation timings (s) record=\(timings.recordingSeconds, privacy: .public), transcribe=\(timings.transcriptionSeconds, privacy: .public), process=\(timings.processingSeconds, privacy: .public), paste=\(timings.pasteSeconds, privacy: .public), total=\(timings.totalSeconds, privacy: .public), selected=\(result.selectedBackend.rawValue, privacy: .public), effective=\(result.effectiveBackend.rawValue, privacy: .public)"
            )

            if let warning = result.warning {
                logger.warning("Post-processing warning: \(warning, privacy: .public)")
            }

            publishCompletedSession(status: .success, recordingURL: recordingURL)
            transition(to: .idle)
        } catch {
            fail(with: error.localizedDescription, recordingURL: recordingURL)
        }
    }

    private func handleCancel() async {
        let shouldPublishCancellation = state != .idle

        if state == .recording {
            if let recordingURL = try? await recorder.stop() {
                try? FileManager.default.removeItem(at: recordingURL)
            }
        }

        pipelineTask?.cancel()
        pipelineTask = nil
        if shouldPublishCancellation {
            publishCompletedSession(status: .cancelled)
        }
        transition(to: .idle)
    }

    private func fail(with message: String, recordingURL: URL? = nil) {
        lastError = message
        soundEffectsPlayer.play(.error)
        publishCompletedSession(status: .failed, error: message, recordingURL: recordingURL)
        transition(to: .failed)
        transition(to: .idle)
    }

    private func publishCompletedSession(
        status: TranscriptionStatus,
        warning explicitWarning: String? = nil,
        error explicitError: String? = nil,
        recordingURL: URL? = nil
    ) {
        let result = currentPostProcessingResult ?? lastPostProcessingResult
        let timings = snapshotTimings()
        let outcome = DictationSessionOutcome(
            id: UUID(),
            createdAt: sessionStartedAt ?? Date(),
            recordingFilePath: recordingURL?.standardizedFileURL.path,
            rawTranscript: currentRawTranscript,
            processedText: currentProcessedText,
            selectedBackend: selectedBackend,
            effectiveBackend: result?.effectiveBackend,
            warning: explicitWarning ?? result?.warning,
            error: explicitError,
            recordingDuration: timings.recordingSeconds,
            transcriptionDuration: timings.transcriptionSeconds,
            processingDuration: timings.processingSeconds,
            pasteDuration: timings.pasteSeconds,
            totalDuration: timings.totalSeconds,
            status: status
        )
        lastCompletedSession = outcome
        resetCurrentSessionState()
    }

    private func snapshotTimings(now: Date = Date()) -> PartialDictationTimings {
        let recordingDuration = recordingStartedAt.map { start in
            let end = transcriptionStartedAt ?? now
            return max(0, end.timeIntervalSince(start))
        }

        let transcriptionDuration = transcriptionStartedAt.map { start in
            let end = processingStartedAt ?? outputStartedAt ?? now
            return max(0, end.timeIntervalSince(start))
        }

        let processingDuration = processingStartedAt.map { start in
            let end = outputStartedAt ?? now
            return max(0, end.timeIntervalSince(start))
        }

        let pasteDuration = outputStartedAt.map { start in
            max(0, now.timeIntervalSince(start))
        }

        let totalDuration = sessionStartedAt.map { start in
            max(0, now.timeIntervalSince(start))
        }

        return PartialDictationTimings(
            recordingSeconds: recordingDuration,
            transcriptionSeconds: transcriptionDuration,
            processingSeconds: processingDuration,
            pasteSeconds: pasteDuration,
            totalSeconds: totalDuration
        )
    }

    private func resetCurrentSessionState() {
        recordingStartedAt = nil
        sessionStartedAt = nil
        transcriptionStartedAt = nil
        processingStartedAt = nil
        outputStartedAt = nil
        currentRawTranscript = ""
        currentProcessedText = ""
        currentPostProcessingResult = nil
        resetOverlayLevels()
    }

    private func transition(to newState: DictationState) {
        state = newState
    }

    private func pushOverlayLevel(_ level: Float) {
        guard state == .recording else { return }

        let normalized = max(0.08, min(Double(level), 1))
        var nextSamples = overlayLevelSamples
        nextSamples.removeFirst()
        nextSamples.append(normalized)
        overlayLevelSamples = nextSamples
    }

    private func resetOverlayLevels() {
        overlayLevelSamples = Array(repeating: 0.08, count: overlayLevelSamples.count)
    }
}

private struct PartialDictationTimings {
    let recordingSeconds: TimeInterval?
    let transcriptionSeconds: TimeInterval?
    let processingSeconds: TimeInterval?
    let pasteSeconds: TimeInterval?
    let totalSeconds: TimeInterval?
}
