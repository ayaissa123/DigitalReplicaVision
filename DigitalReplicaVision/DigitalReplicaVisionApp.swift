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
        // The participant sees their own hands, and uses them to push the cart.
        .upperLimbVisibility(.visible)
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
            // `--preview-profile "<category>"` shows raw model-style output (as
            // seen on device) through the Profile tab's clean-up.
            if let index = arguments.firstIndex(of:"--preview-profile"), index+1 < arguments.count {
                launched = true
                let medical = "• **1. Physical Conditons**\n• Lunges: Techniques, Benefits, and More - Verywell Fit\n• Quality Inn Lebanon Pool: Pictures & Reviews - Tripadvisor\n• Lower back pain\n• Iron deficiency - Healthdirect\n• 2. Mental Conditions**\n• PESTLE Analysis Example | 6 Real-World Companies + Free Guide\n• Stress and anxiety"
                let home = "• Unit 16 Level 3/15 Bidjigal Rd, Arncliffe NSW 2205"
                let location = "Location Categories:\n" + ProfileOutput.locationHeadings.enumerated().map { "**\($0.offset + 1). \($0.element)**\n\(home)" }.joined(separator: "\n") + "\n• Westfield Hurstville"
                appState.persona = PersonaProfile(categories: [
                    ProfileCategory(title: "Medical Conditions", content: medical),
                    ProfileCategory(title: "Location Categories", content: location),
                ])
                appState.hasGeneratedProfile = true
                appState.activeTab = .profile
                appState.selectedProfileCategory = appState.persona?.categories.first { $0.title == arguments[index+1] }
                return
            }
            // `--preview-tab home|upload|profile|experience|delete|pre-survey|post-survey`
            // opens that screen with the fake budget participant (for screenshots).
            if let index = arguments.firstIndex(of:"--preview-tab"), index+1 < arguments.count {
                launched = true
                appState.participantData = PreviewParticipant.budgetData
                appState.persona = PreviewParticipant.budgetProfile
                appState.hasGeneratedProfile = true
                switch arguments[index+1] {
                case "home": appState.activeTab = .home
                case "upload": appState.activeTab = .upload
                case "profile":
                    appState.activeTab = .profile
                    appState.selectedProfileCategory = appState.persona?.categories.first
                case "delete": appState.activeTab = .delete
                case "pre-survey": appState.activeTab = .scenarios
                case "post-survey":
                    appState.hasCompletedPreSurvey = true
                    appState.hasCompletedScenario = true
                    appState.activeTab = .scenarios
                default:
                    appState.hasCompletedPreSurvey = true
                    appState.activeTab = .scenarios
                }
                return
            }
            if arguments.contains("--preview-reading-comfort") {
                launched = true
                appState.persona = PreviewParticipant.budgetProfile
                appState.hasGeneratedProfile = true
                appState.hasCompletedPreSurvey = true
                appState.activeTab = .scenarios
                return
            }
            guard let index = arguments.firstIndex(of:"--preview-scenario"), index+1 < arguments.count else { return }
            guard arguments[index+1] == "grocery" else { return }
            launched = true
            appState.selectedScenario = .groceryShopping
            appState.persona = PersonaProfile(categories:[])
            // `--preview-participant budget` loads fake test data (debug builds only).
            if arguments.contains("--preview-participant") {
                appState.participantData = PreviewParticipant.budgetData
                appState.persona = PreviewParticipant.budgetProfile
            }
            // `--preview-flow` also marks the steps before the scenario as done,
            // so finishing or ending it returns to the post-survey.
            if arguments.contains("--preview-flow") {
                appState.hasGeneratedProfile = true
                appState.hasCompletedPreSurvey = true
                appState.activeTab = .scenarios
            }
            await StoreAssets.shared.preload()
            let result = await openImmersiveSpace(id:"PersonaSpace")
            if case .opened = result { dismissWindow(id:"main") }
        }
    }
}
/// Fake participant for simulator previews (test data only, debug builds only).
enum PreviewParticipant {
    static var budgetData: ParticipantData {
        var data = ParticipantData()
        data.googleSearches = ["aldi specials this week", "woolworths catalogue", "cheap dinner ideas for family",
                               "coles half price specials", "budget meal plan", "bulk rice price", "uts timetable"]
        data.mapsLocations = ["Aldi Arncliffe", "Aldi Arncliffe", "Coles Rockdale"]
        data.youtubeWatched = ["Watched cheap meals under $5"]
        data.facebookAdPreferences = ["Discount stores", "Coupons"]
        return data
    }
    static var budgetProfile: PersonaProfile {
        PersonaProfile(categories: [
            ProfileCategory(title: "Purchasing Behaviour", content: "**8. Shopping Habits and Behaviours in order of likelihood:**\n• Targeted Purchasers\n\n**9. Shopping Preferences in order of likelihood:**\n• Discounts\n• Bargains & Sales"),
            ProfileCategory(title: "Economic Categories", content: "**1. Economic categories**\n• Spending/Saving Habits: Price Conscious\n• Income Level: Low"),
        ])
    }
}
#endif
