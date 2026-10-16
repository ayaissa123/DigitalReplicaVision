//
//  ProfileView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//
//  The 11-category AI profile, laid out like the original privacy-persona
//  frontend: a numbered category list on the left, a clean white detail panel
//  on the right. Woolworths green (#008248) is the only accent.
//

import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var appState: AppState

    // MARK: Palette
    private let green    = Color(red: 0.0,   green: 0.51,  blue: 0.28)   // #008248
    private let charcoal = Color(red: 0.102, green: 0.102, blue: 0.102)  // #1A1A1A
    private let bodyGrey = Color(red: 0.176, green: 0.176, blue: 0.176)  // #2D2D2D

    var body: some View {
        NavigationSplitView {
            sidebar
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
                .overlay(alignment: .trailing) {
                    Rectangle().fill(Color.black.opacity(0.12)).frame(width: 1)
                }
                .navigationTitle("Digital Replica")
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
        }
        // The participant's chosen reading size (or the system's, if larger).
        .modifier(ReadingSizeModifier())
    }

    // MARK: - Sidebar

    @ViewBuilder
    private var sidebar: some View {
        if appState.isLoading {
            VStack(spacing: 14) {
                Spacer()
                ProgressView()
                    .tint(green)
                Text(appState.loadingMessage.isEmpty ? "Generating…" : appState.loadingMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Spacer()
            }
            .padding(20)
            .frame(maxWidth: .infinity)

        } else if let profile = appState.persona {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(profile.categories.enumerated()), id: \.element.id) { index, category in
                        categoryRow(number: index + 1, category: category)
                    }
                }
            }

        } else {
            generatePrompt
        }
    }

    private func categoryRow(number: Int, category: ProfileCategory) -> some View {
        let isSelected = appState.selectedProfileCategory?.id == category.id
        return Button {
            appState.selectedProfileCategory = category
        } label: {
            HStack(spacing: 12) {
                Text("\(number)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isSelected ? green : Color.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(isSelected ? Color.white : green))

                Text(category.title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(isSelected ? Color.white : charcoal)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? green : Color.white)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var generatePrompt: some View {
        let canGenerate = appState.hasUploadedData
        return VStack(spacing: 12) {
            Spacer()
            Button {
                Task { await generate() }
            } label: {
                Text("Generate Digital Replica")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 13)
                    .frame(maxWidth: .infinity)
                    .background(green.opacity(canGenerate ? 1 : 0.35), in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .disabled(!canGenerate)

            Text(canGenerate
                 ? "This will take 2–4 minutes"
                 : "Upload data first to generate the profile")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if appState.isLoading {
            centeredMessage("Generating your digital replica…")
        } else if let category = appState.selectedProfileCategory {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(category.title)
                        .font(.title2.bold())
                        .foregroundStyle(charcoal)

                    Rectangle()
                        .fill(green)
                        .frame(height: 1)

                    Text(.init(ProfileOutput.display(category.content, category: category.title)))
                        .font(.body)
                        .lineSpacing(8)
                        .foregroundStyle(bodyGrey)
                        .textSelection(.enabled)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(32)
            }
        } else {
            centeredMessage("Select a category")
        }
    }

    private func centeredMessage(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    // MARK: - Generation

    private func generate() async {
        let revision = appState.dataRevision
        appState.isLoading = true
        defer { if appState.dataRevision == revision { appState.isLoading = false; appState.loadingMessage = "" } }
        do {
            let profile = try await PersonaEngine.generatePersona(
                from: appState.participantData,
                progress: { msg in if appState.dataRevision == revision { appState.loadingMessage = msg } },
                isCurrent: { appState.dataRevision == revision }
            )
            guard appState.dataRevision == revision else { return }
            appState.persona = profile
            appState.hasGeneratedProfile = true
            appState.selectedProfileCategory = appState.persona?.categories.first
        } catch {
            if appState.dataRevision == revision { appState.errorMessage = error.localizedDescription }
        }
    }
}
