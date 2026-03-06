import SwiftUI

enum DashboardPalette {
    static let backgroundTop = Color(red: 0.20, green: 0.18, blue: 0.16)
    static let backgroundBottom = Color(red: 0.11, green: 0.11, blue: 0.12)
    static let sidebar = Color(red: 0.09, green: 0.10, blue: 0.12).opacity(0.92)
    static let panel = Color.white.opacity(0.05)
    static let panelStrong = Color.white.opacity(0.08)
    static let panelBorder = Color.white.opacity(0.12)
    static let accent = Color(red: 0.06, green: 0.79, blue: 0.92)
    static let accentSoft = Color(red: 0.55, green: 0.86, blue: 0.90)
    static let textPrimary = Color.white.opacity(0.94)
    static let textMuted = Color.white.opacity(0.58)
    static let success = Color(red: 0.25, green: 0.86, blue: 0.60)
    static let warning = Color(red: 1.00, green: 0.69, blue: 0.28)
    static let danger = Color(red: 1.00, green: 0.36, blue: 0.36)
}

struct DashboardBackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [DashboardPalette.backgroundTop, DashboardPalette.backgroundBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(DashboardPalette.accent.opacity(0.16))
                .frame(width: 620, height: 620)
                .blur(radius: 120)
                .offset(x: 280, y: -220)

            Circle()
                .fill(Color.white.opacity(0.06))
                .frame(width: 520, height: 520)
                .blur(radius: 160)
                .offset(x: -360, y: 280)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.05), Color.clear, Color.black.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .blendMode(.softLight)
        }
        .ignoresSafeArea()
    }
}

struct DashboardPanelModifier: ViewModifier {
    var fill: Color = DashboardPalette.panel
    var stroke: Color = DashboardPalette.panelBorder
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
    }
}

extension View {
    func dashboardPanel(
        fill: Color = DashboardPalette.panel,
        stroke: Color = DashboardPalette.panelBorder,
        cornerRadius: CGFloat = 24
    ) -> some View {
        modifier(
            DashboardPanelModifier(
                fill: fill,
                stroke: stroke,
                cornerRadius: cornerRadius
            )
        )
    }
}
