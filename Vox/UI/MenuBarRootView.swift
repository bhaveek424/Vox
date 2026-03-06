import AppKit
import SwiftUI

struct MenuBarRootView: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var appModel: VoxAppModel

    private var selectedBackendBinding: Binding<PostProcessingBackend> {
        Binding(
            get: { appModel.postProcessingSettings.selectedBackend },
            set: { appModel.postProcessingSettings.selectedBackend = $0 }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    appModel.coordinator.state.title,
                    systemImage: appModel.coordinator.state.systemImage
                )
                .font(.headline)

                Spacer()

                if appModel.permissionGate.isReadyForDictation {
                    Text("Ready")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Text("Blocked")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                permissionRow(
                    title: "Microphone",
                    state: appModel.permissionGate.microphone,
                    requestAction: appModel.requestMicrophoneAccess,
                    settingsAction: appModel.permissionGate.openMicrophoneSettings
                )

                permissionRow(
                    title: "Accessibility",
                    state: appModel.permissionGate.accessibility,
                    requestAction: appModel.requestAccessibilityAccess,
                    settingsAction: appModel.permissionGate.openAccessibilitySettings
                )
            }

            Divider()

            modelStatusView

            Divider()

            postProcessingView

            Divider()

            Text("Hotkey: Hold Right Option to dictate")
                .font(.caption)

            Button("Open Dashboard") {
                openWindow(id: DashboardRootView.windowID)
            }

            if !appModel.coordinator.lastProcessedText.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Last output")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(appModel.coordinator.lastProcessedText)
                        .font(.caption)
                        .lineLimit(3)
                }
            }

            if let lastError = appModel.coordinator.lastError {
                Text(lastError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }

            if let timings = appModel.coordinator.lastTimings {
                Text(
                    String(
                        format: "Total %.2fs | Tr %.2fs | Pr %.2fs | Ps %.2fs",
                        timings.totalSeconds,
                        timings.transcriptionSeconds,
                        timings.processingSeconds,
                        timings.pasteSeconds
                    )
                )
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            HStack {
                Button("Refresh") {
                    appModel.refreshPermissionsAndCoordinator()
                }

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    @ViewBuilder
    private var postProcessingView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Post-processing")
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Backend", selection: selectedBackendBinding) {
                Text(PostProcessingBackend.deterministic.title)
                    .tag(PostProcessingBackend.deterministic)
                Text(PostProcessingBackend.apple.title)
                    .tag(PostProcessingBackend.apple)
            }
            .pickerStyle(.menu)

            HStack {
                Text("Selected")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(appModel.postProcessingSettings.selectedBackend.shortTitle)
                    .font(.caption2.weight(.semibold))
            }

            if let result = appModel.coordinator.lastPostProcessingResult {
                HStack {
                    Text("Effective")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(result.effectiveBackend.shortTitle)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(result.effectiveBackend == result.selectedBackend ? .green : .orange)
                }

                if let warning = result.warning {
                    Text(warning)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("Qwen Local arrives in the next phase. This build supports deterministic and Apple selection.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var modelStatusView: some View {
        let state = appModel.modelManager.state

        HStack {
            switch state {
            case .notDownloaded:
                Image(systemName: "arrow.down.circle")
                    .foregroundStyle(.secondary)
                Text("Parakeet model not loaded")
                    .font(.caption)
                    .foregroundStyle(.secondary)

            case let .downloading(progress):
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(maxWidth: 120)
                Text(state.statusText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

            case .ready:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Parakeet ready")
                    .font(.caption)
                    .foregroundStyle(.green)

            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(state.statusText)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(1)
                Button("Retry") {
                    appModel.modelManager.retryLoading()
                }
                .font(.caption2)
            }

            Spacer()
        }

        if !state.isReady, state != .notDownloaded {
            if case .failed = state {} else {
                Text("Using Apple Speech fallback")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func permissionRow(
        title: String,
        state: PermissionState,
        requestAction: @escaping () -> Void,
        settingsAction: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(title)
                .font(.caption)
            Spacer()
            Text(state.rawValue.capitalized)
                .font(.caption2)
                .foregroundStyle(stateColor(state))

            if state != .granted {
                if state == .denied {
                    Button("Open Settings", action: settingsAction)
                        .font(.caption2)
                } else {
                    Button("Grant", action: requestAction)
                        .font(.caption2)
                }
            }
        }
    }

    private func stateColor(_ state: PermissionState) -> Color {
        switch state {
        case .granted:
            return .green
        case .denied:
            return .orange
        case .unknown:
            return .secondary
        }
    }
}
