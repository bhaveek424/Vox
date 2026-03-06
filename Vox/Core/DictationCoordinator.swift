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
            conservativeMode: true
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
        lastError = nil
        lastPostProcessingResult = nil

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
        let transcriptionStartedAt = Date()
        do {
            let audioURL = try await recorder.stop()
            soundEffectsPlayer.play(.stop)

            let recordingDuration = Date().timeIntervalSince(recordingStartedAt ?? transcriptionStartedAt)

            if recordingDuration < minimumHoldDurationForProcessing {
                try? FileManager.default.removeItem(at: audioURL)
                logger.info("Recording dropped as too short: \(recordingDuration, privacy: .public)s")
                transition(to: .idle)
                return
            }

            transition(to: .transcribing)
            let rawTranscript = try await asrEngine.transcribe(audioURL: audioURL)
            try? FileManager.default.removeItem(at: audioURL)

            if Task.isCancelled { return }

            let cleanedRaw = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanedRaw.isEmpty else {
                transition(to: .idle)
                return
            }

            lastRawTranscript = cleanedRaw

            let processingStartedAt = Date()
            transition(to: .processing)

            let context = PostProcessingContext(
                locale: Locale.current,
                conservativeMode: true
            )
            let result = await postProcessor.process(
                raw: cleanedRaw,
                backend: selectedBackend,
                context: context
            )
            lastPostProcessingResult = result

            let cleanedProcessed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanedProcessed.isEmpty else {
                transition(to: .idle)
                return
            }

            lastProcessedText = cleanedProcessed

            let outputStartedAt = Date()
            transition(to: .outputting)
            try await textInjector.paste(text: cleanedProcessed)
            soundEffectsPlayer.play(.paste)

            let total = Date().timeIntervalSince(sessionStartedAt ?? transcriptionStartedAt)
            let timings = DictationStageTimings(
                recordingSeconds: recordingDuration,
                transcriptionSeconds: processingStartedAt.timeIntervalSince(transcriptionStartedAt),
                processingSeconds: outputStartedAt.timeIntervalSince(processingStartedAt),
                pasteSeconds: Date().timeIntervalSince(outputStartedAt),
                totalSeconds: total
            )
            lastTimings = timings

            logger.info(
                "Dictation timings (s) record=\(timings.recordingSeconds, privacy: .public), transcribe=\(timings.transcriptionSeconds, privacy: .public), process=\(timings.processingSeconds, privacy: .public), paste=\(timings.pasteSeconds, privacy: .public), total=\(timings.totalSeconds, privacy: .public), selected=\(result.selectedBackend.rawValue, privacy: .public), effective=\(result.effectiveBackend.rawValue, privacy: .public)"
            )

            if let warning = result.warning {
                logger.warning("Post-processing warning: \(warning, privacy: .public)")
            }

            transition(to: .idle)
        } catch {
            fail(with: error.localizedDescription)
        }
    }

    private func handleCancel() async {
        if state == .recording {
            if let recordingURL = try? await recorder.stop() {
                try? FileManager.default.removeItem(at: recordingURL)
            }
        }

        pipelineTask?.cancel()
        pipelineTask = nil
        transition(to: .idle)
    }

    private func fail(with message: String) {
        lastError = message
        soundEffectsPlayer.play(.error)
        transition(to: .failed)
        transition(to: .idle)
    }

    private func transition(to newState: DictationState) {
        state = newState
    }
}
