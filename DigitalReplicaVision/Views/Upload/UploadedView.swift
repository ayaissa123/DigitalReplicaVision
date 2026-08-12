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
    @State private var activeSource: DataSource? = nil
    @State private var showPicker = false
    @State private var toast: String? = nil
    
    enum DataSource: String, CaseIterable, Identifiable {
        
        case googleSearch = "Search History"
        case youtube = "Youtube History"
        case googleMaps = "Maps Activity"
        case facebookLikes = "Likes and Reactions"
        case facebookPosts = "Posts"
        case facebookAds = "Ad Preferences"
        case facebookOff = "Off-Meta Activity"
        case instagram = "Instagram Topics"
        case twitterTweets = "Tweets"
        case twitterLikes = "Liked Tweets"
        case linkedin = "LinkedIn Profile"
        
        var id: String {rawValue}
        
        var group: String {
            switch self {
            case .googleSearch, .youtube, .googleMaps: return "Google"
            case .facebookLikes, .facebookPosts, .facebookAds, .facebookOff: return "Facebook"
            case .instagram: return "Instagram"
            case .twitterTweets, .twitterLikes: return "Twitter"
            case .linkedin: return "LinkedIn"
            }
        }
        
        var fileHint: String {
            switch self {
            case .googleSearch: return "My Activity.json: Search folder"
            case .youtube: return "My Activity.json — YouTube folder"
            case .googleMaps: return "My Activity.json — Maps folder"
            case .facebookLikes: return "likes_and_reactions_1.json"
            case .facebookPosts: return "your_posts__check_ins*.json"
            case .facebookAds: return "ad_preferences.json"
            case .facebookOff: return "your_activity_off_meta*.json"
            case .instagram: return "your_topics.json"
            case .twitterTweets: return "tweets.js"
            case .twitterLikes: return "like.js"
            case .linkedin: return "Profile.csv"
            }
        }

        /// Whether a file at this path inside an uploaded export archive looks
        /// like the export file for this data source.
        func matches(archivePath path: String) -> Bool {
            let lower = path.lowercased()
            let filename = (lower as NSString).lastPathComponent
            let folders = lower.split(separator: "/").dropLast().map(String.init)

            switch self {
            case .googleSearch:
                return filename.contains("activity") && filename.hasSuffix(".json") && folders.contains(where: { $0.contains("search") })
            case .youtube:
                return filename.contains("activity") && filename.hasSuffix(".json") && folders.contains(where: { $0.contains("youtube") })
            case .googleMaps:
                return filename.contains("activity") && filename.hasSuffix(".json") && folders.contains(where: { $0.contains("maps") })
            case .facebookLikes:
                return filename.contains("likes_and_reactions")
            case .facebookPosts:
                return filename.contains("your_posts")
            case .facebookAds:
                return filename.contains("ad_preferences")
            case .facebookOff:
                return filename.contains("off_meta") || filename.contains("off_facebook")
            case .instagram:
                return filename.contains("your_topics")
            case .twitterTweets:
                return filename == "tweets.js" || filename.contains("tweets.js")
            case .twitterLikes:
                return filename == "like.js" || filename.contains("like.js")
            case .linkedin:
                return filename.contains("profile.csv")
            }
        }
    }

    var groups: [String] {
        var seen: [String] = []
        for source in DataSource.allCases {
            if !seen.contains(source.group) {seen.append(source.group)}

        }

        return seen
    }

    func groupIcon(_ group: String) -> String {
        switch group {
        case "Google": return "magnifyingglass"
        case "Facebook": return "person.2.fill"
        case "Instagram": return "camera.fill"
        case "Twitter": return "bubble.left.and.bubble.right.fill"
        case "LinkedIn": return "briefcase.fill"
        default: return "doc"
        }
    }
    
    var body: some View{
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        FieldEyebrow(title: "Data sources")
                        Text("Transfer export files to this Mac via iCloud Drive or USB, then select each one below. You can select the full export .zip or an individual JSON/CSV/JS file — a zip is scanned automatically for every source it contains.")
                            .font(.system(size: 13))
                            .foregroundStyle(.fieldInkMuted)

                        HStack(spacing: 10) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.fieldInk.opacity(0.08))
                                    Capsule().fill(Color.fieldPlum)
                                        .frame(width: geo.size.width * CGFloat(appState.uploadedSources.count) / CGFloat(DataSource.allCases.count))
                                }
                            }
                            .frame(height: 4)
                            Text("\(appState.uploadedSources.count)/\(DataSource.allCases.count)")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.fieldInkMuted)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                ForEach(groups, id: \.self) { group in

                    Section {
                        ForEach(DataSource.allCases.filter {$0.group == group}) { source in
                            DataSourceRow(source: source, isLoaded: appState.uploadedSources.contains(source)) {
                                activeSource = source
                                showPicker = true
                            }
                        }
                        .listRowBackground(Color.fieldCard)
                    } header: {
                        Text(group.uppercased())
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(.fieldInkMuted)
                    }
                }

                if !appState.uploadedSources.isEmpty {
                    Section {
                        Button("Continue to profile") {
                            appState.hasUploadedData = true
                            appState.activeTab = .profile
                        }

                        .buttonStyle(.fieldProminent)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            }

            .scrollContentBackground(.hidden)
            .fieldBackground()
            .navigationTitle("Load Participant Data")
            .fileImporter(
                isPresented: $showPicker,
                allowedContentTypes: [.zip, .json, .commaSeparatedText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                Task {await handlePick(result) }
            }

            .overlay(alignment: .bottom) {
                if let t = toast {
                    Text(t)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.fieldCard)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.fieldInk, in: RoundedRectangle(cornerRadius: 10))
                        .padding(.bottom, 40)
                        .task {
                            try? await Task.sleep(for: .seconds(2))
                            toast = nil
                        }
                }
            }
        }
    }
    
    private func handlePick(_ result: Result<[URL], Error>) async {
        guard case .success(let urls) = result, let url = urls.first else { return }
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        if url.pathExtension.lowercased() == "zip" {
            await handleZipPick(url)
        } else {
            await handleSingleFilePick(url)
        }
    }

    private func handleSingleFilePick(_ url: URL) async {
        guard let source = activeSource else { return }

        do {
            let data = try Data(contentsOf: url)
            apply(data, to: source)
            appState.uploadedSources.insert(source)
            toast = "\(source.rawValue) loaded successfully"
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    private func handleZipPick(_ url: URL) async {
        do {
            let archive = try Archive(url: url, accessMode: .read)
            var matched: [DataSource] = []

            for source in DataSource.allCases {
                guard let entry = archive.first(where: { source.matches(archivePath: $0.path) }) else { continue }

                var data = Data()
                _ = try archive.extract(entry) { chunk in data.append(chunk) }

                apply(data, to: source)
                appState.uploadedSources.insert(source)
                matched.append(source)
            }

            toast = matched.isEmpty
                ? "No recognized files found in archive"
                : "Loaded \(matched.count) source\(matched.count == 1 ? "" : "s") from archive"
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    private func apply(_ data: Data, to source: DataSource) {
        switch source {
        case .googleSearch:     appState.participantData.googleSearches         = GoogleParser.parseSearches(data)
        case .youtube:          appState.participantData.youtubeWatched         = GoogleParser.parseYoutube(data)
        case .googleMaps:       appState.participantData.mapsLocations          = GoogleParser.parseMaps(data)
        case .facebookLikes:    appState.participantData.facebookLikes          = FacebookParser.parseLikes(data)
        case .facebookPosts:    appState.participantData.facebookPosts          = FacebookParser.parsePostss(data)
        case .facebookAds:      appState.participantData.facebookAdPreferences  = FacebookParser.parseAdPreferences(data)
        case .facebookOff:      appState.participantData.facebookOffMeta        = FacebookParser.parseOffMeta(data)
        case .instagram:        appState.participantData.instagramTopics        = InstagramParser.parseTopics(data)
        case .twitterTweets:    appState.participantData.twitterTweets          = TwitterParser.parseTweets(data)
        case .twitterLikes:     appState.participantData.twitterLikes           = TwitterParser.parseLikes(data)
        case .linkedin:         appState.participantData.LinkedInTitle          = LinkedInParser.parseProfile(data)
        }
    }
}

private struct DataSourceRow: View {
    let source: UploadView.DataSource
    let isLoaded: Bool
    let onSelect: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(source.rawValue)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.fieldInk)
                Text(source.fileHint)
                    .font(.system(size: 11))
                    .foregroundStyle(.fieldInkMuted)
            }

            Spacer()

            if isLoaded {
                Label("Loaded", systemImage: "checkmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.fieldMoss)
            } else {
                Button("Select file", action: onSelect)
                    .buttonStyle(.fieldLink)
            }
        }
        .padding(.vertical, 6)
    }
}

