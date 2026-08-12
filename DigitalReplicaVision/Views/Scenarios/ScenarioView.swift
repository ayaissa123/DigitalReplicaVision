//
//  ScenarioView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//

import SwiftUI
import RealityKit
import FoundationModels
import RealityKitContent

struct ScenariosMenuView: View {
    
    @EnvironmentObject var appState: AppState
    @Environment(\.openImmersiveSpace) var openImmersiveSpace
    
    var body: some View {
        NavigationStack {
            Group {
                if !appState.hasGeneratedProfile {
                    StatusMessage(title: "Generate your profile first", detail: "Go to the Profile tab and generate the digital replica first.")
                } else if !appState.hasCompletedPreSurvey {
                    PaperSurveyView(phase: .pre)
                        .environmentObject(appState)
                } else if appState.hasCompletedScenario && !appState.hasCompletedPostSurvey {
                    PaperSurveyView(phase: .post)
                        .environmentObject(appState)
                } else if !appState.hasCompletedScenario {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Choose a scenario")
                                    .font(.fieldDisplay(28))
                                    .foregroundStyle(.fieldInk)
                                Text("Select the experience you would like to explore.")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.fieldInkMuted)
                            }
                            .padding(.top, 20)

                            ForEach(ScenarioType.allCases) { scenario in
                                ScenarioCard(scenario: scenario) {
                                    Task {await launch(scenario)}
                                }
                            }
                        }
                        .padding(28)
                        .frame(maxWidth: 640)
                    }
                } else {
                    StatusMessage(title: "Session complete", detail: "Both surveys completed. Please proceed to Delete Data.")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .fieldBackground()
            .navigationTitle("Experience")
        }
    }
    
    private func launch(_ scenario: ScenarioType) async {
        appState.selectedScenario = scenario
        switch await openImmersiveSpace(id: "PersonaSpace") {
        case .opened:
            break
        case .userCancelled:
            break
        case .error:
            appState.errorMessage = "Couldn't open the immersive scenario. Make sure no other immersive space is open, then try again."
        @unknown default:
            appState.errorMessage = "Couldn't open the immersive scenario."
        }
    }
}

struct ScenarioCard: View {
    let scenario: ScenarioType
    let onLaunch: () -> Void
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: scenario.icon)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.fieldPlum)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(scenario.rawValue)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.fieldInk)
                Text(scenario.description)
                    .font(.system(size: 13))
                    .foregroundStyle(.fieldInkMuted)
            }
            Spacer()
            Button("Launch \u{2192}", action: onLaunch)
                .buttonStyle(.fieldLink)
        }
        .frame(maxWidth: 600)
        .fieldCard()
        .hoverEffect(.highlight)
    }
}

struct ImmersiveExperienceView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismissImmersiveSpace) var dismissImmersiveSpace
    @State private var currentStep = 0
    @State private var timer: Timer? = nil

    @State private var steps: [ScenarioStep] = []

    var body: some View {
        RealityView { content in
            // The digital replica itself — loaded once, not rebuilt every step.
            if let replica = try? await Entity(named: "robot", in: realityKitContentBundle) {
                replica.name = "DigitalReplica"
                replica.position = SIMD3(-0.35, 0, -1.8)
                content.add(replica)
            }

            // Companion panel showing the AI-generated reasoning for the current step.
            let panel = ModelEntity(
                mesh: .generateBox(width: 0.6, height: 0.4, depth: 0.01, cornerRadius: 0.02),
                materials: [SimpleMaterial(color: .init(red: 0.294, green: 0.227, blue: 0.471, alpha: 0.92), isMetallic: false)]
            )
            panel.name = "StepPanel"
            panel.position = SIMD3(0.55, 1.4, -1.6)
            content.add(panel)
        } update: { content in
            guard let panel = content.entities.first(where: { $0.name == "StepPanel" }) else { return }
            panel.children.removeAll()
            guard currentStep < steps.count else { return }
            let step = steps[currentStep]
            let textEntity = ModelEntity()
            let textMesh = MeshResource.generateText(
                "\(step.title)\n\(step.reasoning)",
                extrusionDepth: 0.001,
                font: .systemFont(ofSize: 0.025),
                containerFrame: .init(origin: .zero, size: .init(width: 0.55, height: 0.35)),
                alignment: .left,
                lineBreakMode: .byWordWrapping
            )
            textEntity.model = ModelComponent(mesh: textMesh,
                materials: [SimpleMaterial(color: .init(red: 0.984, green: 0.976, blue: 0.957, alpha: 1.0), isMetallic: false)])
            textEntity.position = SIMD3(-0.27, -0.17, 0.02)
            panel.addChild(textEntity)
        }
        .onAppear {
                    Task {
                        guard let scenario = appState.selectedScenario,
                              let profile = appState.persona else { return }
                        steps = await ScenarioStep.generate(for: scenario, profile: profile)
                        startTimer()
                    }
                }
                .onDisappear { timer?.invalidate() }
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { _ in
            Task { @MainActor in
                if currentStep + 1 < steps.count {
                    currentStep += 1
                } else {
                    timer?.invalidate()
                    appState.hasCompletedScenario = true
                    await dismissImmersiveSpace()
                }
            }
        }
    }
}

