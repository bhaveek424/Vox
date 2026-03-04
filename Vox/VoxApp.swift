import SwiftUI

@main
struct VoxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appModel = VoxAppModel()

    init() {}

    var body: some Scene {
        MenuBarExtra("Vox", systemImage: appModel.coordinator.state.systemImage) {
            MenuBarRootView(appModel: appModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            Text("Vox runs from the menu bar.")
                .padding()
                .frame(width: 280)
        }
    }
}
