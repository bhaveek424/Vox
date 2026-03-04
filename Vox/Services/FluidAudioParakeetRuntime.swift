import AVFoundation
import FluidAudio
import Foundation
import OSLog

final class FluidAudioParakeetRuntime: ParakeetRuntime {
    private let logger = Logger(subsystem: "Vox", category: "ParakeetRuntime")

    private var asrManager: AsrManager?

    func initialize(models: AsrModels) async throws {
        let manager = AsrManager(config: .default)
        try await manager.initialize(models: models)
        asrManager = manager
        logger.info("Parakeet runtime initialized")
    }

    func transcribe(audioURL: URL) async throws -> String {
        guard let asrManager else {
            throw ParakeetRuntimeError.notInitialized
        }

        let result = try await asrManager.transcribe(audioURL)
        let text = result.text
        logger.info("Parakeet transcription completed (\(text.count) chars)")
        return text
    }

    func cleanup() {
        asrManager?.cleanup()
        asrManager = nil
        logger.info("Parakeet runtime cleaned up")
    }

    deinit {
        asrManager?.cleanup()
    }
}

enum ParakeetRuntimeError: LocalizedError {
    case notInitialized

    var errorDescription: String? {
        switch self {
        case .notInitialized:
            return "Parakeet runtime not initialized. Model may still be downloading."
        }
    }
}
