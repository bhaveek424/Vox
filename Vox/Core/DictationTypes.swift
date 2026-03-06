import Foundation

enum DictationState: String {
    case idle
    case recording
    case transcribing
    case processing
    case outputting
    case failed

    var title: String {
        switch self {
        case .idle: return "Idle"
        case .recording: return "Recording"
        case .transcribing: return "Transcribing"
        case .processing: return "Processing"
        case .outputting: return "Pasting"
        case .failed: return "Failed"
        }
    }

    var systemImage: String {
        switch self {
        case .idle: return "mic"
        case .recording: return "record.circle"
        case .transcribing: return "waveform"
        case .processing: return "text.magnifyingglass"
        case .outputting: return "doc.on.clipboard"
        case .failed: return "exclamationmark.triangle"
        }
    }
}

struct DictationStageTimings {
    let recordingSeconds: TimeInterval
    let transcriptionSeconds: TimeInterval
    let processingSeconds: TimeInterval
    let pasteSeconds: TimeInterval
    let totalSeconds: TimeInterval
}

protocol HotkeyMonitor: AnyObject {
    var onHotkeyDown: (() -> Void)? { get set }
    var onHotkeyUp: (() -> Void)? { get set }
    var onCancel: (() -> Void)? { get set }

    func start() throws
    func stop()
}

protocol Recorder: AnyObject {
    var onLevelUpdate: ((Float) -> Void)? { get set }

    func start(microphoneID: String?)
    func stop() async throws -> URL
}

protocol AsrEngine: AnyObject {
    func transcribe(audioURL: URL) async throws -> String
}

protocol TextProcessor: AnyObject {
    func process(raw: String) -> String
}

protocol TextInjector: AnyObject {
    func paste(text: String) async throws
}

// MARK: - Post-Processing Backend Abstraction

enum PostProcessingBackend: String, CaseIterable, Codable, Sendable {
    case deterministic, apple, qwen

    var title: String {
        switch self {
        case .deterministic:
            return "Deterministic"
        case .apple:
            return "Apple Intelligence"
        case .qwen:
            return "Qwen Local"
        }
    }

    var shortTitle: String {
        switch self {
        case .deterministic:
            return "Deterministic"
        case .apple:
            return "Apple"
        case .qwen:
            return "Qwen"
        }
    }
}

struct PostProcessingContext {
    let locale: Locale
    let conservativeMode: Bool
}

struct PostProcessingResult {
    let text: String
    let selectedBackend: PostProcessingBackend
    let effectiveBackend: PostProcessingBackend
    let warning: String?
}

protocol PostProcessor: AnyObject {
    func process(raw: String, backend: PostProcessingBackend, context: PostProcessingContext) async -> PostProcessingResult
    func prepare(backend: PostProcessingBackend, context: PostProcessingContext) async
}

extension PostProcessor {
    func prepare(backend: PostProcessingBackend, context: PostProcessingContext) async {
        _ = backend
        _ = context
    }
}
