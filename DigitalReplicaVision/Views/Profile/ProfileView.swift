//
//  ProfileView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//

import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedCategory: ProfileCategory? = nil
    
    var body: some View {
        NavigationSplitView {
            Group {
                if appState.isLoading {
                    VStack(spacing: 20) {
                        HeroBadge(systemImage: "sparkles", diameter: 72)
                        ProgressView()
                            .tint(.brandPrimary)
                        Text(appState.loadingMessage)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } .padding()

                } else if let profile = appState.persona {
                    List(profile.categories, selection: $selectedCategory) { cat in
                        Label(cat.title, systemImage: "person.text.rectangle.fill")
                            .foregroundStyle(.primary)
                            .tag(cat)
                    }
                    .scrollContentBackground(.hidden)
                } else {
                    VStack(spacing: 18) {
                        HeroBadge(systemImage: "sparkles", diameter: 88)
                        Text("No profile generated yet")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button("Generate Profile") {
                            Task { await generate() }
                        }

                        .buttonStyle(.brandProminent)
                        .disabled(!appState.hasUploadedData)

                    } .padding()
                }
            }
            .appBackground()
            .navigationTitle("Digital Replica")
        } detail : {
            if let cat = selectedCategory {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(title: cat.title, systemImage: "person.text.rectangle.fill")
                        Text(cat.content)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                    .padding(28)
                }
                .appBackground()
                .navigationTitle(cat.title)
            } else {
                ContentUnavailableView("Select a Category", systemImage: "sidebar.left", description: Text("Choose a category from the list."))
                    .appBackground()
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
            selectedCategory = appState.persona?.categories.first
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }
}
