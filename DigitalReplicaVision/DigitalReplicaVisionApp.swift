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
/// Opt-in visual preview. No imports or survey responses are created; completion
/// flags are only set with `--preview-flow`.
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
            guard arguments[index+1] == "grocery" else { return }
            launched = true
            appState.selectedScenario = .groceryShopping
            appState.persona = PersonaProfile(categories:[])
            // `--preview-flow` also marks the steps before the scenario as done,
            // so finishing or ending it returns to the post-survey.
            if arguments.contains("--preview-flow") {
                appState.hasGeneratedProfile = true
                appState.hasCompletedPreSurvey = true
                appState.activeTab = .scenarios
            }
            let result = await openImmersiveSpace(id:"PersonaSpace")
            if case .opened = result { dismissWindow(id:"main") }
        }
    }
}
#endif
