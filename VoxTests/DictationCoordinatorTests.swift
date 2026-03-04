import Foundation
import Testing
@testable import Vox

@MainActor
struct DictationCoordinatorTests {
    @Test
    func shortHoldDoesNotPasteOutput() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = MockAsrEngine(result: "hello world")
        let processor = MockTextProcessor(result: "Hello world")
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            textProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 1.0
        )

        coordinator.start()
        hotkey.simulateDown()
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(120))

        #expect(coordinator.state == .idle)
        #expect(injector.pastedTexts.isEmpty)
    }

    @Test
    func successfulPipelinePastesProcessedText() async throws {
        let hotkey = MockHotkeyMonitor()
        let recorder = MockRecorder()
        let asr = MockAsrEngine(result: "raw transcript")
        let processor = MockTextProcessor(result: "Processed transcript")
        let injector = MockTextInjector()
        let sounds = MockSoundPlayer()

        let coordinator = DictationCoordinator(
            hotkeyMonitor: hotkey,
            recorder: recorder,
            asrEngine: asr,
            textProcessor: processor,
            textInjector: injector,
            soundEffectsPlayer: sounds,
            minimumHoldDurationForProcessing: 0
        )

        coordinator.start()
        hotkey.simulateDown()
        try await Task.sleep(for: .milliseconds(20))
        hotkey.simulateUp()

        try await Task.sleep(for: .milliseconds(220))

        #expect(coordinator.state == .idle)
        #expect(injector.pastedTexts == ["Processed transcript"])
        #expect(coordinator.lastProcessedText == "Processed transcript")
    }
}

final class MockHotkeyMonitor: HotkeyMonitor {
    var onHotkeyDown: (() -> Void)?
    var onHotkeyUp: (() -> Void)?
    var onCancel: (() -> Void)?

    private(set) var isRunning = false

    func start() throws {
        isRunning = true
    }

    func stop() {
        isRunning = false
    }

    func simulateDown() {
        onHotkeyDown?()
    }

    func simulateUp() {
        onHotkeyUp?()
    }
}

final class MockRecorder: Recorder {
    private let fileURL: URL

    init() {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("m4a")
        try? Data([1, 2, 3]).write(to: path)
        fileURL = path
    }

    func start(microphoneID: String?) {
        _ = microphoneID
    }

    func stop() async throws -> URL {
        fileURL
    }
}

final class MockAsrEngine: AsrEngine {
    private let result: String

    init(result: String) {
        self.result = result
    }

    func transcribe(audioURL: URL) async throws -> String {
        _ = audioURL
        return result
    }
}

final class MockTextProcessor: TextProcessor {
    private let result: String

    init(result: String) {
        self.result = result
    }

    func process(raw: String) -> String {
        _ = raw
        return result
    }
}

@MainActor
final class MockTextInjector: TextInjector {
    private(set) var pastedTexts: [String] = []

    func paste(text: String) async throws {
        pastedTexts.append(text)
    }
}

final class MockSoundPlayer: SoundPlaying {
    private(set) var cues: [SoundCue] = []

    func play(_ cue: SoundCue) {
        cues.append(cue)
    }
}
