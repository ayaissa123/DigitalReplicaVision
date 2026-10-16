//
//  ReadingComfortView.swift
//  DigitalReplicaVision
//
//  Shown just before the supermarket opens. Participants who took off their
//  glasses (they don't fit inside the headset) can pick a larger text size;
//  the choice is used on every panel and in the window screens, and can be
//  changed at any time with A− / A+ in the supermarket.
//

import SwiftUI

struct ReadingComfortView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dynamicTypeSize) private var systemSize
    let onContinue: () -> Void

    private let green = Color(red: 0.0, green: 0.510, blue: 0.282)
    private let ink = Color(red: 0.07, green: 0.07, blue: 0.09)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Reading comfort")
                    .font(.fieldDisplay(30))
                    .foregroundStyle(.fieldInk)
                Text("Can you read this sentence comfortably?")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.fieldInk)

                // Same font and style as the prediction panel.
                Text("You picked oat milk because you often search for plant-based recipes.")
                    .font(.system(size: 26 * appState.readingTextSize.scale * 0.8))
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.992, green: 0.992, blue: 0.985), in: RoundedRectangle(cornerRadius: 22))
                    .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(green, lineWidth: 6) }
                    .animation(.easeOut(duration: 0.2), value: appState.readingTextSize)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                    ForEach(ReadingTextSize.allCases) { size in
                        let selected = size == appState.readingTextSize
                        Button {
                            appState.readingTextSize = size
                        } label: {
                            VStack(spacing: 4) {
                                Text(size.label).font(.system(size: 22, weight: .bold))
                                Text(size.percent).font(.system(size: 16))
                            }
                            .foregroundStyle(selected ? .white : green)
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(selected ? green : Color.white, in: RoundedRectangle(cornerRadius: 18))
                            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(green, lineWidth: 3) }
                            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: 18))
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.highlight)
                    }
                }

                Text("If you took off your glasses, choose a larger size. You can change this at any time during the experience.")
                    .font(.system(size: 16))
                    .foregroundStyle(.fieldInkMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Continue") {
                    appState.hasChosenReadingSize = true
                    print("[Reading] textSize=\(appState.readingTextSize.logName) (chosen before the scenario)")
                    onContinue()
                }
                .buttonStyle(.fieldProminent)
            }
            .padding(28)
            .frame(maxWidth: 640)
        }
        .onAppear {
            // Start from the device's own Larger Text setting if it is already bigger.
            if !appState.hasChosenReadingSize {
                let start = ReadingTextSize.starting(from: systemSize)
                if start.rawValue > appState.readingTextSize.rawValue { appState.readingTextSize = start }
            }
        }
    }
}
