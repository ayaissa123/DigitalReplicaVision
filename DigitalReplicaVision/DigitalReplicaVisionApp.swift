import SwiftUI

@main
struct DigitalReplicaVisionApp: App {
    @StateObject private var appState = AppState()
    #if DEBUG
    @State private var previewLaunched = false
    #endif

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environmentObject(appState)
                #if DEBUG
                .modifier(ScenarioPreviewLauncher(appState:appState, launched:$previewLaunched))
                #endif
        }

        ImmersiveSpace(id: "PersonaSpace") {
            ImmersiveExperienceView()
                .environmentObject(appState)
        }
        .immersionStyle(selection: .constant(.full), in: .full)
    }
}

#if DEBUG
/// Opt-in visual preview. No imports, survey responses or completion flags are created.
private struct ScenarioPreviewLauncher: ViewModifier {
    @ObservedObject var appState: AppState
    @Binding var launched: Bool
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissWindow) private var dismissWindow

    func body(content: Content) -> some View {
        content.task {
            guard !launched else { return }
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of:"--preview-scenario"), index+1 < arguments.count else { return }
            let scenarios: [String:ScenarioType] = ["grocery":.groceryShopping,"media":.consumingMedia,"advertising":.targetedAdvertising]
            guard let scenario = scenarios[arguments[index+1]] else { return }
            launched = true
            appState.selectedScenario = scenario
            appState.persona = PersonaProfile(categories:[])
            let result = await openImmersiveSpace(id:"PersonaSpace")
            if case .opened = result { dismissWindow(id:"main") }
        }
    }
}
#endif
