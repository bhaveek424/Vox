import SwiftUI

struct DashboardRootView: View {
    static let windowID = "dashboard"

    @ObservedObject var appModel: VoxAppModel
    @State private var selectedTab: DashboardTab = .dashboard

    var body: some View {
        ZStack {
            DashboardBackgroundView()

            HStack(alignment: .top, spacing: 24) {
                sidebar

                Group {
                    switch selectedTab {
                    case .dashboard:
                        DashboardOverviewView(appModel: appModel) {
                            selectedTab = .transcriptions
                        }
                    case .transcriptions:
                        TranscriptionsDashboardView(appModel: appModel)
                    case .instructions, .dictionary:
                        placeholderView(
                            title: selectedTab.title,
                            message: "This surface has not been redesigned yet."
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .padding(18)
        }
        .preferredColorScheme(.dark)
        .frame(minWidth: 1320, minHeight: 840)
        .accessibilityIdentifier("dashboard.root")
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Vox")
                    .font(.system(size: 44, weight: .light, design: .serif))
                    .foregroundStyle(DashboardPalette.textPrimary)

                Text("Dictation dashboard")
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(DashboardPalette.textMuted)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)

            VStack(spacing: 10) {
                ForEach(DashboardTab.allCases) { tab in
                    sidebarTabButton(tab)
                }
            }

            Spacer(minLength: 20)

            remainingWordsCard

            Divider()
                .overlay(DashboardPalette.panelBorder)

            VStack(alignment: .leading, spacing: 14) {
                sidebarInfoRow("Settings", systemImage: "gearshape")
                sidebarInfoRow("Account", systemImage: "person.crop.circle")
                sidebarInfoRow("Help", systemImage: "questionmark.circle")
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .frame(width: 300)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .dashboardPanel(fill: DashboardPalette.sidebar, stroke: Color.white.opacity(0.09), cornerRadius: 28)
    }

    private func sidebarTabButton(_ tab: DashboardTab) -> some View {
        Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 12) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(width: 22)
                Text(tab.title)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                Spacer()
            }
            .foregroundStyle(selectedTab == tab ? Color.white : DashboardPalette.textPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(selectedTab == tab ? DashboardPalette.accent.opacity(0.86) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
    }

    private var remainingWordsCard: some View {
        let usedWords = DashboardStatsSummary(records: recentMonthlyRecords).totalWords
        let monthlyBudget = 1_000
        let remaining = max(0, monthlyBudget - usedWords)
        let progress = min(Double(usedWords) / Double(monthlyBudget), 1)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Remaining")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(DashboardPalette.textPrimary)
            Text("\(remaining) words left")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(DashboardPalette.textMuted)

            GeometryReader { proxy in
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(DashboardPalette.accent)
                            .frame(width: proxy.size.width * progress)
                    }
            }
            .frame(height: 12)
        }
        .padding(18)
        .dashboardPanel(fill: Color.white.opacity(0.03), stroke: Color.white.opacity(0.08), cornerRadius: 20)
        .padding(.horizontal, 12)
    }

    private func sidebarInfoRow(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(DashboardPalette.textMuted)
            Text(title)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(DashboardPalette.textPrimary)
        }
    }

    private func placeholderView(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .foregroundStyle(DashboardPalette.textPrimary)
            Text(message)
                .foregroundStyle(DashboardPalette.textMuted)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dashboardPanel(fill: Color.black.opacity(0.20), cornerRadius: 30)
    }

    private var recentMonthlyRecords: [TranscriptionRecord] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -29, to: Date()) ?? .distantPast
        return appModel.transcriptionHistoryStore.records.filter { $0.createdAt >= cutoff }
    }
}

private enum DashboardTab: String, CaseIterable, Identifiable {
    case dashboard
    case transcriptions
    case instructions
    case dictionary

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard:
            return "Dashboard"
        case .transcriptions:
            return "Transcripts"
        case .instructions:
            return "Instructions"
        case .dictionary:
            return "Dictionary"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard:
            return "house"
        case .transcriptions:
            return "clock.arrow.circlepath"
        case .instructions:
            return "wand.and.stars"
        case .dictionary:
            return "book"
        }
    }
}
