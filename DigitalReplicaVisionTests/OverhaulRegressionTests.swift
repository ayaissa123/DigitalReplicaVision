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

    @Test func groceryTextIsTidiedAtSentenceBoundaries() {
        let raw = "**You** prefer value. # You like fair-trade goods.\n- You buy staples weekly. You also shop on special."
        #expect(ScenarioStep.tidied(raw, maxSentences: 2, maxWords: 40) == "You prefer value. You like fair-trade goods.")
        // The word limit drops whole trailing sentences, never part of one.
        #expect(ScenarioStep.tidied("One two three four. Five six seven eight.", maxSentences: 3, maxWords: 6) == "One two three four.")
        #expect(ScenarioStep.tidied("   ", maxSentences: 2, maxWords: 40).isEmpty)
    }

    @Test func storePathKeepsClearOfShelvesShoppersAndTheReplica() {
        #expect(StorePathCheck.warnings(turnStyle: .smooth).isEmpty)
        #expect(StorePathCheck.warnings(turnStyle: .fade).isEmpty)
        #expect(StorePath.stops.map(\.name) == ["Fresh Produce", "Dairy & Health", "Pantry Snacks", "Drinks", "At the Checkout"])
    }

    @Test func viewTurnsNoFasterThanThirtyDegreesPerSecond() {
        var motion = GroceryTripMotion(turnStyle: .smooth)
        let dt: Float = 1 / 60
        var fastest: Float = 0
        for stop in StorePath.stops {
            motion.begin(stop)
            var previous = motion.viewer.yaw
            while !motion.isFinished {
                motion.step(dt)
                fastest = max(fastest, abs(GroceryTripMotion.angleDifference(motion.viewer.yaw, previous)) / dt)
                previous = motion.viewer.yaw
            }
        }
        #expect(fastest <= degrees(30.5))
    }

    @Test func groceryExplanationsMustNameItemsAndOnlyTaggedLabels() {
        #expect(ScenarioStep.isAcceptable("You like crackers and nuts because you look for discounts.", items: ["Crackers", "Nuts"], tags: ["Discounts"]))
        // Wrong items for the stop.
        #expect(!ScenarioStep.isAcceptable("You prefer baked goods and drink mixes.", items: ["Crackers", "Nuts"], tags: ["Discounts"]))
        // A profile label that is not one of the stop's tags.
        #expect(!ScenarioStep.isAcceptable("As a Trendsetter, you chose crackers and nuts.", items: ["Crackers", "Nuts"], tags: ["Discounts", "Classic & Traditional"]))
        #expect(ScenarioStep.templateReason(items: ["Crackers", "Nuts"], tags: ["Discounts"]) == "Your replica chose crackers and nuts because your data mentions \"Discounts\".")
        #expect(ScenarioStep.tidied("you likely choose apples.", maxSentences: 2, maxWords: 40) == "You likely choose apples.")
    }

    @Test func medicalConditionsShowCleanHeadingsAndHealthLabelsOnly() {
        let raw = """
        • **1. Physical Conditons**
        • Lunges: Techniques, Benefits, and More - Verywell Fit
        • Quality Inn Lebanon Pool: Pictures & Reviews - Tripadvisor
        • Lower back pain
        • Iron deficiency - Healthdirect
        • 2. Mental Conditions**
        • PESTLE Analysis Example | 6 Real-World Companies + Free Guide
        • Stress and anxiety
        """
        let result = ProfileOutput.normalised(raw, category: "Medical Conditions")
        #expect(result == "**1. Physical Conditions**\n• Lower back pain\n• Iron deficiency\n\n**2. Mental Conditions**\n• Stress and anxiety")
    }

    @Test func locationsAppearOnceAndEmptyCategoriesSaySo() {
        let raw = """
        Location Categories:
        **1. Buildings and Structures**
        • Unit 16 Level 3/15 Bidjigal Rd, Arncliffe NSW 2205
        **6. Food and Beverages**
        • Unit 16 Level 3/15 Bidjigal Rd, Arncliffe NSW 2205
        • Bourke Street Bakery
        **9. Retail**
        • Westfield Hurstville
        • Unit 16 Level 3/15 Bidjigal Rd, Arncliffe NSW 2205
        """
        let result = ProfileOutput.normalised(raw, category: "Location Categories")
        #expect(!result.contains("Location Categories:"))
        #expect(result.components(separatedBy: "Bidjigal Rd").count == 2)
        #expect(result.hasPrefix("**1. Buildings and Structures**\n• Unit 16 Level 3/15 Bidjigal Rd, Arncliffe NSW 2205"))
        #expect(result.contains("**6. Food and Beverages**\n• Bourke Street Bakery\n\n"))
        #expect(result.contains("**2. Businesses and Services**\n• No locations found"))
        #expect(result.components(separatedBy: "**").count == 23)
    }

    @Test func profileItemsLoseStrayNumbersAndMarkdown() {
        let raw = "Products:\n**1. Fashion and apparel**\n• 1. H&M AU\n• **Uniqlo**\n**2. Income:** $80,000 – $120,000"
        #expect(ProfileOutput.normalised(raw) == "**1. Fashion and apparel**\n• H&M AU\n• Uniqlo\n\n**2. Income**\n• $80,000 – $120,000")
    }

    @Test func mapsPlacesReachTheModelOnceEach() {
        let places = ["Home St", "Explored", "Viewed Bondi Beach", "Home St", "Bondi Beach", "Home St", "Westfield"]
        #expect(PersonaEngine.distinctPlaces(places) == ["Home St", "Bondi Beach", "Westfield"])
    }

    @Test func groceryPanelUsesStepWordingAndPlainItemLines() async {
        let steps = await ScenarioStep.generate(profile:PersonaProfile(categories:[]))
        let first = GroceryPanelContent(step: steps[0], stepIndex: 0, stepCount: steps.count)
        #expect(first.itemsHeading == "ITEMS CHOSEN" && first.reasonHeading == "WHY THESE ITEMS")
        #expect(first.items.count == 2 && first.items.allSatisfy { !$0.hasPrefix("•") })
        let checkout = GroceryPanelContent(step: steps[4], stepIndex: 4, stepCount: steps.count)
        #expect(checkout.stepNumber == 5 && checkout.stepCount == 5)
        #expect(checkout.reasonHeading == "WHAT THIS BASKET SUGGESTS")
        #expect(checkout.items.first?.hasPrefix("Fresh Produce:") == true)
    }
}
