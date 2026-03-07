import SwiftUI

@main
struct VoxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appModel = VoxAppModel()

    init() {}

    var body: some Scene {
        Window("Dashboard", id: DashboardRootView.windowID) {
            DashboardRootView(appModel: appModel)
        }
        .defaultSize(width: 1180, height: 760)

        MenuBarExtra {
            MenuBarRootView(appModel: appModel)
        } label: {
            MenuBarVLabel(isActive: appModel.coordinator.state != .idle)
        }
        .menuBarExtraStyle(.window)

        Settings {
            Text("Vox runs from the dock and menu bar.")
                .padding()
                .frame(width: 280)
        }
    }
}

private struct MenuBarVLabel: View {
    let isActive: Bool

    var body: some View {
        Text("V")
            .font(.system(size: 15, weight: .light, design: .serif))
            .foregroundStyle(isActive ? DashboardPalette.accent : Color.primary)
            .frame(width: 14, height: 14)
            .accessibilityLabel("Vox")
    }
}
