import AppKit
import AVFoundation
import ApplicationServices
import Foundation
import Combine

enum PermissionState: String {
    case granted
    case denied
    case unknown
}

@MainActor
final class PermissionGate: ObservableObject {
    @Published private(set) var microphone: PermissionState = .unknown
    @Published private(set) var accessibility: PermissionState = .unknown

    var isReadyForDictation: Bool {
        microphone == .granted && accessibility == .granted
    }

    func refresh() {
        microphone = microphoneStatus()
        accessibility = accessibilityStatus()
    }

    func requestMicrophoneAccess() async {
        let current = AVCaptureDevice.authorizationStatus(for: .audio)

        switch current {
        case .notDetermined:
            // First time — this should trigger the system dialog
            _ = await AVCaptureDevice.requestAccess(for: .audio)
        case .denied, .restricted:
            // Already denied — system won't show dialog again.
            // Open settings so the user can add the app manually.
            openMicrophoneSettings()
        case .authorized:
            break
        @unknown default:
            openMicrophoneSettings()
        }

        refresh()
    }

    func requestAccessibilityPrompt() {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refresh()
    }

    func openMicrophoneSettings() {
        openSystemSettings(urlString: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
    }

    func openAccessibilitySettings() {
        openSystemSettings(urlString: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private func microphoneStatus() -> PermissionState {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return .granted
        case .notDetermined:
            return .unknown
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    private func accessibilityStatus() -> PermissionState {
        AXIsProcessTrusted() ? .granted : .denied
    }

    private func openSystemSettings(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}
