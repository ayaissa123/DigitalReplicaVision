import SwiftUI

@main
struct DigitalReplicaVisionApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
        }

        ImmersiveSpace(id: "PersonaSpace") {
            ImmersiveExperienceView()
                .environmentObject(appState)
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
    }
}
