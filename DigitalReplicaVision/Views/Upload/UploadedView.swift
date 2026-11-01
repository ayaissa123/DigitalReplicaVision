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
            // The picker downloads a full copy first (asCopy), so files kept online in
            // OneDrive or iCloud Drive open reliably instead of failing with "No such file".
            .sheet(isPresented: $showPicker) {
                DocumentPicker(types: [.zip, .commaSeparatedText]) { result in
                    showPicker = false
                    Task { await handlePick(result) }
                }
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

        // A copied file belongs to the app and needs no security scope; only stop what was started.
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        do {
            let status: PlatformUploadStatus
            if url.pathExtension.lowercased() == "zip" {
                // A file in iCloud Drive may only be a placeholder on the headset, so opening it
                // directly fails with "No such file or directory". Download and copy it first.
                let local = try await Task.detached { try Self.localCopy(of: url) }.value
                defer { try? FileManager.default.removeItem(at: local) }
                let archive = try Archive(url: local, accessMode: .read)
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
        } catch let error as Archive.ArchiveError {
            // A zip whose end is missing (usually a download that didn't finish) or that isn't a zip at all.
            appState.errorMessage = "\"\(url.lastPathComponent)\" isn't a complete zip file. It was probably cut short while downloading. Download the export again, check it opens on a computer, then upload it again. (\(error))"
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    /// Copies the picked file into the app's temporary folder, letting the system
    /// download it first if it is still in iCloud Drive (or another cloud folder).
    nonisolated static func localCopy(of url: URL) throws -> URL {
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("upload-\(UUID().uuidString).\(url.pathExtension)")
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
            do { try FileManager.default.copyItem(at: readable, to: destination) } catch { copyError = error }
        }
        if coordinationError != nil || copyError != nil {
            throw ArchiveImporter.ImportError.invalid("The file \"\(url.lastPathComponent)\" couldn't be read. It may still be in iCloud and not downloaded to this headset. Open the Files app, tap the file once to download it (wait for the cloud icon to go), then upload it again.")
        }
        return destination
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

// MARK: - File picker

/// Files picker that hands the app its own downloaded copy of the chosen file.
private struct DocumentPicker: UIViewControllerRepresentable {
    let types: [UTType]
    let onPick: (Result<[URL], Error>) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (Result<[URL], Error>) -> Void
        init(onPick: @escaping (Result<[URL], Error>) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(.success(urls))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick(.success([]))
        }
    }
}
