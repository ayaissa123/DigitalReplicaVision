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

                    if !appState.platformUploads.isEmpty {
                        Button("Continue to profile") {
                            appState.hasUploadedData = true
                            appState.activeTab = .profile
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
        }
    }

    // MARK: - Upload handling

    private func handlePick(_ result: Result<[URL], Error>) async {
        guard let platform = activePlatform,
              case .success(let urls) = result,
              let url = urls.first
        else { return }

        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        do {
            let status: PlatformUploadStatus
            if url.pathExtension.lowercased() == "zip" {
                let archive = try Archive(url: url, accessMode: .read)
                status = try scan(archive, for: platform)
            } else if platform == .linkedin {
                // LinkedIn also accepts a direct Profile.csv, no zip needed.
                let data = try Data(contentsOf: url)
                let title = LinkedInParser.parseProfile(data)
                appState.participantData.LinkedInTitle = title
                status = PlatformUploadStatus(
                    summary: title.isEmpty ? "no recognised fields found" : "profile loaded",
                    isPartial: title.isEmpty
                )
            } else {
                appState.errorMessage = "Please select the \(platform.title) export as a .zip file."
                return
            }

            appState.platformUploads[platform] = status
            toast = status.isPartial
                ? "\(platform.title): some expected files were not found"
                : "\(platform.title) loaded — \(status.summary)"
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    /// Recursively scans a platform's export zip for every file this app
    /// knows how to parse, matching by filename (case-insensitive, partial
    /// match) anywhere in the archive regardless of folder depth.
    ///
    /// Google's three categories all share the filename "My Activity.json"
    /// across different Takeout folders, so every matching activity file is
    /// run through all three `GoogleParser` functions — each one already
    /// only picks up the entries whose internal "header" field matches its
    /// own category, so this is safe even when a single file mixes headers.
    private func scan(_ archive: Archive, for platform: Platform) throws -> PlatformUploadStatus {
        // Local helpers close over `archive` so callers never need to name
        // ZIPFoundation's entry type directly — it's inferred at each call site.
        func firstMatch(_ predicate: (String) -> Bool) throws -> Data? {
            guard let entry = archive.first(where: { predicate($0.path.lowercased()) }) else { return nil }
            var raw = Data()
            _ = try archive.extract(entry) { raw.append($0) }
            return raw
        }
        func allMatches(_ predicate: (String) -> Bool) throws -> [Data] {
            let entries = archive.filter { predicate($0.path.lowercased()) }
            return try entries.map { entry in
                var raw = Data()
                _ = try archive.extract(entry) { raw.append($0) }
                return raw
            }
        }

        var parts: [String] = []
        var foundCount = 0
        var expectedCount = 0

        switch platform {
        case .google:
            expectedCount = 3
            let activityFiles = try allMatches { path in
                let name = (path as NSString).lastPathComponent
                return name.contains("activity") && name.hasSuffix(".json")
            }
            if activityFiles.isEmpty {
                appState.errorMessage = "This Google export contains no JSON activity files. When you create the Takeout, set the format for \"My Activity\" to JSON (not HTML), then download and upload it again."
            }
            var searches: [String] = [], videos: [String] = [], locations: [String] = []
            for raw in activityFiles {
                searches += GoogleParser.parseSearches(raw)
                videos += GoogleParser.parseYoutube(raw)
                locations += GoogleParser.parseMaps(raw)
            }
            if !searches.isEmpty {
                appState.participantData.googleSearches = searches
                parts.append("\(searches.count) searches"); foundCount += 1
            }
            if !videos.isEmpty {
                appState.participantData.youtubeWatched = videos
                parts.append("\(videos.count) videos"); foundCount += 1
            }
            if !locations.isEmpty {
                appState.participantData.mapsLocations = locations
                parts.append("\(locations.count) locations"); foundCount += 1
            }

        case .facebook:
            expectedCount = 4
            if let raw = try firstMatch({ $0.contains("likes_and_reactions") }) {
                let items = FacebookParser.parseLikes(raw)
                appState.participantData.facebookLikes = items
                parts.append("\(items.count) likes"); foundCount += 1
            }
            if let raw = try firstMatch({ $0.contains("your_posts") }) {
                let items = FacebookParser.parsePosts(raw)
                appState.participantData.facebookPosts = items
                parts.append("\(items.count) posts"); foundCount += 1
            }
            if let raw = try firstMatch({ $0.contains("ad_preferences") }) {
                let items = FacebookParser.parseAdPreferences(raw)
                appState.participantData.facebookAdPreferences = items
                parts.append("\(items.count) ad preferences"); foundCount += 1
            }
            if let raw = try firstMatch({ $0.contains("off_meta") || $0.contains("off_facebook") }) {
                let items = FacebookParser.parseOffMeta(raw)
                appState.participantData.facebookOffMeta = items
                parts.append("\(items.count) off-Meta activities"); foundCount += 1
            }

        case .instagram:
            expectedCount = 1
            if let raw = try firstMatch({ $0.contains("your_topics") }) {
                let items = InstagramParser.parseTopics(raw)
                appState.participantData.instagramTopics = items
                parts.append("\(items.count) topics"); foundCount += 1
            }

        case .twitter:
            expectedCount = 2
            let tweetFiles = try allMatches { path in
                let name = (path as NSString).lastPathComponent
                return name.hasPrefix("tweets") && name.hasSuffix(".js")
            }
            var tweets: [String] = []
            for raw in tweetFiles { tweets += TwitterParser.parseTweets(raw) }
            if !tweets.isEmpty {
                appState.participantData.twitterTweets = tweets
                parts.append("\(tweets.count) tweets"); foundCount += 1
            }

            let likeFiles = try allMatches { path in
                let name = (path as NSString).lastPathComponent
                return (name.hasPrefix("like") && name != "likes.js") && name.hasSuffix(".js")
            }
            var likes: [String] = []
            for raw in likeFiles { likes += TwitterParser.parseLikes(raw) }
            if !likes.isEmpty {
                appState.participantData.twitterLikes = likes
                parts.append("\(likes.count) liked tweets"); foundCount += 1
            }

        case .linkedin:
            expectedCount = 1
            let wantedCSVs = [
                "profile.csv", "positions.csv", "education.csv",
                "skills.csv", "honors.csv"
            ]
            var linkedInFiles: [String: Data] = [:]
            for name in wantedCSVs {
                if let raw = try firstMatch({ ($0 as NSString).lastPathComponent == name }) {
                    linkedInFiles[name] = raw
                }
            }
            if !linkedInFiles.isEmpty {
                let summary = LinkedInParser.parseArchive(linkedInFiles)
                appState.participantData.LinkedInTitle = summary
                parts.append(summary.isEmpty
                             ? "profile"
                             : "profile loaded (\(linkedInFiles.count) file\(linkedInFiles.count == 1 ? "" : "s"))")
                foundCount += 1
            }
        }

        // Twitter/X files are also picked up opportunistically if a
        // participant's export for another platform happens to bundle them.
        if platform != .twitter {
            if let raw = try firstMatch({ $0.hasSuffix("tweets.js") }) {
                let items = TwitterParser.parseTweets(raw)
                if !items.isEmpty {
                    appState.participantData.twitterTweets = items
                    parts.append("\(items.count) tweets")
                }
            }
            if let raw = try firstMatch({ $0.hasSuffix("like.js") }) {
                let items = TwitterParser.parseLikes(raw)
                if !items.isEmpty {
                    appState.participantData.twitterLikes = items
                    parts.append("\(items.count) liked tweets")
                }
            }
        }

        return PlatformUploadStatus(
            summary: parts.isEmpty ? "no recognised files found" : parts.joined(separator: ", "),
            isPartial: foundCount < expectedCount
        )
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
                    Text(platform.description)
                        .font(.system(size: 12))
                        .foregroundStyle(.fieldInkMuted)
                    Text(platform.downloadHint)
                        .font(.system(size: 11))
                        .foregroundStyle(.fieldInkMuted.opacity(0.75))
                }

                Spacer()
            }

            FieldDivider()

            HStack(spacing: 10) {
                statusLabel
                Spacer()
                Button(status == nil ? "Select File" : "Replace File", action: onSelect)
                    .buttonStyle(.fieldLink)
            }
        }
        .fieldCard()
    }

    @ViewBuilder
    private var statusLabel: some View {
        if let status {
            if status.isPartial {
                Label("Partial — some files not found", systemImage: "exclamationmark.triangle.fill")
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
