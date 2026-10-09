import Foundation
import Testing
import simd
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

    @Test func joystickStopsInsideDeadZoneAndCapsSpeed() {
        #expect(StoreNavigation.joystick([0.01,0]) == .zero)
        #expect(abs(simd_length(StoreNavigation.joystick([2,2]))-1) < 0.001)
    }

    @Test func sweptCartCannotTunnelAndSlidesAlongShelf() {
        let wall = StoreObstacle(center:[0,-3],halfSize:[2,0.02])
        let stopped = StoreNavigation.move(from:[0,0],delta:[0,-10],obstacles:[wall])
        #expect(stopped.y > -1.9)
        let side = StoreObstacle(center:[1,-2],halfSize:[0.2,2])
        let slid = StoreNavigation.move(from:[0,0],delta:[2,-1],obstacles:[side])
        #expect(slid.x < 0.5)
        #expect(slid.y < -0.9)
    }

    @Test func emptyProfileUsesExplicitGenericSteps() async {
        let steps = await ScenarioStep.generate(for:.groceryShopping,profile:PersonaProfile(categories:[]))
        #expect(steps.count == 5)
        #expect(steps[0].reasoning.contains("generic demonstration"))
        #expect(steps[0].productEntityName == ScenarioStep.catalog(for:.groceryShopping)[0][0].entity)
    }

    @Test func roomBoundsAndCatalogsAreConsistent() {
        let bounded = StoreNavigation.move(from:[0,0],delta:[100,0],obstacles:[])
        #expect(bounded.x < 7.1)
        for scenario in ScenarioType.allCases {
            #expect(ScenarioStep.titles(for:scenario).count == 5)
            let catalog = ScenarioStep.catalog(for:scenario)
            #expect(catalog.count == 4)
            #expect(catalog.allSatisfy { $0.count == 3 })
            #expect(Set(catalog.flatMap { $0.map(\.entity) }).count == 12)
        }
    }
}
