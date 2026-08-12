//
//  ProfileView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//

import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var appState: AppState

    private var selectedCategoryBinding: Binding<ProfileCategory?> {
        Binding(
            get: { appState.selectedProfileCategory },
            set: { appState.selectedProfileCategory = $0 }
        )
    }

    var body: some View {
        NavigationSplitView {
            Group {
                if appState.isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                            .tint(.fieldPlum)
                        Text(appState.loadingMessage)
                            .font(.system(size: 14))
                            .foregroundStyle(.fieldInkMuted)
                            .multilineTextAlignment(.center)
                    } .padding()

                } else if let profile = appState.persona {
                    List(profile.categories, selection: selectedCategoryBinding) { cat in
                        Text(cat.title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.fieldInk)
                            .tag(cat)
                    }
                    .scrollContentBackground(.hidden)
                } else {
                    VStack(spacing: 14) {
                        Text("No profile generated yet")
                            .font(.system(size: 14))
                            .foregroundStyle(.fieldInkMuted)
                        Button("Generate profile") {
                            Task { await generate() }
                        }

                        .buttonStyle(.fieldProminent)
                        .disabled(!appState.hasUploadedData)

                    } .padding()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .fieldBackground()
            .navigationTitle("Digital Replica")
        } detail : {
            if let cat = appState.selectedProfileCategory {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(cat.title)
                            .font(.fieldDisplay(26))
                            .foregroundStyle(.fieldInk)
                        Text(cat.content)
                            .font(.system(size: 15))
                            .foregroundStyle(.fieldInkMuted)
                            .lineSpacing(5)
                    }
                    .frame(maxWidth: 560, alignment: .leading)
                    .padding(36)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .fieldBackground()
                .navigationTitle(cat.title)
            } else {
                StatusMessage(title: "Select a category", detail: "Choose a category from the list.")
                    .fieldBackground()
            }
        }
    }

    private func generate() async {
        appState.isLoading = true
        defer { appState.isLoading = false}

        do {
            appState.persona = try await PersonaEngine.generatePersona(from:  appState.participantData, progress: {msg in appState.loadingMessage = msg}

            )
            appState.hasGeneratedProfile = true
            appState.selectedProfileCategory = appState.persona?.categories.first
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }
}
