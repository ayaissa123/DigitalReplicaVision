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
            VStack(spacing: 24) {
                HeroBadge(systemImage: "person.crop.circle.badge.questionmark")
                    .padding(.top, 40)
                Text("Digital Replica")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                Text("AI-Generated Identity & Privacy Study")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel(title: "About This Study", systemImage: "info.circle.fill")
                    Text("This app is part of a UTS research study. " +
                    "You will upload your social media data exports. " +
                    "An AI builds a digital profile of you. " +
                    "You then watch that profile act out scenarios " +
                    "in your real room. All data is processed on-device " +
                    "and deleted after the session is complete.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                VStack(alignment: .leading, spacing: 20) {
                    SectionLabel(title: "Study Steps", systemImage: "list.number")
                    VStack(alignment: .leading, spacing: 18) {
                        StudyStep(n: 1, icon: "arrow.up.doc",
                                  title: "Load Your Data",
                                  detail: "Upload exports from Google, Facebook, Instagram and more.")
                        StudyStep(n: 2, icon: "clipboard",
                                  title: "Paper Survey 1" ,
                                  detail: "Complete the pre-experience survey on paper.")
                        StudyStep(n: 3, icon: "visionpro",
                                  title: "Immersive Scenario",
                                  detail: "Watch your digital replica act in your real room.")
                        StudyStep(n: 4, icon: "checkmark.clipboard",
                                  title: "Paper Survey 2",
                                  detail: "Complete the post-experience survey on paper.")
                        StudyStep(n: 5, icon: "trash",
                                  title: "Data Deletion",
                                  detail: "All personal data is deleted in your presence.")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()

                Spacer(minLength: 40)

            }

            .padding(.horizontal, 28)
            .frame(maxWidth: 640)
        }
        .appBackground()
    }
}

struct StudyStep: View {
    let n: Int
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(LinearGradient.brand.opacity(0.9)).frame(width: 34, height: 34)
                Text("\(n)").font(.subheadline).bold().foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: icon).font(.callout.bold())
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/*
 The welcome screen: the first thing shown when the app opens.
 Displays the study title, a brief description, and the 5 study steps so the participant knows what to expect before they begin
 */
