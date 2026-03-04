import AVFoundation
import Foundation
import OSLog

final class AudioRecorderService: NSObject, Recorder {
    private let logger = Logger(subsystem: "Vox", category: "Recorder")

    private var audioRecorder: AVAudioRecorder?
    private var currentRecordingURL: URL?

    func start(microphoneID: String?) {
        _ = microphoneID

        do {
            let recordingsDirectory = FileManager.default.temporaryDirectory
                .appendingPathComponent("vox-recordings", isDirectory: true)
            try FileManager.default.createDirectory(
                at: recordingsDirectory,
                withIntermediateDirectories: true
            )

            let fileURL = recordingsDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension("m4a")

            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
            recorder.prepareToRecord()
            recorder.record()

            audioRecorder = recorder
            currentRecordingURL = fileURL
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

        audioRecorder = nil
        currentRecordingURL = nil

        guard FileManager.default.fileExists(atPath: recordingURL.path) else {
            throw RecorderError.missingRecordingFile
        }

        logger.info("Recording stopped: \(recordingURL.path)")
        return recordingURL
    }
}

enum RecorderError: Error {
    case notRecording
    case missingRecordingFile
}
