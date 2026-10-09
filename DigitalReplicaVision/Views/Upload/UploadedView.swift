//
//  UploadedView.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 22/7/2026.
//

import SwiftUI

import UniformTypeIdentifiers
import ZIPFoundation

struct UploadView: View {
    @EnvironmentObject var appState: AppState
    @State private var activePlatform: Platform? = nil
    @State private var showPicker = false
    @State private var toast: String? = nil
    @State private var showIncompleteWarning = false

    private var hasIncompleteSource: Bool {
        appState.platformUploads.values.contains { $0.isPartial }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        FieldEyebrow(title: "Data sources")
                        Text("Download your data export from each platform and upload the zip file directly — no need to unzip. The app will automatically find and process the relevant files.")
                            .font(.system(size: 13))
                            .foregroundStyle(.fieldInkMuted)
                    }
                    .padding(.top, 20)

                    VStack(spacing: 14) {
                        ForEach(Platform.allCases) { platform in
                            PlatformCard(
                                platform: platform,
                                status: appState.platformUploads[platform]
                            ) {
                                activePlatform = platform
                                showPicker = true
                            }
                        }
                    }

                    if appState.participantData.hasContent {
                        Button("Continue to profile") {
                            if hasIncompleteSource { showIncompleteWarning = true }
                            else { continueToProfile() }
                        }
                        .buttonStyle(.fieldProminent)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(28)
                .frame(maxWidth: 640)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .fieldBackground()
            .navigationTitle("Load Participant Data")
            .fileImporter(
                isPresented: $showPicker,
                allowedContentTypes: [.zip, .commaSeparatedText],
                allowsMultipleSelection: false
            ) { result in
                Task { await handlePick(result) }
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.fieldCard)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.fieldInk, in: RoundedRectangle(cornerRadius: 10))
                        .padding(.bottom, 40)
                        .task {
                            try? await Task.sleep(for: .seconds(2))
                            self.toast = nil
                        }
                }
            }
            .alert("Some data is incomplete", isPresented: $showIncompleteWarning) {
                Button("Continue Anyway", role: .destructive) { continueToProfile() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("One or more platforms only partially loaded. The digital replica's profile will be based on incomplete data for those sources. Continue anyway?")
            }
        }
    }

    private func continueToProfile() {
        appState.hasUploadedData = true
        appState.activeTab = .profile
    }

    // MARK: - Upload handling

    private func handlePick(_ result: Result<[URL], Error>) async {
        guard let platform = activePlatform,
              case .success(let urls) = result,
              let url = urls.first
        else { return }

        guard url.startAccessingSecurityScopedResource() else {
            appState.errorMessage = "Unable to access the selected file. Select it again in Files."
            return
        }
        defer { url.stopAccessingSecurityScopedResource() }

        do {
            let status: PlatformUploadStatus
            if url.pathExtension.lowercased() == "zip" {
                let archive = try Archive(url: url, accessMode: .read)
                let imported = try ArchiveImporter.scan(archive, platform: platform, replacing: appState.participantData)
                appState.participantData = imported.data
                status = imported.status
            } else if platform == .linkedin {
                // LinkedIn also accepts a direct Profile.csv, no zip needed.
                let data = try Data(contentsOf: url)
                let title = LinkedInParser.parseProfile(data)
                guard !title.isEmpty else {
                    throw ArchiveImporter.ImportError.invalid("No recognised LinkedIn fields found. Previous data has been retained.")
                }
                appState.participantData.LinkedInTitle = title
                status = PlatformUploadStatus(
                    summary: title.isEmpty ? "no recognised fields found" : "profile loaded",
                    isPartial: title.isEmpty
                )
            } else {
                appState.errorMessage = "Please select the \(platform.title) export as a .zip file."
                return
            }

            appState.invalidateProfile()
            appState.hasUploadedData = appState.participantData.hasContent
            appState.platformUploads[platform] = status
            toast = status.isPartial
                ? "\(platform.title): some sections are missing or empty"
                : "\(platform.title) loaded — \(status.summary)"
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }


}

// MARK: - Platform card

private struct PlatformCard: View {
    let platform: Platform
    let status: PlatformUploadStatus?
    let onSelect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: platform.icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.fieldPlum)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(platform.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.fieldInk)
//                    Text(platform.description)
//                        .font(.system(size: 12))
//                        .foregroundStyle(.fieldInkMuted)
//                    Text(platform.downloadHint)
//                        .font(.system(size: 11))
//                        .foregroundStyle(.fieldInkMuted.opacity(0.75))
                }

                Spacer()
            }

            FieldDivider()

            if platform == .google {
                DisclosureGroup("Google export help") {
                    Text("1. Open Google Takeout and select My Activity.\n2. Include Search, Maps and YouTube activity.\n3. Under available format options, choose JSON when offered; HTML is also supported.\n4. Create a ZIP export, download it, and select it here.\n\nOnly activity from the last year with readable dates is retained. Empty sections may reflect your account history, not an import failure.")
                        .font(.caption)
                        .foregroundStyle(.fieldInkMuted)
                }
            }
            if let status, !status.details.isEmpty {
                DisclosureGroup("Files and extracted records") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(status.details.enumerated()), id: \.offset) { _, detail in
                            Text(detail).font(.caption).textSelection(.enabled)
                        }
                    }
                    .foregroundStyle(.fieldInkMuted)
                }
            }

            HStack(alignment: .top, spacing: 10) {
                statusLabel
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(status == nil ? "Select File" : "Replace File", action: onSelect)
                    .buttonStyle(.fieldLink)
                    .fixedSize()
            }
        }
        .fieldCard()
    }

    @ViewBuilder
    private var statusLabel: some View {
        if let status {
            if status.isPartial {
                Label("Partial — \(status.summary)", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.fieldAmber)
            } else {
                Label("Loaded — \(status.summary)", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.fieldMoss)
            }
        } else {
            Text("Not uploaded yet")
                .font(.system(size: 12))
                .foregroundStyle(.fieldInkMuted)
        }
    }
}
