//
//  HomeView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//
import SwiftUI

struct HomeView: View {

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Digital Replica")
                        .font(.fieldDisplay(38))
                        .foregroundStyle(.fieldInk)
                    Text("AI-generated identity & privacy study")
                        .font(.system(size: 16, design: .serif))
                        .italic()
                        .foregroundStyle(.fieldInkMuted)
                }
                .padding(.top, 44)

                VStack(alignment: .leading, spacing: 10) {
                    FieldEyebrow(title: "About this study")
                    Text("This app is part of a UTS research study. " +
                    "You will upload your social media data exports. " +
                    "An AI builds a digital profile of you. " +
                    "You then watch that profile act out scenarios " +
                    "in your real room. All data is processed on-device " +
                    "and deleted after the session is complete.")
                    .font(.system(size: 15))
                    .foregroundStyle(.fieldInkMuted)
                    .lineSpacing(4)
                }
                .fieldRuled()

                VStack(alignment: .leading, spacing: 0) {
                    FieldEyebrow(title: "Study steps")
                        .padding(.bottom, 16)

                    StudyStep(n: 1, title: "Load your data",
                              detail: "Upload exports from Google, Facebook, Instagram and more.")
                    FieldDivider()
                    StudyStep(n: 2, title: "Paper survey 1",
                              detail: "Complete the pre-experience survey on paper.")
                    FieldDivider()
                    StudyStep(n: 3, title: "Immersive scenario",
                              detail: "Watch your digital replica act in your real room.")
                    FieldDivider()
                    StudyStep(n: 4, title: "Paper survey 2",
                              detail: "Complete the post-experience survey on paper.")
                    FieldDivider()
                    StudyStep(n: 5, title: "Data deletion",
                              detail: "All personal data is deleted in your presence.")
                }

                Spacer(minLength: 40)

            }
            .padding(.horizontal, 32)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fieldBackground()
    }
}

struct StudyStep: View {
    let n: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text(String(format: "%02d", n))
                .font(.fieldDisplay(15, weight: .medium))
                .foregroundStyle(.fieldPlum)
                .frame(width: 26, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.fieldInk)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(.fieldInkMuted)
            }
        }
        .padding(.vertical, 14)
    }
}
