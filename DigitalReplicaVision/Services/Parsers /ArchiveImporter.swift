import Foundation
import ZIPFoundation

/// Import into a value copy. A failed file never leaves half an archive committed.
enum ArchiveImporter {
    struct Result {
        var data: ParticipantData
        var status: PlatformUploadStatus
    }
    enum ImportError: LocalizedError {
        case invalid(String)
        var errorDescription: String? {
            switch self { case .invalid(let message): return message }
        }
    }

    /// One file in the upload, possibly inside a zip that was inside the uploaded zip.
    private struct Source {
        let archive: Archive
        let entry: Entry
        var path: String { entry.path }
    }

    static func scan(_ archive: Archive, platform: Platform, replacing original: ParticipantData,
                     now: Date = Date()) throws -> Result {
        var data = original
        var notes: [String] = []
        var details: [String] = []
        var skippedRows = 0
        var matched = 0
        var usableRecords = 0
        var expected = 1
        func usable(_ entry: Entry) -> Bool {
            entry.type == .file && !entry.path.hasPrefix("__MACOSX/") && !(entry.path as NSString).lastPathComponent.hasPrefix("._")
        }
        var entries = archive.filter(usable).map { Source(archive: archive, entry: $0) }
        // Google Takeout often arrives as several "takeout-…-N-001.zip" parts, and
        // participants sometimes zip those parts together. Open zips inside the zip too.
        var nestedFiles: [URL] = []
        defer { for url in nestedFiles { try? FileManager.default.removeItem(at: url) } }
        if platform == .google {
            var seen = Set<String>()
            for source in entries where source.path.lowercased().hasSuffix(".zip") {
                // The same part zipped twice ("… 2.zip") is only read once.
                let key = "\(source.entry.checksum)-\(source.entry.uncompressedSize)"
                guard seen.insert(key).inserted else {
                    details.append("Skipped duplicate: \(source.path)")
                    continue
                }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("nested-\(UUID().uuidString).zip")
                nestedFiles.append(url)
                guard (try? archive.extract(source.entry, to: url)) != nil,
                      let inner = try? Archive(url: url, accessMode: .read, pathEncoding: nil) else {
                    details.append("Could not open: \(source.path)")
                    continue
                }
                let innerEntries = inner.filter(usable)
                details.append("Opened: \(source.path) (\(innerEntries.count) files)")
                entries += innerEntries.map { Source(archive: inner, entry: $0) }
            }
            entries.removeAll { $0.path.lowercased().hasSuffix(".zip") }
        }
        entries.sort { $0.path < $1.path }
        func files(_ predicate: (String) -> Bool) throws -> [(path: String, raw: Data)] {
            let selected = entries.filter { predicate($0.path.lowercased()) }
            return try selected.map { source in
                let entry = source.entry
                var raw = Data()
                _ = try source.archive.extract(entry) { chunk in
                    guard raw.count + chunk.count <= 256 * 1024 * 1024 else {
                        throw ImportError.invalid("An export file exceeds the 256 MB import limit. Export a smaller date range.")
                    }
                    raw.append(chunk)
                }
                if entry.path.lowercased().hasSuffix(".json") {
                    do {
                        let object = try JSONSerialization.jsonObject(with: raw)
                        let payload = (object as? [String: Any])?["content"] ?? object
                        let arrays: [[Any]]
                        if let rows = payload as? [Any] { arrays = [rows] }
                        else { arrays = (payload as? [String: Any] ?? [:]).values.compactMap { $0 as? [Any] } }
                        skippedRows += arrays.flatMap { $0 }.filter { !($0 is [String: Any]) }.count
                    }
                    catch { throw ImportError.invalid("Malformed JSON in \((entry.path as NSString).lastPathComponent). Previous data has been retained.") }
                }
                details.append("Found: \(entry.path)")
                return (entry.path.lowercased(), raw)
            }
        }
        func jsonFiles(_ stem: String) throws -> [Data] {
            let selected = try files {
                let name = ($0 as NSString).lastPathComponent
                return name.hasSuffix(".json") && name.hasPrefix(stem)
            }
            if selected.isEmpty { details.append("Missing: \(stem)*.json") }
            for file in selected {
                let count: Int
                switch stem {
                case "likes_and_reactions": count = FacebookParser.parseLikes(file.raw).count
                case "your_posts": count = FacebookParser.parsePosts(file.raw).count
                case "ad_preferences": count = FacebookParser.parseAdPreferences(file.raw).count
                default: count = ExportJSON.rows(file.raw).count
                }
                details.append("\(file.path): \(count) extracted records")
            }
            return selected.map(\.raw)
        }
        func record(_ label: String, _ count: Int) {
            notes.append("\(count) \(label)")
            usableRecords += count
            if count == 0 { details.append("No usable \(label) extracted; check the listed files and their format.") }
            if count > 0 { matched += 1 }
        }

        switch platform {
        case .google:
            expected = 3
            data.googleSearches = []; data.youtubeWatched = []; data.mapsLocations = []
            data.googleSearchRecords = []; data.youtubeRecords = []; data.mapsRecords = []
            // Match actual supported Takeout files, not every path containing
            // "activity" (which also selects unrelated activity-feed.json).
            func activityFile(extension ext: String) -> (String) -> Bool {
                { path in
                    let name = (path as NSString).lastPathComponent
                    let activityName = name.range(of: "^my[ _-]?activity(?:[ _-]\\d+)?\\.\(ext)$", options: .regularExpression) != nil
                    let parent = (path as NSString).deletingLastPathComponent
                    let productFolder = (parent as NSString).lastPathComponent
                    let isSupportedFolder = ["search", "maps", "youtube"].contains(productFolder)
                    let isMixedFile = !parent.contains("/my activity/") && !parent.hasPrefix("my activity/")
                    let youtubeHistory = ext == "json" && name == "watch-history.json" && (parent.contains("youtube") || parent.isEmpty)
                    return (activityName && (isSupportedFolder || isMixedFile)) || youtubeHistory
                }
            }
            let jsonCandidates = try files(activityFile(extension: "json"))
            // Prefer JSON for the same file, but retain HTML from other products.
            let jsonStems = Set(jsonCandidates.map { ($0.path as NSString).deletingPathExtension })
            let htmlCandidates = try files {
                (activityFile(extension: "html")($0) || activityFile(extension: "htm")($0)) &&
                !jsonStems.contains(($0 as NSString).deletingPathExtension)
            }
            print("[GoogleParser] Found \(jsonCandidates.count) JSON files, \(htmlCandidates.count) HTML files")
            guard !jsonCandidates.isEmpty || !htmlCandidates.isEmpty else {
                throw ImportError.invalid("No Google activity files found in this zip. Make sure you selected 'My Activity' when creating your Google Takeout export.")
            }
            // React DataUpload applies a one-year cutoff at local midnight.
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            let cutoff = calendar.startOfDay(for: calendar.date(byAdding: .year, value: -1, to: now)!)
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let standard = ISO8601DateFormatter()
            var excluded = 0
            func ingest(_ rows: [[String: Any]], isYouTubeFile: Bool) throws {
                let recent = rows.filter {
                    guard let time = $0["time"] as? String,
                          let date = fractional.date(from: time) ?? standard.date(from: time) else { excluded += 1; return false }
                    if date < cutoff { excluded += 1; return false }
                    return true
                }
                let raw = try JSONSerialization.data(withJSONObject: recent)
                data.googleSearchRecords += GoogleParser.searchRecords(raw)
                data.mapsRecords += GoogleParser.mapRecords(raw)
                let videos = isYouTubeFile ? recent : recent.filter { $0["header"] as? String == "YouTube" }
                data.youtubeRecords += GoogleParser.youtubeRecords(try JSONSerialization.data(withJSONObject: videos))
            }
            for file in jsonCandidates {
                let isYouTube = file.path.contains("/youtube/") || file.path.contains("youtube and youtube music/") || file.path.hasSuffix("watch-history.json")
                let before = data.googleSearchRecords.count + data.mapsRecords.count + data.youtubeRecords.count
                try ingest(ExportJSON.rows(file.raw), isYouTubeFile: isYouTube)
                let count = data.googleSearchRecords.count + data.mapsRecords.count + data.youtubeRecords.count - before
                details.append("\(file.path): \(count) retained activity records")
            }
            for file in htmlCandidates {
                let folder = ((file.path as NSString).deletingLastPathComponent as NSString).lastPathComponent
                let header = folder == "maps" ? "Maps" : (folder == "youtube" ? "YouTube" : "Search")
                let text = String(data: file.raw, encoding: .utf8) ?? ""
                let before = data.googleSearchRecords.count + data.mapsRecords.count + data.youtubeRecords.count
                try ingest(GoogleParser.htmlActivityRows(text, header: header), isYouTubeFile: folder == "youtube")
                let count = data.googleSearchRecords.count + data.mapsRecords.count + data.youtubeRecords.count - before
                details.append("\(file.path): \(count) retained HTML activity records")
            }
            data.googleSearches = data.googleSearchRecords.map(\.text)
            data.youtubeWatched = data.youtubeRecords.map(\.text)
            data.mapsLocations = data.mapsRecords.map(\.text)
            record("searches", data.googleSearches.count); record("videos", data.youtubeWatched.count); record("locations", data.mapsLocations.count)
            notes.append("last year; \(excluded) old/undated records excluded")
            if !htmlCandidates.isEmpty {
                notes.append("Found HTML format — parsing HTML activity data. For better results, re-export your Google Takeout selecting JSON format.")
            }
        case .facebook:
            expected = 4
            data.facebookLikes = try jsonFiles("likes_and_reactions").flatMap(FacebookParser.parseLikes)
            data.facebookPosts = try jsonFiles("your_posts").flatMap(FacebookParser.parsePosts)
            data.facebookAdPreferences = try jsonFiles("ad_preferences").flatMap(FacebookParser.parseAdPreferences)
            let off = try files { $0.hasSuffix(".json") && ($0.contains("off_meta") || $0.contains("off_facebook")) }
            if off.isEmpty { details.append("Missing: off_meta/off_facebook activity JSON") }
            for file in off { details.append("\(file.path): \(FacebookParser.offMetaRecords(file.raw).count) companies") }
            data.offMetaRecords = off.flatMap { FacebookParser.offMetaRecords($0.raw) }
            data.facebookOffMeta = data.offMetaRecords.map(\.company)
            record("likes", data.facebookLikes.count); record("posts", data.facebookPosts.count)
            record("ad preferences", data.facebookAdPreferences.count); record("off-Meta activities", data.facebookOffMeta.count)
        case .instagram:
            let legacyTopicFiles = try files { ($0 as NSString).lastPathComponent.hasPrefix("your_topics") && $0.hasSuffix(".json") }
            let adInterestFiles = try files { ($0 as NSString).lastPathComponent == "ads_interests.json" }
            let topicFiles = legacyTopicFiles.map(\.raw)
            let importedTopics = Array(Set(topicFiles.flatMap(InstagramParser.parseTopics) + adInterestFiles.flatMap { InstagramParser.parseAdInterests($0.raw) })).sorted()
            for file in legacyTopicFiles { details.append("\(file.path): \(InstagramParser.parseTopics(file.raw).count) topics") }
            for file in adInterestFiles { details.append("\(file.path): \(InstagramParser.parseAdInterests(file.raw).count) exported ad interests") }
            if legacyTopicFiles.isEmpty { details.append("Missing: your_topics.json (legacy topics)") }
            if adInterestFiles.isEmpty { details.append("Missing: ads_interests.json (optional exported ad interests)") }
            for entry in entries where ["ads_viewed.json", "subscription_for_no_ads.json"].contains((entry.path as NSString).lastPathComponent.lowercased()) {
                details.append("Not used as interests: \(entry.path) — ad views and subscription settings do not identify interest topics.")
            }
            let searchFiles = try files {
                ($0 as NSString).lastPathComponent == "word_or_phrase_searches.json"
            }
            let searches = searchFiles.flatMap { InstagramParser.parseSearches($0.raw) }
            for file in searchFiles { details.append("\(file.path): \(InstagramParser.parseSearches(file.raw).count) keyword searches") }
            if searchFiles.isEmpty { details.append("Missing: word_or_phrase_searches.json") }
            if !importedTopics.isEmpty {
                data.instagramTopics = importedTopics; data.instagramSearches = searches
                expected = 2
                record("exported interests", importedTopics.count); record("keyword searches", searches.count)
                break
            }
            // New exports can omit legacy algorithmic topics entirely. Keep
            // participant searches separate so their provenance stays accurate.
            if !searches.isEmpty {
                data.instagramTopics = topicFiles.flatMap(InstagramParser.parseTopics)
                data.instagramSearches = searches
                if topicFiles.isEmpty {
                    // Current Instagram exports have no topics file at all, so the
                    // searches are the whole usable export, not a partial one.
                    record("keyword searches", searches.count)
                    details.append("No your_topics.json: current Instagram exports leave it out, so only keyword searches are used.")
                    break
                }
                expected = 2
                record("topics", data.instagramTopics.count)
                record("keyword searches", searches.count)
                if data.instagramTopics.isEmpty {
                    let recognized = topicFiles.allSatisfy {
                        (ExportJSON.object($0) as? [String: Any])?["topics_your_topics"] is [Any]
                    }
                    notes.append(recognized
                        ? "your_topics.json found but its topics list is empty"
                        : "your_topics.json found but its structure isn't recognised")
                }
                break
            }
            guard !topicFiles.isEmpty else {
                let hasHTMLTopics = entries.contains {
                    let name = ($0.path.lowercased() as NSString).lastPathComponent
                    return name.hasPrefix("your_topics") && (name.hasSuffix(".html") || name.hasSuffix(".htm"))
                }
                let detail = hasHTMLTopics
                    ? "This Instagram export contains the topics file in HTML. The app currently reads the JSON version. Choose JSON when exporting your Instagram information."
                    : "This Instagram ZIP contains no your_topics.json file. The app currently imports Instagram's exported interest topics; other Instagram files are not a substitute for those topics. Check that this ZIP includes that section of your export."
                throw ImportError.invalid(detail + " Previous data has been retained. You can continue with another supported data source.")
            }
            let topics = topicFiles.flatMap(InstagramParser.parseTopics)
            guard !topics.isEmpty else {
                let recognized = topicFiles.allSatisfy {
                    let root = ExportJSON.object($0) as? [String: Any]
                    return root?["topics_your_topics"] is [Any]
                }
                let empty = topicFiles.allSatisfy {
                    let root = ExportJSON.object($0) as? [String: Any]
                    return (root?["topics_your_topics"] as? [Any])?.isEmpty == true
                }
                let detail = recognized && empty
                    ? "Instagram's topics list is empty in this export. There are no exported topics to import."
                    : "An Instagram topics file was found, but its structure is not supported or it contains no readable topic names. This is not a date-range error."
                throw ImportError.invalid(detail + " Previous data has been retained. You can continue with another supported data source.")
            }
            data.instagramTopics = topics
            data.instagramSearches = []
            record("topics", data.instagramTopics.count)
        case .twitter:
            expected = 2
            let tweets = try files { path in
                (path as NSString).lastPathComponent.range(of: #"^tweets?(?:[-_]part\d+|_\d+)?\.(js|json)$"#, options: .regularExpression) != nil
            }
            let likes = try files { path in
                (path as NSString).lastPathComponent.range(of: #"^likes?(?:[-_]part\d+|_\d+)?\.(js|json)$"#, options: .regularExpression) != nil
            }
            for file in tweets { details.append("\(file.path): \(TwitterParser.parseTweets(file.raw).count) tweets") }
            for file in likes { details.append("\(file.path): \(TwitterParser.parseLikes(file.raw).count) liked tweets") }
            if tweets.isEmpty { details.append("Missing: tweet.js / tweets.js (including numbered parts)") }
            if likes.isEmpty { details.append("Missing: like.js / likes.js") }
            data.twitterTweets = tweets.flatMap { TwitterParser.parseTweets($0.raw) }
            data.twitterLikes = likes.flatMap { TwitterParser.parseLikes($0.raw) }
            // Every selected JS file must decode; empty arrays remain valid.
            for file in tweets + likes where !TwitterParser.isValidArchive(file.raw) {
                throw ImportError.invalid("Invalid Twitter JSON/JS archive in \((file.path as NSString).lastPathComponent). Previous data has been retained.")
            }
            record("tweets", data.twitterTweets.count); record("liked tweets", data.twitterLikes.count)
            if data.twitterTweets.isEmpty {
                notes.append(tweets.isEmpty
                    ? "no tweets.js file found in this export"
                    : "tweets.js found but contained no tweets (this account may not have posted any)")
            }
        case .linkedin:
            let names: Set<String> = ["profile.csv", "positions.csv", "education.csv", "skills.csv", "honors.csv", "endorsement_received_info.csv", "ad_targeting.csv"]
            let csvs = try files { names.contains(($0 as NSString).lastPathComponent) }
            let present = Set(csvs.map { ($0.path as NSString).lastPathComponent })
            for missing in names.subtracting(present).sorted() { details.append("Missing optional LinkedIn file: \(missing)") }
            var dictionary: [String: Data] = [:]
            for file in csvs {
                guard LinkedInParser.isValidCSV(file.raw) else { throw ImportError.invalid("Malformed LinkedIn CSV. Previous data has been retained.") }
                dictionary[(file.path as NSString).lastPathComponent] = file.raw
                let extracted = LinkedInParser.parseArchive([((file.path as NSString).lastPathComponent):file.raw])
                details.append("\(file.path): \(extracted.isEmpty ? "no recognised fields" : "recognised fields extracted")")
            }
            data.LinkedInTitle = LinkedInParser.parseArchive(dictionary)
            record("LinkedIn files", data.LinkedInTitle.isEmpty ? 0 : csvs.count)
        }
        guard matched > 0 else {
            throw ImportError.invalid("No usable \(platform.title) records found. Check the export format and date range. Previous data has been retained.")
        }
        if usableRecords < 3 { details.append("Very little data was extracted. Recommendations may be incomplete; you may still continue.") }
        if skippedRows > 0 { notes.append("\(skippedRows) malformed rows skipped") }
        return Result(data: data, status: PlatformUploadStatus(summary: notes.joined(separator: ", "), isPartial: matched < expected || skippedRows > 0 || usableRecords < 3, details: details))
    }
}
