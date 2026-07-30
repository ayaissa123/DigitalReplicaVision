//
//  PaperSurveyView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//

import SwiftUI

struct PaperSurveyView: View {
    @EnvironmentObject var appState: AppState
    let phase: SurveyPhase
    
    enum SurveyPhase {case pre, post}
    
    var body: some View {
        VStack(spacing: 28) {
            HeroBadge(systemImage: phase == .pre ? "clipboard" : "checkmark.clipboard")
                .padding(.top, 40)
            Text(phase == .pre ? "Pre-Experience Survey" : "Post-Experience Survey")
                .font(.title.bold())
            Text(phase == .pre ? "Please answer the following questions before your experience. Once you are done press continue to start the experience." : "Please answer the following questions after your experience. Once you are done press continue.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 460)
                .cardStyle()
            Button("Continue") {
                if phase == .pre {
                    appState.hasCompletedPreSurvey = true
                } else {
                    appState.hasCompletedPostSurvey = true
                }
            }

            .buttonStyle(.brandProminent)
            .controlSize(.large)
            Spacer()

        }

        .padding(36)
    }
}
