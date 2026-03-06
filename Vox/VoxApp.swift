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

        MenuBarExtra("Vox", systemImage: appModel.coordinator.state.systemImage) {
            MenuBarRootView(appModel: appModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            Text("Vox runs from the dock and menu bar.")
                .padding()
                .frame(width: 280)
        }
    }
}
