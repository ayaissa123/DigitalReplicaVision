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

    /// The participant's reading size (fixed point sizes here, so scaled directly).
    private var scale: CGFloat { appState.readingTextSize.scale }

    var body: some View {
        VStack(spacing: 24) {
            FieldEyebrow(title: phase == .pre ? "Before your experience" : "After your experience")
                .padding(.top, 44)
            Text(phase == .pre ? "Pre-experience survey" : "Post-experience survey")
                .font(.fieldDisplay(28 * scale))
                .foregroundStyle(.fieldInk)
            Text(phase == .pre ? "Please answer the following questions before your experience. Once you are done press continue to start the experience." : "Please answer the following questions after your experience. Once you are done press continue.")
                .font(.system(size: 14 * scale))
                .multilineTextAlignment(.center)
                .foregroundStyle(.fieldInkMuted)
                .frame(maxWidth: 420 * scale)
            Button("Continue") {
                if phase == .pre {
                    appState.hasCompletedPreSurvey = true
                } else {
                    appState.hasCompletedPostSurvey = true
                }
            }
            .buttonStyle(.fieldProminent)
            Spacer()

        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fieldBackground()
    }
}
