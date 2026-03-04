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
