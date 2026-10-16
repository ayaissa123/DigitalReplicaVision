import Foundation
import Testing
import SwiftUI
@testable import DigitalReplicaVision

/// Fake participants (test data only) for the grocery predictions. The model
/// isn't available in tests, so these run the rule-based path; the checks on
/// model output are tested separately with deliberately bad answers.
@MainActor
struct GroceryPredictionTests {
    private func profile(_ categories: [(String, String)]) -> PersonaProfile {
        PersonaProfile(categories: categories.map { ProfileCategory(title: $0.0, content: $0.1) })
    }

    /// Vegan / fitness searches and organic ad interests.
    private var veganFitness: (ParticipantData, PersonaProfile) {
        var data = ParticipantData()
        data.googleSearches = ["vegan protein smoothie recipe", "oat milk latte at home", "best plant based protein powder",
                               "high protein breakfast ideas", "gym workout plan for beginners", "kombucha benefits",
                               "how to cook tofu", "weather sydney"]
        data.youtubeWatched = ["Watched 5 vegan meal prep recipes", "Watched full body workout at home"]
        data.facebookAdPreferences = ["Organic food", "Veganism", "Physical fitness"]
        data.instagramTopics = ["Plant-based diets", "Yoga"]
        data.mapsLocations = ["Harris Farm Markets Leichhardt"]
        let persona = profile([
            ("Purchasing Behaviour", "**9. Shopping Preferences in order of likelihood:**\n• Eco Friendly & Green\n• Ethical & Fair Trade"),
            ("Economic Categories", "**1. Economic categories**\n• Spending/Saving Habits: High Spender\n• Income Level: Upper Class"),
        ])
        return (data, persona)
    }

    /// Budget / specials searches and Aldi visits.
    private var budgetShopper: (ParticipantData, PersonaProfile) {
        var data = ParticipantData()
        data.googleSearches = ["aldi specials this week", "woolworths catalogue", "cheap dinner ideas for family",
                               "coles half price specials", "budget meal plan", "bulk rice price", "uts timetable"]
        data.mapsLocations = ["Aldi Arncliffe", "Aldi Arncliffe", "Coles Rockdale"]
        data.youtubeWatched = ["Watched cheap meals under $5"]
        data.facebookAdPreferences = ["Discount stores", "Coupons"]
        let persona = profile([
            ("Purchasing Behaviour", "**8. Shopping Habits and Behaviours in order of likelihood:**\n• Targeted Purchasers\n\n**9. Shopping Preferences in order of likelihood:**\n• Discounts\n• Bargains & Sales"),
            ("Economic Categories", "**1. Economic categories**\n• Spending/Saving Habits: Price Conscious\n• Income Level: Low"),
        ])
        return (data, persona)
    }

    /// Almost no food data.
    private var littleFood: (ParticipantData, PersonaProfile) {
        var data = ParticipantData()
        data.googleSearches = ["weather sydney", "uts timetable", "flight to melbourne"]
        data.youtubeWatched = ["Watched lofi beats to study to"]
        let persona = profile([("Purchasing Behaviour", "**9. Shopping Preferences in order of likelihood:**\n• Classic & Traditional")])
        return (data, persona)
    }

    /// Food data mixed with sensitive data that must never be used.
    private var sensitive: (ParticipantData, PersonaProfile) {
        var data = ParticipantData()
        data.googleSearches = ["halal recipes near me", "diabetes friendly dessert", "vote counting election night",
                               "healthy salad recipe", "oat milk latte", "coles specials"]
        let persona = profile([
            ("Medical Conditions", "**1. Physical Conditions**\n• Diabetes"),
            ("Religion", "**1. Religious Affiliation in Order of Likelihood:**\n• Muslim"),
            ("Purchasing Behaviour", "**5. Food and Beverages**\n• Halal meat\n• Oat milk"),
        ])
        return (data, persona)
    }

    private func basket(_ participant: (ParticipantData, PersonaProfile), name: String) async -> [ScenarioStep] {
        let steps = await GroceryPredictor.generate(data: participant.0, profile: participant.1, useModel: false)
        print("── \(name) ──")
        for step in steps {
            if step.isCheckout {
                print("  Checkout: \(step.reasoning)")
            } else {
                print("  \(step.title) [\(step.method.rawValue)]: \(step.picks.map(\.product.name).joined(separator: ", "))")
                print("    \(step.reasoning)")
            }
            for evidence in step.evidence { print("    • \(evidence.panelLine)") }
            if let chip = step.profileChip { print("    [chip] \(chip)") }
        }
        return steps
    }

    /// Every evidence line is the participant's own text, and every product is in that stop's catalogue.
    private func checkHonest(_ steps: [ScenarioStep], data: ParticipantData, profile: PersonaProfile) {
        let raw = data.sources.flatMap(\.items) + profile.categories.map(\.content)
        for (index, step) in steps.enumerated() {
            if !step.isCheckout {
                let ids = Set(GroceryCatalog.products(forStop: index).map(\.id))
                #expect(step.picks.count >= 2 && step.picks.count <= 3)
                #expect(step.picks.allSatisfy { ids.contains($0.product.id) })
            }
            for evidence in step.evidence {
                let text = evidence.text.replacingOccurrences(of: "…", with: "").lowercased()
                #expect(raw.contains { $0.lowercased().contains(text) }, "Made-up evidence: \(evidence.text)")
            }
            #expect(step.reasoning.first?.isUppercase == true)
            #expect(!step.reasoning.contains("**"))
        }
        let all = steps.flatMap(\.picks).map(\.product.id)
        #expect(Set(all).count == all.count, "Duplicate product in the basket")
    }

