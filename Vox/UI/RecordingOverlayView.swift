import AppKit
import Combine
import SwiftUI

@MainActor
final class RecordingOverlayController {
    private let panel: RecordingOverlayPanel
    private let hostingController: NSHostingController<RecordingOverlayContainerView>
    private var subscriptions = Set<AnyCancellable>()

    init(coordinator: DictationCoordinator) {
        let rootView = RecordingOverlayContainerView(coordinator: coordinator)
        hostingController = NSHostingController(rootView: rootView)
        panel = RecordingOverlayPanel(
            contentRect: NSRect(x: 0, y: 0, width: 170, height: 44),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.contentViewController = hostingController
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.level = .statusBar
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.centerOnActiveScreen()
            }
            .store(in: &subscriptions)

        coordinator.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.centerOnActiveScreen()
            }
            .store(in: &subscriptions)

        centerOnActiveScreen()
    }

    private func centerOnActiveScreen() {
        guard let screen = activeScreen() ?? NSScreen.main else { return }

        let frame = panel.frame
        let visibleFrame = screen.visibleFrame
        let origin = CGPoint(
            x: visibleFrame.midX - (frame.width / 2),
            y: visibleFrame.minY + 18
        )

        panel.setFrameOrigin(origin)
        panel.orderFrontRegardless()
    }

    private func activeScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
    }
}

private final class RecordingOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct RecordingOverlayContainerView: View {
    @ObservedObject var coordinator: DictationCoordinator

    var body: some View {
        ZStack {
            Color.clear
            RecordingOverlayPillView(coordinator: coordinator)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
    }
}

private struct RecordingOverlayPillView: View {
    @ObservedObject var coordinator: DictationCoordinator
    @State private var isHovered = false

    private var isRecording: Bool {
        coordinator.state == .recording
    }

    private var isActiveSession: Bool {
        coordinator.state != .idle
    }

    private var showsIndicator: Bool {
        isHovered || isActiveSession
    }

    private var pillSize: CGSize {
        if isRecording {
            return CGSize(width: 123, height: 20)
        }

        if showsIndicator {
            return CGSize(width: 104, height: 16)
        }

        return CGSize(width: 87, height: 15)
    }

    var body: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.72),
                            Color(red: 0.07, green: 0.07, blue: 0.08).opacity(0.62)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            Capsule(style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(showsIndicator ? 0.16 : 0.08),
                            DashboardPalette.accent.opacity(isActiveSession ? 0.30 : 0.10)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )

            Group {
                if isRecording {
                    RecordingWaveformView(samples: coordinator.overlayLevelSamples)
                } else if showsIndicator {
                    RecordingDotStripView(isAnimated: isActiveSession)
                }
            }
            .padding(.horizontal, isRecording ? 12 : 10)
            .padding(.vertical, isRecording ? 3 : 2)
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
        }
        .frame(width: pillSize.width, height: pillSize.height)
        .shadow(color: .black.opacity(0.26), radius: 16, y: 10)
        .contentShape(Capsule(style: .continuous))
        .onHover { hovered in
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                isHovered = hovered
            }
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: isRecording)
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: showsIndicator)
    }
}

private struct RecordingDotStripView: View {
    let isAnimated: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: isAnimated ? 0.12 : 0.6)) { context in
            let phase = Int(context.date.timeIntervalSinceReferenceDate * 10)

            HStack(spacing: 3) {
                ForEach(0..<10, id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(dotColor(for: index, phase: phase))
                        .frame(width: 4, height: 2)
                }
            }
        }
    }

    private func dotColor(for index: Int, phase: Int) -> Color {
        guard isAnimated else {
            return Color.white.opacity(0.46)
        }

        let activeIndex = phase % 10
        let distance = min(abs(activeIndex - index), 10 - abs(activeIndex - index))

        switch distance {
        case 0:
            return DashboardPalette.accent
        case 1:
            return DashboardPalette.accent.opacity(0.72)
        default:
            return Color.white.opacity(0.34)
        }
    }
}

private struct RecordingWaveformView: View {
    let samples: [Double]

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(samples.enumerated()), id: \.offset) { index, sample in
                Capsule(style: .continuous)
                    .fill(index.isMultiple(of: 3) ? DashboardPalette.accentSoft : DashboardPalette.accent)
                    .frame(width: 3, height: barHeight(for: sample))
            }
        }
    }

    private func barHeight(for sample: Double) -> CGFloat {
        let clamped = min(max(sample, 0.08), 1)
        return CGFloat(3 + (clamped * 7))
    }
}
