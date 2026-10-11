import Foundation
import Testing
import ZIPFoundation
@testable import DigitalReplicaVision

@MainActor
struct OverhaulRegressionTests {
    private func archive(_ files: [(String,String)]) throws -> Archive {
        let archive = try Archive(accessMode:.create)
        for (name,text) in files {
            let data = Data(text.utf8)
            try archive.addEntry(with:name,type:.file,uncompressedSize:Int64(data.count)) { offset,size in
                data.subdata(in:Int(offset)..<Int(offset)+size)
            }
        }
        return archive
    }

    @Test func mixedGoogleFormatsRetainBothProducts() throws {
        let zip = try archive([
            ("Takeout/My Activity/Search/MyActivity.json", #"[{"header":"Search","title":"Searched for bread","time":"2026-09-01T00:00:00Z"}]"#),
            ("Takeout/My Activity/Maps/MyActivity.html", "<div class=\"outer-cell\"><div class=\"content-cell\">Directions to UTS<br>1 Sep 2026, 10:00:00 AEST</div></div>")
        ])
        let now = ISO8601DateFormatter().date(from:"2026-10-01T00:00:00Z")!
        let result = try ArchiveImporter.scan(zip,platform:.google,replacing:ParticipantData(),now:now)
        #expect(result.data.googleSearches == ["bread"])
        #expect(result.data.mapsLocations == ["UTS"])
        #expect(result.data.mapsRecords.first?.timestamp == "2026-09-01T00:00:00Z")
        #expect(result.status.details.contains { $0.contains("retained HTML") })
    }

    @Test func exportedInterestsAreNotInventedFromViewedAds() throws {
        let zip = try archive([("ads_interests.json", #"{"interests":["Books","Books","Cooking"]}"#),
                               ("ads_viewed.json", #"{"ads":[{"title":"Shoes"}]}"#)])
        let result = try ArchiveImporter.scan(zip,platform:.instagram,replacing:ParticipantData())
        #expect(result.data.instagramTopics == ["Books","Cooking"])
        #expect(!result.data.instagramTopics.contains("Shoes"))
        #expect(result.status.details.contains { $0.contains("Not used as interests") })
    }

    @Test func singularTwitterAndLongPostsImport() throws {
        let zip = try archive([("data/tweet.js", #"window.YTD.tweet.part0 = [{"tweet":{"full_text":"short","note_tweet":{"note_tweet_results":{"result":{"text":"Full longer post"}}}}}];"#)])
        let result = try ArchiveImporter.scan(zip,platform:.twitter,replacing:ParticipantData())
        #expect(result.data.twitterTweets == ["Full longer post"])
        #expect(result.status.details.contains { $0.contains("1 tweets") })
    }

    @Test func displayCleansBulletLines() {
        let result = ProfileOutput.display("**1. Media**\n• • Books\n• https://example.com\n- one; two\n• Films")
        #expect(result == "**1. Media**\n• Books\n• Films")
    }

    @Test func groceryScenarioUsesVisibleChoicesAndFallbackReasoning() async {
        #expect(ScenarioType.allCases == [.groceryShopping])
        let steps = await ScenarioStep.generate(profile:PersonaProfile(categories:[]))
        #expect(steps.count == 5)
        #expect(steps[0].reasoning.contains("generic simulated"))
        let shoppingStops = steps.filter { !$0.isCheckout }
        #expect(shoppingStops.count == 4)
        #expect(shoppingStops.allSatisfy { $0.choices.count == 2 })
        #expect(shoppingStops.allSatisfy { $0.displayItems.contains("· $") })
        #expect(steps.last?.isCheckout == true)
        #expect(steps.last?.displayItems.contains("Fresh Produce:") == true)
        #expect(steps.allSatisfy { $0.evidence.isEmpty })
        #expect(steps[0].displayEvidence.contains("general prediction"))
    }

    @Test func groceryEvidenceKeepsOnlyQuotesFromTheProfile() {
        let evidence = "Purchasing Behaviour: 9. Shopping Preferences: Ethical & Fair Trade, Discounts"
        let kept = ScenarioStep.validatedEvidence(["\"Ethical & Fair Trade\"", "Organic food lover", "discounts", "Discounts"], in: evidence)
        #expect(kept == ["Ethical & Fair Trade", "discounts"])
    }
}
