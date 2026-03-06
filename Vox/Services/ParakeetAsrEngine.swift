import Foundation
import OSLog
import Speech

protocol ParakeetRuntime: AnyObject {
    func transcribe(audioURL: URL) async throws -> String
}

final class ParakeetAsrEngine: AsrEngine {
    private let logger = Logger(subsystem: "Vox", category: "ASR")

    private var runtime: ParakeetRuntime?
    private let fallbackEngine: AsrEngine

    init(runtime: ParakeetRuntime? = nil, fallbackEngine: AsrEngine = OnDeviceSpeechAsrEngine()) {
        self.runtime = runtime
        self.fallbackEngine = fallbackEngine
    }

    func updateRuntime(_ runtime: ParakeetRuntime?) {
        self.runtime = runtime
        if runtime != nil {
            logger.info("Parakeet runtime connected")
        }
    }

    func transcribe(audioURL: URL) async throws -> String {
        if let runtime {
            return try await runtime.transcribe(audioURL: audioURL)
        }

        logger.notice("Parakeet runtime unavailable. Falling back to on-device Speech framework.")
        return try await fallbackEngine.transcribe(audioURL: audioURL)
    }
}

final class OnDeviceSpeechAsrEngine: AsrEngine {
    private let locale: Locale

    init(locale: Locale = Locale(identifier: "en-US")) {
        self.locale = locale
    }

    func transcribe(audioURL: URL) async throws -> String {
        try await ensureSpeechPermission()

        guard let recognizer = SFSpeechRecognizer(locale: locale) else {
            throw AsrError.recognizerUnavailable
        }

        guard recognizer.supportsOnDeviceRecognition else {
            throw AsrError.onDeviceRecognitionUnsupported
        }

        let request = SFSpeechURLRecognitionRequest(url: audioURL)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false

        return try await withCheckedThrowingContinuation { continuation in
            var didFinish = false
            var task: SFSpeechRecognitionTask?

            task = recognizer.recognitionTask(with: request) { result, error in
                if didFinish { return }

                if let error {
                    didFinish = true
                    task?.cancel()
                    continuation.resume(throwing: error)
                    return
                }

                guard let result, result.isFinal else {
                    return
                }

                didFinish = true
                task?.cancel()
                continuation.resume(returning: result.bestTranscription.formattedString)
            }
        }
    }

    private func ensureSpeechPermission() async throws {
        let current = SFSpeechRecognizer.authorizationStatus()

        switch current {
        case .authorized:
            return
        case .denied, .restricted:
            throw AsrError.speechPermissionDenied
        case .notDetermined:
            let status = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { authorizationStatus in
                    continuation.resume(returning: authorizationStatus)
                }
            }

            if status != .authorized {
                throw AsrError.speechPermissionDenied
            }
        @unknown default:
            throw AsrError.speechPermissionDenied
        }
    }
}

enum AsrError: Error {
    case speechPermissionDenied
    case recognizerUnavailable
    case onDeviceRecognitionUnsupported
}


