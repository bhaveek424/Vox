import AVFoundation
import FluidAudio
import Foundation
import OSLog

final class FluidAudioParakeetRuntime: ParakeetRuntime {
    private let logger = Logger(subsystem: "Vox", category: "ParakeetRuntime")

    private var asrManager: AsrManager?

    func initialize(models: AsrModels) async throws {
        asrManager = AsrManager(config: .default, models: models)
        logger.info("Parakeet runtime initialized")
    }

    func transcribe(audioURL: URL) async throws -> String {
        guard let asrManager else {
            throw ParakeetRuntimeError.notInitialized
        }

        var decoderState = TdtDecoderState.make(decoderLayers: await asrManager.decoderLayerCount)
        let result = try await asrManager.transcribe(audioURL, decoderState: &decoderState)
        let text = result.text
        logger.info("Parakeet transcription completed (\(text.count) chars)")
        return text
    }

    func cleanup() {
        let manager = asrManager
        asrManager = nil
        Task {
            await manager?.cleanup()
        }
        logger.info("Parakeet runtime cleaned up")
    }

    deinit {
        let manager = asrManager
        Task {
            await manager?.cleanup()
        }
    }
}

enum ParakeetRuntimeError: LocalizedError {
    case notInitialized

    var errorDescription: String? {
        switch self {
        case .notInitialized:
            return "Fast model not initialized. The model may still be downloading."
        }
    }
}
