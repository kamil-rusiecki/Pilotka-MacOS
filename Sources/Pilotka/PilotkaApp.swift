import SwiftUI

@main
struct PilotkaApp: App {
    @StateObject private var tv = WebOSClient()

    var body: some Scene {
        MenuBarExtra {
            RemoteView(inMenuBar: true)
                .environmentObject(tv)
        } label: {
            Image(nsImage: MenuBarIcon.image)
        }
        .menuBarExtraStyle(.window)

        Window("Pilotka", id: "remote") {
            RemoteView(inMenuBar: false)
                .environmentObject(tv)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)  // okno tylko na żądanie, start w pasku menu
    }
}
