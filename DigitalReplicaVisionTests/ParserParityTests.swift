//
//  ParserParityTests.swift
//  DigitalReplicaVisionTests
//
//  Checks the Swift parsers against the shape of the original project's
//  Python parser output, using the same sample-data structures shipped in
//  privacy-persona/sample data.
//

import Testing
import Foundation
@testable import DigitalReplicaVision

@MainActor
struct ParserParityTests {

    // MARK: - Google

    @Test func youTubeHeaderIsMatchedCaseSensitively() throws {
        // The real Takeout header is "YouTube" (capital T). Regression test
        // for the earlier "Youtube" bug that silently matched zero entries.
        let json = """
        [
          {"header":"YouTube","title":"Watched Enter Sandman (Remastered)",
           "subtitles":[{"name":"Metallica"}],"time":"2024-12-02T20:12:42.000Z"},
          {"header":"YouTube","title":"https://www.youtube.com/watch?v=removed",
           "time":"2024-12-01T00:00:00.000Z"}
        ]
        """.data(using: .utf8)!

        let videos = GoogleParser.parseYoutube(json)
        #expect(videos == ["Watched Enter Sandman (Remastered)"])   // URL-only title dropped, prefix kept
    }

    @Test func searchStripsPrefixAndDropsNoiseRows() throws {
        let json = """
        [
          {"header":"Search","title":"Searched for officeworks photo printing"},
          {"header":"Search","title":"Visited Google Search"},
          {"header":"Search","title":"1 notification"},
          {"header":"YouTube","title":"Watched something"}
        ]
        """.data(using: .utf8)!

        #expect(GoogleParser.parseSearches(json) == ["officeworks photo printing"])
    }

    @Test func mapsNormalisesTitlePrefixes() throws {
        let json = """
        [
          {"header":"Maps","title":"Directions to 428 George St, Sydney NSW 2000"},
          {"header":"Maps","title":"Explored on Google Maps"},
          {"header":"Maps","title":"Searched for Sydney Opera House"},
          {"header":"Maps","title":"428 George St"}
        ]
        """.data(using: .utf8)!

        #expect(GoogleParser.parseMaps(json) == [
            "428 George St, Sydney NSW 2000",
            "Explored",
            "Sydney Opera House",
            "428 George St"
        ])
    }

    // MARK: - Twitter

    @Test func twitterStripsJSWrapper() throws {
        let js = """
        window.YTD.tweets.part0 = [
          {"tweet":{"full_text":"What a wonderful day!","id":"1"}},
          {"tweet":{"full_text":"second tweet","id":"2"}}
        ];
        """.data(using: .utf8)!

        #expect(TwitterParser.parseTweets(js) == ["What a wonderful day!", "second tweet"])
    }

    @Test func twitterLikesUseFullTextKey() throws {
        let js = """
        window.YTD.like.part0 = [
          {"like":{"tweetId":"1","fullText":"a liked tweet"}}
        ]
        """.data(using: .utf8)!

        #expect(TwitterParser.parseLikes(js) == ["a liked tweet"])
    }

    // MARK: - Facebook

    @Test func facebookLikesExtractTargetFromTitle() throws {
        let json = """
        [
          {"data":[{"reaction":{"reaction":"LIKE","actor":"John Smith"}}],
           "title":"John Smith likes Jason Statham's post."},
          {"data":[{"reaction":{"reaction":"ANGRY","actor":"John Smith"}}],
           "title":"John Smith reacted to a post."}
        ]
        """.data(using: .utf8)!

        #expect(FacebookParser.parseLikes(json) == ["Jason Statham's post."])
    }

    // MARK: - LinkedIn

    @Test func linkedInArchivePullsRolesAndSkills() throws {
        let profile = "First Name,Last Name,Headline,Summary,Industry\nJohn,Smith,My Headline,My Summary,Technology\n"
        let positions = "Company Name,Title,Started On\nAcme,Engineer,Jan-24\nGlobex,Intern,Jan-23\n"
        let skills = "Name\nSwift\nPython\n"

        let summary = LinkedInParser.parseArchive([
            "profile.csv": profile.data(using: .utf8)!,
            "positions.csv": positions.data(using: .utf8)!,
            "skills.csv": skills.data(using: .utf8)!
        ])

        #expect(summary.contains("Headline: My Headline"))
        #expect(summary.contains("Engineer at Acme"))
        #expect(summary.contains("Swift, Python"))
    }

    // MARK: - Combined summary

    @Test func combinedSummaryFrequencyRanksRepeatedItems() throws {
        var data = ParticipantData()
        data.googleSearches = ["coffee", "coffee", "coffee", "tax return", "gym"]
        let summary = data.combinedSummary()

        #expect(summary.contains("coffee (\u{00D7}3)"))
        #expect(summary.contains("Google searches [5 total"))
    }
}