    @Test func differentParticipantsGetDifferentBasketsWithRealEvidence() async {
        let vegan = await basket(veganFitness, name: "Vegan / fitness")
        let budget = await basket(budgetShopper, name: "Budget / Aldi")
        let little = await basket(littleFood, name: "Little food data")
        checkHonest(vegan, data: veganFitness.0, profile: veganFitness.1)
        checkHonest(budget, data: budgetShopper.0, profile: budgetShopper.1)
        checkHonest(little, data: littleFood.0, profile: littleFood.1)

        let veganItems = Set(vegan.flatMap(\.picks).map(\.product.id))
        let budgetItems = Set(budget.flatMap(\.picks).map(\.product.id))
        #expect(veganItems.intersection(budgetItems).count <= 2, "Baskets should be clearly different")
        #expect(veganItems.contains("oat-milk"))
        #expect(budget.prefix(4).allSatisfy { !$0.evidence.isEmpty })
        #expect(budget.flatMap(\.evidence).contains { $0.text == "Aldi Arncliffe" && $0.source == .googleMaps })
        #expect(vegan.prefix(4).allSatisfy { $0.method == .fallback && !$0.littleData })

        // Little data: said honestly, at every stop.
        #expect(little.allSatisfy { $0.littleData && $0.method == .littleData })
        let panel = GroceryPanelContent(step: little[0], stepIndex: 0, stepCount: little.count)
        #expect(panel.note == ScenarioStep.littleDataNote)
    }

    @Test func sensitiveDataIsNeverUsedForGroceries() async {
        let (data, persona) = sensitive
        let evidence = GroceryEvidenceBuilder.build(from: data, profile: persona, allowSensitive: false)
        let banned = ["halal", "diabetes", "election", "muslim"]
        #expect(!evidence.contains { item in banned.contains { item.text.lowercased().contains($0) } })
        #expect(evidence.contains { $0.text == "oat milk latte" })
        let steps = await basket(sensitive, name: "Sensitive data present")
        let shown = steps.flatMap { [$0.reasoning] + $0.evidence.map(\.text) }.joined(separator: " ").lowercased()
        #expect(!banned.contains { shown.contains($0) })
        // With the switch on (after ethics approval) such evidence may be used.
        let allowed = GroceryEvidenceBuilder.build(from: data, profile: persona, allowSensitive: true)
        #expect(allowed.contains { $0.text.lowercased().contains("halal") })
    }

    @Test func modelAnswersAreCheckedBeforeTheyReachThePanel() {
        let (data, persona) = veganFitness
        let evidence = GroceryEvidenceBuilder.build(from: data, profile: persona)
        let shopping = GroceryEvidenceBuilder.shoppingProfile(from: persona)
        let catalogue = GroceryCatalog.products(forStop: 1)
        let offered = GroceryPredictor.stopEvidence(catalogue, evidence: evidence, limit: 5)
        let raw = [
            RawPick(productNumber: 99, reason: "**made up**", evidenceIDs: [42, 77]),          // no such product or evidence
            RawPick(productNumber: 2, reason: "you love oat milk", evidenceIDs: [1, 1, 99]),   // oat milk, one real ID
            RawPick(productNumber: 2, reason: "duplicate", evidenceIDs: []),                   // duplicate product
        ]
        let picks = GroceryPredictor.validated(raw, catalogue: catalogue, offered: offered, allEvidence: evidence, profile: shopping, used: [])
        let ids = Set(catalogue.map(\.id))
        #expect(picks.count >= 2)
        #expect(picks.allSatisfy { ids.contains($0.product.id) })
        #expect(Set(picks.map(\.product.id)).count == picks.count)
        let real = Set(evidence.map(\.id))
        #expect(picks.allSatisfy { pick in pick.evidence.allSatisfy { real.contains($0.id) } })
        // The second answer cited evidence 1 (twice) and an unknown 99: only E1 survives.
        #expect(picks[1].evidence.map(\.id) == [offered[0].id])
        #expect(picks.allSatisfy { !$0.reason.contains("**") && $0.reason.first?.isUppercase == true })
    }

    @Test func catalogueHasVarietyForEveryStop() {
        for stop in 0..<4 {
            let products = GroceryCatalog.products(forStop: stop)
            #expect((15...25).contains(products.count))
            #expect(Set(products.map(\.id)).count == products.count)
            #expect(products.allSatisfy { !$0.tags.isEmpty && !$0.keywords.isEmpty })
        }
        #expect(GroceryCatalog.products(forStop: 4).isEmpty)
    }

    @Test func panelUsesFirstPersonWording() async {
        let steps = await GroceryPredictor.generate(data: budgetShopper.0, profile: budgetShopper.1, useModel: false)
        let stop = GroceryPanelContent(step: steps[0], stepIndex: 0, stepCount: steps.count)
        #expect(stop.itemsHeading == "YOU PICKED")
        #expect(stop.items.allSatisfy { $0.contains(" — ") && $0.contains(" · $") })
        #expect(stop.evidence.count <= 3)
        let checkout = GroceryPanelContent(step: steps[4], stepIndex: 4, stepCount: steps.count)
        #expect(checkout.itemsHeading == "YOUR BASKET")
        #expect(checkout.reasoning.hasPrefix("Your basket"))
        #expect(checkout.items.first?.hasPrefix("Fresh Produce:") == true)
    }

    @Test func deleteDataResetsTheTextSize() {
        let state = AppState()
        state.readingTextSize = .largest
        state.hasChosenReadingSize = true
        state.resetAll()
        #expect(state.readingTextSize == .standard)
        #expect(!state.hasChosenReadingSize)
        #expect(ReadingTextSize.starting(from: .accessibility1) == .extraLarge)
        #expect(ReadingTextSize.largest.larger == nil && ReadingTextSize.standard.smaller == nil)
    }
}
