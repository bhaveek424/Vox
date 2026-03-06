import SwiftUI

enum DashboardPalette {
    static let backgroundTop = Color(red: 0.23, green: 0.18, blue: 0.14)
    static let backgroundBottom = Color(red: 0.08, green: 0.08, blue: 0.09)
    static let sidebar = Color(red: 0.10, green: 0.10, blue: 0.11).opacity(0.95)
    static let panel = Color(red: 0.16, green: 0.16, blue: 0.18).opacity(0.82)
    static let panelStrong = Color(red: 0.21, green: 0.21, blue: 0.23).opacity(0.92)
    static let panelBorder = Color(red: 0.34, green: 0.32, blue: 0.28).opacity(0.72)
    static let accent = Color(red: 0.96, green: 0.88, blue: 0.13)
    static let accentSoft = Color(red: 0.71, green: 0.62, blue: 0.18)
    static let textPrimary = Color(red: 0.96, green: 0.95, blue: 0.91)
    static let textMuted = Color(red: 0.67, green: 0.65, blue: 0.60)
    static let success = Color(red: 0.73, green: 0.80, blue: 0.34)
    static let warning = Color(red: 0.92, green: 0.71, blue: 0.20)
    static let danger = Color(red: 0.90, green: 0.35, blue: 0.28)
    static let detailBackground = Color(red: 0.14, green: 0.14, blue: 0.15)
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
                .fill(Color(red: 0.82, green: 0.61, blue: 0.25).opacity(0.18))
                .frame(width: 720, height: 720)
                .blur(radius: 150)
                .offset(x: -280, y: -260)

            Circle()
                .fill(DashboardPalette.accent.opacity(0.12))
                .frame(width: 480, height: 480)
                .blur(radius: 120)
                .offset(x: 340, y: 260)

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.03), Color.clear, Color.black.opacity(0.22)],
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
