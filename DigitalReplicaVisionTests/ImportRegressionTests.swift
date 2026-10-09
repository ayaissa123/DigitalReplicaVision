import Foundation
import Testing
import ZIPFoundation
@testable import DigitalReplicaVision

@MainActor
struct ImportRegressionTests {
    private func bytes(_ string: String) -> Data { Data(string.utf8) }
    private func archive(_ files: [(String, String)]) throws -> Archive {
        let archive = try Archive(accessMode: .create)
        for (name, string) in files {
            let data = bytes(string)
            try archive.addEntry(with: name, type: .file, uncompressedSize: Int64(data.count)) { position, size in
                data.subdata(in: Int(position)..<Int(position) + size)
            }
        }
        return archive
    }

    @Test func headerlessYouTubePreservesMetadata() {
        let rows = GoogleParser.youtubeRecords(bytes(#"[{"title":"Watched Swift","time":"2026-01-01T00:00:00Z","subtitles":[{"name":"Developer"}]},null,3]"#))
        #expect(rows == [GoogleActivity(text: "Watched Swift", timestamp: "2026-01-01T00:00:00Z", channel: "Developer")])
    }

    @Test func twitterPlainJSONEqualsAndBOM() {
        #expect(TwitterParser.parseTweets(bytes(#"[{"tweet":{"full_text":"x = y; https://example.com/?a=b"}},null]"#)) == ["x = y; https://example.com/?a=b"])
        #expect(TwitterParser.parseLikes(bytes("\u{FEFF}window.YTD.like.part2 = [{\"like\":{\"fullText\":\"hello\"}}];")) == ["hello"])
        #expect(!TwitterParser.isValidArchive(bytes("unexpected = []")))
    }

    @Test func linkedInWindowsCSVAndMissingCues() {
        let summary = LinkedInParser.parseArchive([
            "profile.csv": bytes("\u{FEFF}Headline,Summary\r\nEngineer,\"A \"\"quoted\"\" line\r\ncontinued\"\r\n"),
            "endorsement_received_info.csv": bytes("Skill Name\r\nSwift\r\nPython\r\n"),
            "ad_targeting.csv": bytes("Member Age,Member Gender\r\n18 to 24\t,Male\r\n")
        ])
        #expect(summary.contains("Headline: Engineer"))
        #expect(summary.contains("A \"quoted\" line\ncontinued"))
        #expect(summary.contains("num_endorsements: 2"))
        #expect(summary.contains("Member Age: 18 to 24"))
        #expect(!LinkedInParser.isValidCSV(bytes("Headline\n\"unterminated")))
    }

    @Test func facebookMalformedNeighboursAndOffMeta() {
        #expect(FacebookParser.parsePosts(bytes(#"[null,{"data":[{"post":"Valid post"}]},7]"#)) == ["Valid post"])
        let result = FacebookParser.offMetaRecords(bytes(#"{"off_facebook_activity_v2":[{"name":"Shop","events":[{"type":"PURCHASE"}]},{"name":"Empty","events":[]}]}"#))
        #expect(result[0] == OffMetaActivity(company: "Shop", activities: ["PURCHASE"]))
        #expect(result[1].company == "Empty")
        #expect(InstagramParser.parseTopics(bytes(#"{"topics_your_topics":[null,{}, {"string_map_data":{"Name":{"value":"Coding"}}}]}"#)) == ["Coding"])
    }

    @Test func multipartReplacementClearsMissingSources() throws {
        var old = ParticipantData()
        old.facebookLikes = ["stale"]
        old.googleSearches = ["preserved"]
        let zip = try archive([
            ("posts/your_posts_1.json", #"[{"data":[{"post":"first"}]}]"#),
            ("posts/your_posts_2.json", #"[{"data":[{"post":"second"}]}]"#),
            ("__MACOSX/._your_posts_3.json", "not JSON")
        ])
        let result = try ArchiveImporter.scan(zip, platform: .facebook, replacing: old)
        #expect(result.data.facebookPosts == ["first", "second"])
        #expect(result.data.facebookLikes.isEmpty)
        #expect(result.data.googleSearches == ["preserved"])
        #expect(result.status.isPartial)
    }

    @Test func malformedArchiveDoesNotCommit() throws {
        var old = ParticipantData()
        old.facebookPosts = ["original"]
        let zip = try archive([("your_posts_1.json", "[{"), ("your_posts_2.json", "[]")])
        #expect(throws: ArchiveImporter.ImportError.self) {
            try ArchiveImporter.scan(zip, platform: .facebook, replacing: old)
        }
        #expect(old.facebookPosts == ["original"])
    }

    @Test func googleRoutingAndDateWindow() throws {
        let zip = try archive([
            ("Takeout/My Activity/Search/MyActivity.json", #"[{"header":"Search","title":"Searched for recent","time":"2026-01-01T00:00:00Z"},{"header":"Search","title":"Searched for old","time":"2020-01-01T00:00:00Z"}]"#),
            ("Takeout/My Activity/YouTube/MyActivity.json", #"[{"title":"Watched Swift","time":"2026-02-01T00:00:00Z"}]"#)
        ])
        let now = ISO8601DateFormatter().date(from: "2026-09-06T12:00:00Z")!
        let result = try ArchiveImporter.scan(zip, platform: .google, replacing: ParticipantData(), now: now)
        #expect(result.data.googleSearches == ["recent"])
        #expect(result.data.youtubeWatched == ["Watched Swift"])
        #expect(result.status.summary.contains("1 old/undated"))
    }

    @Test func twitterMultipartAndLikesPlural() throws {
        let zip = try archive([
            ("data/tweets.js", #"window.YTD.tweets.part0 = [{"tweet":{"full_text":"one"}}];"#),
            ("data/tweets-part1.js", #"window.YTD.tweets.part1 = [{"tweet":{"full_text":"two"}}];"#),
            ("data/likes.js", #"window.YTD.like.part0 = [{"like":{"fullText":"liked"}}];"#)
        ])
        let result = try ArchiveImporter.scan(zip, platform: .twitter, replacing: ParticipantData())
        #expect(result.data.twitterTweets.count == 2)
        #expect(result.data.twitterLikes == ["liked"])
        #expect(!result.status.isPartial)
    }

    @Test func contextBudgetAndCategoryRetrieval() {
        var data = ParticipantData()
        data.googleSearches = Array(repeating: "coffee", count: 100) + ["university course"]
        data.facebookPosts = [String(repeating: "🧪", count: 10000)]
        data.LinkedInTitle = "Engineer"
        let summary = data.combinedSummary(limit: 1, category: "Education", maxBytes: 900)
        #expect(summary.utf8.count <= 900)
        #expect(summary.contains("university course"))
        #expect(summary.contains("LinkedIn"))
        #expect(data.combinedSummary(limit: -1).isEmpty)
        #expect(data.combinedSummary(maxBytes: 1).utf8.count <= 1)
    }

    @Test @MainActor func resetInvalidatesInFlightGeneration() {
        let state = AppState()
        let oldRevision = state.dataRevision
        state.isLoading = true
        state.loadingMessage = "Generating"
        state.participantData.googleSearchRecords = [GoogleActivity(text: "secret", timestamp: "now")]
        state.resetAll()
        #expect(state.dataRevision != oldRevision)
        #expect(!state.isLoading)
        #expect(state.loadingMessage.isEmpty)
        #expect(state.participantData.googleSearchRecords.isEmpty)
        #expect(PersonaEngine.categories.map(\.title) == ["Purchasing Behaviour", "Education", "Employment", "Economic Categories", "Personality", "Location Categories", "Medical Conditions", "Political Affiliation", "Ethnic Categories", "Religion", "Others"])
    }
    @Test func unrelatedGoogleActivityFilesDoNotBlockImport() throws {
        let zip = try archive([
            ("Takeout/activity-feed.json", "not JSON"),
            ("Takeout/My Activity/Ads/MyActivity.json", "not JSON"),
            ("Takeout/My Activity/Search/MyActivity.json", #"[{"header":"Search","title":"Searched for groceries","time":"2026-08-01T00:00:00Z"}]"#)
        ])
        let now = ISO8601DateFormatter().date(from: "2026-09-06T12:00:00Z")!
        let result = try ArchiveImporter.scan(zip, platform: .google, replacing: ParticipantData(), now: now)
        #expect(result.data.googleSearches == ["groceries"])
    }

    @Test func damagedSupportedGoogleFileStillFails() throws {
        let zip = try archive([("Takeout/My Activity/Search/MyActivity.json", "not JSON")])
        #expect(throws: ArchiveImporter.ImportError.self) {
            try ArchiveImporter.scan(zip, platform: .google, replacing: ParticipantData())
        }
    }

    @Test func instagramFailureExplainsActualCondition() throws {
        let cases: [(String, String, String)] = [
            ("posts.json", "[]", "no your_topics.json"),
            ("your_topics.html", "<html></html>", "HTML"),
            ("your_topics.json", #"{"topics_your_topics":[]}"#, "topics list is empty"),
            ("your_topics.json", #"{"unknown":[]}"#, "structure is not supported")
        ]
        for (name, contents, expected) in cases {
            var old = ParticipantData()
            old.instagramTopics = ["existing"]
            do {
                _ = try ArchiveImporter.scan(archive([(name, contents)]), platform: .instagram, replacing: old)
                Issue.record("Expected import failure")
            } catch {
                #expect(error.localizedDescription.contains(expected))
            }
            #expect(old.instagramTopics == ["existing"])
        }
    }

    @Test func instagramTopicsStillImport() throws {
        let zip = try archive([("ads/your_topics.json", #"{"topics_your_topics":[{"string_map_data":{"Name":{"value":"Food"}}}]}"#)])
        let result = try ArchiveImporter.scan(zip, platform: .instagram, replacing: ParticipantData())
        #expect(result.data.instagramTopics == ["Food"])
    }


    @Test func instagramSearchOnlyExportImportsWithAccurateProvenance() throws {
        let zip = try archive([("logged_information/recent_searches/word_or_phrase_searches.json", #"{"searches_keyword":[null,{"string_map_data":{"Search":{"value":"groceries"}}},{"string_map_data":{"Search":{"value":" "}}}]}"#)])
        var old = ParticipantData()
        old.instagramTopics = ["stale"]
        let result = try ArchiveImporter.scan(zip, platform: .instagram, replacing: old)
        #expect(result.data.instagramTopics.isEmpty)
        #expect(result.data.instagramSearches == ["groceries"])
        #expect(result.data.hasContent)
        #expect(result.data.combinedSummary().contains("Instagram keyword searches"))
        #expect(result.status.isPartial)
    }
}