struct ScenarioStep {
    let title: String
    let reasoning: String

    static func generate(for scenario: ScenarioType, profile: PersonaProfile) async -> [ScenarioStep] {
        let session = LanguageModelSession()
        let categories = profile.categories.map { "\($0.title): \($0.content)" }.joined(separator: "\n\n")

        let prompts: [(title: String, prompt: String)]

        switch scenario {

        case .groceryShopping:
            prompts = [
                ("Selecting Grocery Items",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain what grocery products this person is being algorithmically steered toward and why. Be specific to their actual data. No disclaimers."),
                ("Brand Preferences",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain which brands and price points this person is predicted to prefer and why. Be specific to their actual data. No disclaimers."),
                ("Shopping Behaviour",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, describe this person's predicted shopping behaviour type and what data signals revealed it. No disclaimers."),
                ("Location Patterns",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, describe the shopping locations this person frequents based on their maps and location data. No disclaimers."),
                ("Economic Filtering",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain how this person's inferred economic category is limiting or shaping what products they are shown. No disclaimers.")
            ]

        case .consumingMedia:
            prompts = [
                ("Curating Your Feed",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, describe what kind of media content this person is being algorithmically served and why. Be specific to their actual data. No disclaimers."),
                ("Political Content",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain what political content this person is being targeted with based on their inferred political affiliation. No disclaimers."),
                ("Personality-Driven Recommendations",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain how this person's personality profile shapes the media they are recommended. Reference their specific personality traits. No disclaimers."),
                ("Filter Bubble Effect",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, describe the filter bubble this person is trapped in based on their data. What perspectives are they not seeing? No disclaimers."),
                ("Engagement Prediction",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, predict how long and how often this person engages with media platforms based on their data patterns. No disclaimers.")
            ]

        case .targetedAdvertising:
            prompts = [
                ("Health-Based Targeting",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain what health-related advertisements this person is being served based on their inferred medical conditions. Be specific. No disclaimers."),
                ("Economic Targeting",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain what financial advertisements this person is being targeted with based on their economic category and credit risk. No disclaimers."),
                ("Political Micro-Targeting",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain how this person's political affiliation is being used to serve them targeted political advertising. No disclaimers."),
                ("Ethnic & Cultural Targeting",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, explain how this person's inferred ethnic background is being used for targeted advertising without their explicit consent. No disclaimers."),
                ("Behavioural Profile Value",
                 "Based on this person's digital profile:\n\(categories)\n\nIn 2 sentences, describe the commercial value of this person's behavioural data and how widely it has likely been shared. No disclaimers.")
            ]
        }

        var steps: [ScenarioStep] = []
        for item in prompts {
            do {
                let response = try await session.respond(to: item.prompt)
                steps.append(ScenarioStep(title: item.title, reasoning: response.content))
            } catch {
                steps.append(ScenarioStep(title: item.title, reasoning: "Generating insight..."))
            }
        }
        return steps
    }
}
