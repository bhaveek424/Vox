import AVFoundation
import Foundation
import OSLog

final class AudioRecorderService: NSObject, Recorder {
    var onLevelUpdate: ((Float) -> Void)?

    private let logger = Logger(subsystem: "Vox", category: "Recorder")

    private var audioRecorder: AVAudioRecorder?
    private var currentRecordingURL: URL?
    private var meteringTimer: Timer?

    func start(microphoneID: String?) {
        _ = microphoneID

        do {
            let fileURL = try RecordingArchive.newRecordingURL()

            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
            recorder.isMeteringEnabled = true
            recorder.prepareToRecord()
            recorder.record()

            audioRecorder = recorder
            currentRecordingURL = fileURL
            startMetering()
            logger.info("Recording started: \(fileURL.path)")
        } catch {
            logger.error("Unable to start recording: \(String(describing: error))")
        }
    }

    func stop() async throws -> URL {
        guard let recorder = audioRecorder, let recordingURL = currentRecordingURL else {
            throw RecorderError.notRecording
        }

        recorder.stop()
        stopMetering()

        audioRecorder = nil
        currentRecordingURL = nil

        guard FileManager.default.fileExists(atPath: recordingURL.path) else {
            throw RecorderError.missingRecordingFile
        }

        logger.info("Recording stopped: \(recordingURL.path)")
        return recordingURL
    }

    private func startMetering() {
        stopMetering()

        meteringTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self, let recorder = self.audioRecorder else { return }
            recorder.updateMeters()
            self.onLevelUpdate?(self.normalizedLevel(from: recorder.averagePower(forChannel: 0)))
        }

        if let meteringTimer {
            RunLoop.main.add(meteringTimer, forMode: .common)
        }
    }

    private func stopMetering() {
        meteringTimer?.invalidate()
        meteringTimer = nil
        onLevelUpdate?(0)
    }

    private func normalizedLevel(from averagePower: Float) -> Float {
        let floor: Float = -55
        guard averagePower > floor else { return 0 }

        let normalized = (averagePower - floor) / abs(floor)
        return min(max(powf(normalized, 1.6), 0), 1)
    }
}

enum RecorderError: Error {
    case notRecording
    case missingRecordingFile
}
