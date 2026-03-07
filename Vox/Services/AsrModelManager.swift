import Combine
import FluidAudio
import Foundation
import OSLog

enum AsrModelState: Equatable {
    case notDownloaded
    case downloading(progress: Double)
    case ready
    case failed(String)

    static func == (lhs: AsrModelState, rhs: AsrModelState) -> Bool {
        switch (lhs, rhs) {
        case (.notDownloaded, .notDownloaded),
             (.ready, .ready):
            return true
        case let (.downloading(a), .downloading(b)):
            return a == b
        case let (.failed(a), .failed(b)):
            return a == b
        default:
            return false
        }
    }

    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    var statusText: String {
        switch self {
        case .notDownloaded:
            return "Fast model not downloaded"
        case let .downloading(progress):
            return "Downloading fast model… \(Int(progress * 100))%"
        case .ready:
            return "Fast model ready"
        case let .failed(message):
            return "Fast model error: \(message)"
        }
    }
}

@MainActor
final class AsrModelManager: ObservableObject {
    @Published private(set) var state: AsrModelState = .notDownloaded

    private let logger = Logger(subsystem: "Vox", category: "ModelManager")
    private let parakeetRuntime = FluidAudioParakeetRuntime()
    private var loadTask: Task<Void, Never>?

    var runtime: ParakeetRuntime? {
        state.isReady ? parakeetRuntime : nil
    }

    func loadModelsIfNeeded() {
        guard state == .notDownloaded else { return }
        loadTask = Task { [weak self] in
            await self?.loadModels()
        }
    }

    func retryLoading() {
        if case .failed = state {
            state = .notDownloaded
            loadModelsIfNeeded()
        }
    }

    private func loadModels() async {
        state = .downloading(progress: 0.0)
        logger.info("Starting Parakeet model download…")

        do {
            state = .downloading(progress: 0.5)
            let models = try await AsrModels.downloadAndLoad(version: .v3)

            if Task.isCancelled { return }

            state = .downloading(progress: 0.9)
            try await parakeetRuntime.initialize(models: models)

            state = .ready
            logger.info("Parakeet models loaded successfully")
        } catch {
            let message = error.localizedDescription
            state = .failed(message)
            logger.error("Failed to load Parakeet models: \(message)")
        }
    }

    func cleanup() {
        loadTask?.cancel()
        loadTask = nil
        parakeetRuntime.cleanup()
        state = .notDownloaded
    }
}
