import Foundation
import Testing
@testable import DigitalReplicaVision

@MainActor
struct GroceryContextTests {
    @Test @MainActor func predictionsMatchPersonalityPy() {
        #expect(PersonaEngine.categories.count == 11)
        #expect(PersonaEngine.predictions.count == 16)
        let names = Set(PersonaEngine.predictions.map(\.name))
        #expect(names.count == 16)
        #expect(Set(PersonaEngine.categories.flatMap(\.predictions)) == names)
        #expect(PersonaEngine.categories.first?.predictions == ["product", "shop", "shoppingHabit", "shoppingPreference"])
        #expect(PersonaEngine.categories.last?.predictions == ["financial", "substance", "vaccine"])
        let product = PersonaEngine.predictions.first { $0.name == "product" }!
        #expect(product.userContent.hasSuffix("Start your response with \"Products:\n\n\""))
    }

    @Test @MainActor func sourceSelectionFollowsPersonalityPy() {
        var data = ParticipantData()
        data.youtubeWatched = ["video"]
        #expect(PersonaEngine.entries(for: .search, in: data) == ["video"])
        #expect(PersonaEngine.entries(for: .maps, in: data) == ["video"])
        data.googleSearches = ["query", "query"]
        #expect(PersonaEngine.entries(for: .search, in: data) == ["query", "query"])
        #expect(PersonaEngine.entries(for: .maps, in: data) == ["query", "query"])
        data.mapsLocations = ["Bondi Beach"]
        #expect(PersonaEngine.entries(for: .maps, in: data) == ["Bondi Beach"])
        var other = ParticipantData()
        other.facebookLikes = ["Coles"]
        #expect(PersonaEngine.entries(for: .search, in: other) == ["Coles"])
    }

    @MainActor @Test func groceryEvidenceSurvivesLargeUnrelatedHistory() {
        var data = ParticipantData()
        data.googleSearches = Array(repeating:"unrelated programming",count:500) + ["organic grocery food", "organic grocery food"]
        data.twitterTweets = [String(repeating:"Long unrelated post ",count:3000)]
        data.mapsLocations = ["Directions to Woolworths"]
        let summary = data.combinedSummary(maxBytes:100000)
        #expect(summary.count < 3000)
        #expect(summary.utf8.count < 3000)
        #expect(summary.contains("502 total"))
        #expect(summary.contains("organic grocery food (×2)"))
        #expect(summary.contains("Woolworths"))
        let food = summary.range(of:"organic grocery food")
        let noise = summary.range(of:"unrelated programming")
        #expect(food != nil)
        if let food, let noise { #expect(food.lowerBound < noise.lowerBound) }
    }
}
