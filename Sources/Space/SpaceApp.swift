import SwiftUI

@main
struct SpaceApp: App {
    @State private var model = SpaceModel()

    var body: some Scene {
        MenuBarExtra("Space", systemImage: "internaldrive") {
            SpacePopover(model: model)
                .frame(width: 520, height: 720)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
        }
    }
}
