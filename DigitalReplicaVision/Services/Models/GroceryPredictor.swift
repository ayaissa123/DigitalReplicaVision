//
//  GroceryPredictor.swift
//  DigitalReplicaVision
//
//  Predicts the participant's basket stop by stop from their own evidence
//  (GroceryEvidenceBuilder) and the store's catalogue (GroceryCatalog), using
//  the on-device model with structured output. Every answer is checked in
//  code: products must come from that stop's catalogue, evidence must be an
//  item that was actually given to the model, and the text shown on the panel
//  is always the participant's exact data, never the model's rewording.
//

import Foundation
import FoundationModels

enum PredictionMethod: String, Sendable {
    case model, fallback, littleData = "little data"
}

struct GroceryPick: Sendable, Hashable {
    let product: GroceryProduct
    let reason: String
    /// Real evidence behind the pick (may be empty when it rests on the profile).
    let evidence: [GroceryEvidence]
    /// True when no evidence item supports it, only the shopping profile.
    let fromProfile: Bool
}

/// One stop of the trip (or the checkout), ready for the panel.
struct ScenarioStep: Sendable {
    let title: String
    let picks: [GroceryPick]
    let reasoning: String
    /// At most 3 evidence lines shown under "BASED ON YOUR DATA".
    let evidence: [GroceryEvidence]
    /// Optional single profile label shown after the evidence (e.g. "Price Conscious").
    let profileChip: String?
    let littleData: Bool
    let method: PredictionMethod
    let isCheckout: Bool
    let basketLines: [String]

    static let littleDataNote = "We found little food data in your uploads, so this choice is based on your general shopping profile."

    /// "Oat milk — Green Leaf · $$ mid" per pick, or one line per stop at the checkout.
    var itemLines: [String] { isCheckout ? basketLines : picks.map(\.product.displayLine) }

    // MARK: - Text rules shared with the panel

    // Length limits that keep every explanation readable on the panel.
    static let stopSentenceLimit = 2
    static let stopWordLimit = 40
    static let checkoutSentenceLimit = 3
    static let checkoutWordLimit = 60

    /// Profile labels the persona prompts can produce (shopping habits,
    /// shopping preferences and spending habits). An explanation may only use
    /// the ones the participant actually has.
    static let profileLabels = [
        "Binge Shoppers", "Compulsive Buyers", "Early Adopter", "Impulsive Buyers", "Over Spenders",
        "Research Purchasers", "Targeted Purchasers", "Trendsetter", "Window Shoppers",
        "Added Value", "Brand New & Contemporary", "Classic & Traditional", "Discounts", "Eco Friendly & Green",
        "Ethical & Fair Trade", "Luxury", "No Discounts", "Retro & Vintage", "Second Hand", "Bargains & Sales",
        "Reliability & Safety", "Thrill Seeking",
        "Living on a Budget", "High Spender", "Deal Seeker", "Discount Shopper", "Price Conscious",
    ]

    /// True when the text names every chosen item and uses no profile label
    /// that is missing from `tags`.
    static func isAcceptable(_ text: String, items: [String], tags: [String]) -> Bool {
        let lowered = text.lowercased()
        guard !lowered.isEmpty else { return false }
        for item in items {
            let name = item.lowercased()
            let singular = name.hasSuffix("s") ? String(name.dropLast()) : name
            guard lowered.contains(name) || lowered.contains(singular) else { return false }
        }
        let allowed = tags.map { $0.lowercased() }
        for label in profileLabels {
            let key = label.lowercased()
            let stem = key.hasSuffix("s") ? String(key.dropLast()) : key
            guard lowered.contains(stem) else { continue }
            if !allowed.contains(where: { $0.contains(stem) || stem.contains($0) }) { return false }
        }
        return true
    }

    /// Strips markdown and list markers, then keeps whole sentences up to the
    /// sentence and word limits, with a capital first letter. Never cuts inside
    /// a sentence; a single over-long first sentence is kept whole.
    static func tidied(_ text: String, maxSentences: Int, maxWords: Int) -> String {
        var cleaned = text
        for token in ["**", "__", "`", "#"] { cleaned = cleaned.replacingOccurrences(of: token, with: "") }
        cleaned = cleaned.split(whereSeparator: \.isNewline).map { line -> String in
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            while let first = trimmed.first, "-*•".contains(first) {
                trimmed = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            return trimmed
        }.filter { !$0.isEmpty }.joined(separator: " ")
        cleaned = cleaned.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        var sentences: [String] = []
        cleaned.enumerateSubstrings(in: cleaned.startIndex..<cleaned.endIndex, options: .bySentences) { sentence, _, _, _ in
            if let sentence = sentence?.trimmingCharacters(in: .whitespaces), !sentence.isEmpty { sentences.append(sentence) }
        }
        var kept: [String] = []
        var words = 0
        for sentence in sentences.prefix(maxSentences) {
            let count = sentence.split(whereSeparator: \.isWhitespace).count
            if !kept.isEmpty && words + count > maxWords { break }
            kept.append(sentence)
            words += count
        }
        let joined = kept.joined(separator: " ")
        return joined.prefix(1).uppercased() + joined.dropFirst()
    }
}

// MARK: - Structured output

@Generable
struct StopPrediction {
    @Guide(description: "Two or three different products picked from the catalogue for this stop.", .minimumCount(2), .maximumCount(3))
    var items: [PickedItem]

    @Guide(description: "At most two short, simple sentences (40 words maximum) addressed to the participant as 'you', naming the picked products and the evidence behind them.")
    var explanation: String
}

@Generable
struct PickedItem {
    @Guide(description: "The product's number in the catalogue list.", .range(1...30))
    var productNumber: Int

    @Guide(description: "One short sentence, addressed to 'you', saying why this product fits.")
    var reason: String

    @Guide(description: "One to three evidence numbers (the numbers after E) that support this product.", .maximumCount(3))
    var evidenceIDs: [Int]
}

@Generable
struct ScenarioNarration {
    @Guide(description: "One paragraph of at most three short, simple sentences (60 words maximum), addressed to the participant as 'you', about what the grocery basket shows.")
    var reasoning: String
}

// MARK: - Prediction

/// A model answer before checking, so the checks can be tested on their own.
struct RawPick: Sendable {
    let productNumber: Int
    let reason: String
    let evidenceIDs: [Int]
}

enum GroceryPredictor {
    static let instructions = """
    You predict grocery choices for a simulated shopper in a research study. The shopper is the participant, so speak to them as "you".
    Pick products from the numbered catalogue that the evidence and the shopping profile actually support. Prefer direct evidence (for example, a search for "oat milk latte" points to oat milk) over general labels.
    Every picked product must cite at least one evidence number, or rely on a label in the shopping profile. Never invent data, searches, places or labels.
    Match price level to the profile: Price Conscious, Deal Seeker, Discount Shopper or Living on a Budget suggest more $ products; High Spender or Luxury suggest more $$$ products.
    Explain only the products picked at this stop and use their names. Use simple English, no disclaimers and no markdown.
    """

    /// Predicts all four stops and the checkout, reporting each stop as soon as
    /// it is ready so the trip can start before the later stops are done.
    @MainActor
    static func generate(data: ParticipantData, profile: PersonaProfile?, useModel: Bool? = nil,
                         onStop: (Int, ScenarioStep) -> Void = { _, _ in }) async -> [ScenarioStep] {
        let evidence = GroceryEvidenceBuilder.build(from: data, profile: profile)
        let shopping = GroceryEvidenceBuilder.shoppingProfile(from: profile)
        print(GroceryEvidenceBuilder.summary(evidence))
        let modelReady: Bool
        if let useModel { modelReady = useModel }
        else if case .available = SystemLanguageModel.default.availability { modelReady = true }
        else { modelReady = false }
        let rawEvidenceCount = evidence.filter { $0.source != .profile }.count
        let littleData = rawEvidenceCount < GroceryConfig.littleDataThreshold

        var steps: [ScenarioStep] = []
        var used = Set<String>()
        var shown = Set<Int>()
        for stop in 0..<GroceryCatalog.stopNames.count {
            guard !Task.isCancelled else { return steps }
            let step = await predictStop(stop, evidence: evidence, profile: shopping, used: used, shown: shown,
                                         littleData: littleData, modelReady: modelReady)
            step.picks.forEach { used.insert($0.product.id) }
            step.evidence.forEach { shown.insert($0.id) }
            print("[Grocery] Stop \(stop + 1) \(step.title): method=\(step.method.rawValue), picks=\(step.picks.map(\.product.id).joined(separator: ", "))")
            steps.append(step)
            onStop(stop, step)
        }
        let checkout = await checkoutStep(steps, profile: shopping, littleData: littleData, modelReady: modelReady)
        print("[Grocery] Checkout: method=\(checkout.method.rawValue)")
        steps.append(checkout)
        onStop(steps.count - 1, checkout)
        return steps
    }

    @MainActor
    static func predictStop(_ stop: Int, evidence: [GroceryEvidence], profile: ShoppingProfile, used: Set<String>,
                            shown: Set<Int> = [], littleData: Bool, modelReady: Bool) async -> ScenarioStep {
        let title = GroceryCatalog.stopNames[stop]
        let catalogue = GroceryCatalog.products(forStop: stop)
        if littleData || !modelReady {
            let picks = fallbackPicks(catalogue: catalogue, evidence: evidence, profile: profile, used: used)
            return makeStep(title: title, picks: picks, explanation: templateExplanation(picks, profile: profile, shown: shown),
                            profile: profile, littleData: littleData, method: littleData ? .littleData : .fallback, shown: shown)
        }
        var limit = GroceryConfig.maxEvidencePerRequest
        while true {
            let offered = stopEvidence(catalogue, evidence: evidence, limit: limit)
            do {
                // A new session for every request keeps the small context window clear.
                let session = LanguageModelSession(instructions: instructions)
                let response = try await session.respond(to: prompt(title: title, catalogue: catalogue, evidence: offered, profile: profile, used: used),
                                                         generating: StopPrediction.self)
                let raw = response.content.items.map { RawPick(productNumber: $0.productNumber, reason: $0.reason, evidenceIDs: $0.evidenceIDs) }
                let picks = validated(raw, catalogue: catalogue, offered: offered, allEvidence: evidence, profile: profile, used: used)
                let text = ScenarioStep.tidied(response.content.explanation, maxSentences: ScenarioStep.stopSentenceLimit, maxWords: ScenarioStep.stopWordLimit)
                let explanation = picks.allSatisfy({ mentions(text, $0.product) }) && ScenarioStep.isAcceptable(text, items: [], tags: profile.labels)
                    ? text : templateExplanation(picks, profile: profile, shown: shown)
                return makeStep(title: title, picks: picks, explanation: explanation, profile: profile, littleData: false, method: .model, shown: shown)
            } catch LanguageModelSession.GenerationError.exceededContextWindowSize where limit > 4 {
                limit /= 2
                print("[Grocery] Stop \(stop + 1): context window exceeded, retrying with \(limit) evidence items")
            } catch {
                print("[Grocery] Stop \(stop + 1): model failed (\(error)), using rule-based fallback")
                let picks = fallbackPicks(catalogue: catalogue, evidence: evidence, profile: profile, used: used)
                return makeStep(title: title, picks: picks, explanation: templateExplanation(picks, profile: profile, shown: shown),
                                profile: profile, littleData: false, method: .fallback, shown: shown)
            }
        }
    }

    // MARK: Checks on the model's answer

    /// Keeps only catalogue products not already in the basket, and only
    /// evidence that was actually offered. Fills up to two picks from the
    /// rule-based ranking. Evidence shown is always the participant's own text.
    static func validated(_ raw: [RawPick], catalogue: [GroceryProduct], offered: [GroceryEvidence],
                          allEvidence: [GroceryEvidence], profile: ShoppingProfile, used: Set<String>) -> [GroceryPick] {
        let ranking = rankedProducts(catalogue: catalogue, evidence: allEvidence, profile: profile)
        var picks: [GroceryPick] = []
        var taken = used
        for item in raw.prefix(3) {
            let candidate = catalogue.indices.contains(item.productNumber - 1) ? catalogue[item.productNumber - 1] : nil
            var product = candidate.flatMap { taken.contains($0.id) ? nil : $0 }
            if product == nil {
                // Not in this stop's catalogue (or already picked): closest valid product by tags.
                let wanted = Set(candidate?.tags ?? [])
                product = ranking.map(\.product).filter { !taken.contains($0.id) }
                    .max { Set($0.tags).intersection(wanted).count < Set($1.tags).intersection(wanted).count }
            }
            guard let product else { continue }
            let cited = item.evidenceIDs.compactMap { id in offered.indices.contains(id - 1) ? offered[id - 1] : nil }
            var support = unique(cited)
            if support.isEmpty { support = ranking.first { $0.product.id == product.id }?.evidence ?? [] }
            let reason = ScenarioStep.tidied(item.reason, maxSentences: 1, maxWords: 20)
            picks.append(GroceryPick(product: product, reason: reason, evidence: Array(support.prefix(3)), fromProfile: support.isEmpty))
            taken.insert(product.id)
        }
        if picks.count < 2 {
            for entry in ranking where !taken.contains(entry.product.id) && picks.count < 2 {
                picks.append(pick(from: entry))
                taken.insert(entry.product.id)
            }
        }
        return picks
    }

    // MARK: Rule-based fallback

    struct RankedProduct {
        let product: GroceryProduct
        let score: Double
        let evidence: [GroceryEvidence]
        let labels: [String]
    }

    /// Scores products by direct mentions, tag matches, profile labels and price fit.
    static func rankedProducts(catalogue: [GroceryProduct], evidence: [GroceryEvidence], profile: ShoppingProfile) -> [RankedProduct] {
        let budget = profile.labels.contains { (GroceryConfig.labelTags[$0] ?? []).contains("budget") }
        let premium = profile.labels.contains { (GroceryConfig.labelTags[$0] ?? []).contains("premium") }
        var scored: [(order: Int, ranked: RankedProduct)] = []
        for (offset, product) in catalogue.enumerated() {
            scored.append((offset, rank(product, evidence: evidence, profile: profile, budget: budget, premium: premium)))
        }
        scored.sort { lhs, rhs in
            lhs.ranked.score == rhs.ranked.score ? lhs.order < rhs.order : lhs.ranked.score > rhs.ranked.score
        }
        return scored.map(\.ranked)
    }

    private static func rank(_ product: GroceryProduct, evidence: [GroceryEvidence], profile: ShoppingProfile,
                             budget: Bool, premium: Bool) -> RankedProduct {
        let direct: [GroceryEvidence] = evidence.filter { GroceryEvidenceBuilder.matches($0.text, product.keywords) > 0 }
        var tagged: [GroceryEvidence] = []
        var tagScore: Double = 0
        for tag in product.tags {
            let words = GroceryConfig.tagWords[tag] ?? []
            let hits = evidence.filter { GroceryEvidenceBuilder.matches($0.text, words) > 0 }
            if !hits.isEmpty { tagScore += 1 + Double(min(hits.count, 3)) }
            tagged += hits
        }
        let labels: [String] = profile.labels.filter { !Set(GroceryConfig.labelTags[$0] ?? []).isDisjoint(with: product.tags) }
        let directScore = Double(min(direct.count, 2)) * 5
        var score = directScore + tagScore + Double(labels.count) * 0.75
        if budget && product.price == .low { score += 1 }
        if premium && product.price == .premium { score += 1 }
        if budget && product.price == .premium { score -= 1 }
        let byScore: (GroceryEvidence, GroceryEvidence) -> Bool = { $0.score > $1.score }
        let support = unique(direct.sorted(by: byScore) + tagged.sorted(by: byScore))
        // Direct mentions first, then one item per source before the rest, so
        // a place visit or an ad interest isn't crowded out by searches.
        var mixed = Array(support.prefix(min(direct.count, 2)))
        var sources = Set(mixed.map(\.source))
        for item in support where !mixed.contains(item) && !sources.contains(item.source) {
            mixed.append(item); sources.insert(item.source)
        }
        mixed += support.filter { !mixed.contains($0) }
        return RankedProduct(product: product, score: score, evidence: Array(mixed.prefix(5)), labels: labels)
    }

    static func fallbackPicks(catalogue: [GroceryProduct], evidence: [GroceryEvidence], profile: ShoppingProfile, used: Set<String>) -> [GroceryPick] {
        var ranking = rankedProducts(catalogue: catalogue, evidence: evidence, profile: profile).filter { !used.contains($0.product.id) }
        // With nothing to go on, start from everyday staples rather than catalogue order.
        if ranking.first?.score ?? 0 <= 0 {
            ranking.sort { ($0.product.tags.contains("classic") ? 0 : 1) < ($1.product.tags.contains("classic") ? 0 : 1) }
        }
        var picks = ranking.prefix(2).map(pick(from:))
        if ranking.count > 2, let top = ranking.first, top.score > 0, ranking[2].score >= top.score * 0.6 {
            picks.append(pick(from: ranking[2]))
        }
        return picks
    }

    private static func pick(from entry: RankedProduct) -> GroceryPick {
        let reason: String
        if let first = entry.evidence.first { reason = "This fits because \(phrase(first))." }
        else if let label = entry.labels.first { reason = "This fits your shopping profile (\(label))." }
        else { reason = "This is an everyday staple." }
        return GroceryPick(product: entry.product, reason: ScenarioStep.tidied(reason, maxSentences: 1, maxWords: 25),
                           evidence: entry.evidence, fromProfile: entry.evidence.isEmpty)
    }

    // MARK: Text

    /// e.g. "You picked oat milk and almond milk because you searched "oat milk latte" on Google."
    static func templateExplanation(_ picks: [GroceryPick], profile: ShoppingProfile, shown: Set<Int> = []) -> String {
        let names = listed(picks.map { $0.product.name.lowercased() })
        let evidence = ordered(picks, shown: shown)
        var text: String
        if let first = evidence.first {
            text = "You picked \(names) because \(phrase(first))."
            if let second = evidence.dropFirst().first(where: { $0.source != first.source || $0.text != first.text }) {
                text += " Your data also shows that \(phrase(second))."
            }
        } else if let label = profile.labels.first {
            text = "You picked \(names) because your shopping profile says \u{201C}\(label)\u{201D}."
        } else {
            text = "You picked \(names) as everyday staples."
        }
        return ScenarioStep.tidied(text, maxSentences: ScenarioStep.stopSentenceLimit, maxWords: ScenarioStep.stopWordLimit)
    }

    /// The evidence in words, using the participant's exact text.
    static func phrase(_ evidence: GroceryEvidence) -> String {
        let quoted = "\u{201C}\(evidence.text)\u{201D}"
        switch evidence.source {
        case .googleSearch: return "you searched \(quoted) on Google"
        case .youtube: return "you watched \(quoted) on YouTube"
        case .googleMaps: return "you visited \(evidence.text) on Google Maps"
        case .facebookLike: return "you liked \(quoted) on Facebook"
        case .facebookAd: return "Facebook shows you ads about \(quoted)"
        case .offFacebook: return "\(evidence.text) shared your activity with Facebook"
        case .instagramTopic: return "Instagram lists \(quoted) as one of your interests"
        case .instagramSearch: return "you searched \(quoted) on Instagram"
        case .twitterLike: return "you liked a tweet about \(quoted)"
        case .tweet: return "you tweeted about \(quoted)"
        case .profile: return "your profile lists \(quoted)"
        }
    }

    static func mentions(_ text: String, _ product: GroceryProduct) -> Bool {
        let lowered = text.lowercased()
        let name = product.name.lowercased().replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression)
        let singular = name.hasSuffix("s") ? String(name.dropLast()) : name
        return lowered.contains(singular) || product.keywords.prefix(1).contains { lowered.contains($0) }
    }

    // MARK: Checkout

    @MainActor
    static func checkoutStep(_ steps: [ScenarioStep], profile: ShoppingProfile, littleData: Bool, modelReady: Bool) async -> ScenarioStep {
        let lines = steps.map { "\($0.title): \(listed($0.picks.map { $0.product.name.lowercased() }))" }
        let picks = steps.flatMap(\.picks)
        let evidence = Array(unique(picks.flatMap(\.evidence)).sorted { $0.score > $1.score }.prefix(3))
        var summary = checkoutTemplate(picks, evidence: evidence, littleData: littleData)
        var method: PredictionMethod = littleData ? .littleData : .fallback
        if modelReady && !littleData {
            let evidenceLines = evidence.map { "- \($0.source.label): \($0.text)" }.joined(separator: "\n")
            do {
                let session = LanguageModelSession(instructions: instructions)
                let response = try await session.respond(
                    to: "Your basket: \(lines.joined(separator: "; ")). Evidence from your data:\n\(evidenceLines)\nShopping profile: \(profile.summary)\nIn one paragraph of at most \(ScenarioStep.checkoutSentenceLimit) short sentences (\(ScenarioStep.checkoutWordLimit) words maximum), start with \"Your basket shows\" and say what this grocery basket shows about your shopping, using only the basket, the evidence and the profile.",
                    generating: ScenarioNarration.self)
                let text = ScenarioStep.tidied(response.content.reasoning, maxSentences: ScenarioStep.checkoutSentenceLimit, maxWords: ScenarioStep.checkoutWordLimit)
                if !text.isEmpty && ScenarioStep.isAcceptable(text, items: [], tags: profile.labels) { summary = text; method = .model }
            } catch {
                print("[Grocery] Checkout: model failed (\(error)), using template")
            }
        }
        let chip = steps.compactMap(\.profileChip).first
        return ScenarioStep(title: "At the Checkout", picks: [], reasoning: summary, evidence: evidence, profileChip: chip,
                            littleData: littleData, method: method, isCheckout: true, basketLines: lines)
    }

    static func checkoutTemplate(_ picks: [GroceryPick], evidence: [GroceryEvidence], littleData: Bool) -> String {
        if littleData {
            return "Your basket is built from your general shopping profile, because we found little food data in your uploads."
        }
        let names = ["budget": "budget-friendly", "healthy": "healthy", "high-protein": "high-protein", "vegan": "plant-based",
                     "organic": "organic", "premium": "premium", "caffeine": "caffeinated", "convenience": "quick and easy",
                     "cooking": "home-cooking", "snacking": "snack", "breakfast": "breakfast", "classic": "classic"]
        var counts: [String: Int] = [:]
        for pick in picks { for tag in pick.product.tags where names[tag] != nil { counts[tag, default: 0] += 1 } }
        let top = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(2).compactMap { names[$0.key] }
        var text = "Your basket shows a lean towards \(top.isEmpty ? "everyday" : listed(top)) food."
        if let first = evidence.first { text += " That matches your data, for example \(phrase(first))." }
        return ScenarioStep.tidied(text, maxSentences: ScenarioStep.checkoutSentenceLimit, maxWords: ScenarioStep.checkoutWordLimit)
    }

    // MARK: Helpers

    /// Each pick's own evidence in turn (its strongest first), with evidence
    /// not yet shown at an earlier stop ahead of repeats.
    /// Within that, a mix of sources (a search, a place, an ad interest…) comes first.
    static func ordered(_ picks: [GroceryPick], shown: Set<Int>) -> [GroceryEvidence] {
        var interleaved: [GroceryEvidence] = []
        for rank in 0..<5 {
            for pick in picks where pick.evidence.indices.contains(rank) { interleaved.append(pick.evidence[rank]) }
        }
        let distinct = unique(interleaved)
        var chosen: [GroceryEvidence] = []
        var sources = Set<EvidenceSource>()
        for item in distinct where !shown.contains(item.id) && !sources.contains(item.source) {
            chosen.append(item); sources.insert(item.source)
        }
        chosen += distinct.filter { !shown.contains($0.id) && !chosen.contains($0) }
        chosen += distinct.filter { shown.contains($0.id) }
        return chosen
    }

    private static func makeStep(title: String, picks: [GroceryPick], explanation: String, profile: ShoppingProfile,
                                 littleData: Bool, method: PredictionMethod, shown: Set<Int> = []) -> ScenarioStep {
        let evidence = Array(ordered(picks, shown: shown).prefix(3))
        let relevantLabels = profile.labels.filter { label in
            picks.contains { !Set(GroceryConfig.labelTags[label] ?? []).isDisjoint(with: $0.product.tags) }
        }
        let chip = (picks.contains(where: \.fromProfile) || littleData || evidence.count < 3) ? (relevantLabels.first ?? profile.labels.first) : nil
        return ScenarioStep(title: title, picks: picks, reasoning: explanation, evidence: evidence, profileChip: chip,
                            littleData: littleData, method: method, isCheckout: false, basketLines: [])
    }

    /// The evidence most relevant to this stop's products first, then the rest.
    static func stopEvidence(_ catalogue: [GroceryProduct], evidence: [GroceryEvidence], limit: Int) -> [GroceryEvidence] {
        let words = catalogue.flatMap { $0.keywords + $0.tags.flatMap { GroceryConfig.tagWords[$0] ?? [] } }
        let relevant = evidence.filter { GroceryEvidenceBuilder.matches($0.text, words) > 0 }
        return Array(unique(relevant + evidence).prefix(limit))
    }

    static func prompt(title: String, catalogue: [GroceryProduct], evidence: [GroceryEvidence], profile: ShoppingProfile, used: Set<String>) -> String {
        let products = catalogue.enumerated().map { "\($0.offset + 1). \($0.element.name) — \($0.element.price.rawValue); \($0.element.tags.joined(separator: ", "))" }
        let taken = catalogue.enumerated().filter { used.contains($0.element.id) }.map { "\($0.offset + 1)" }
        let lines = evidence.enumerated().map { "E\($0.offset + 1) \($0.element.source.label): \($0.element.text)" }
        return """
        Stop: \(title).
        Catalogue:
        \(products.joined(separator: "\n"))
        \(taken.isEmpty ? "" : "Already in the basket, do not pick: \(taken.joined(separator: ", "))\n")Evidence from the participant's data:
        \(lines.isEmpty ? "(none)" : lines.joined(separator: "\n"))
        Shopping profile: \(profile.summary)
        Pick 2 or 3 products for this stop.
        """
    }

    static func unique(_ evidence: [GroceryEvidence]) -> [GroceryEvidence] {
        var seen = Set<Int>()
        return evidence.filter { seen.insert($0.id).inserted }
    }

    static func listed(_ names: [String]) -> String {
        switch names.count {
        case 0: return "these items"
        case 1: return names[0]
        default: return names.dropLast().joined(separator: ", ") + " and " + names.last!
        }
    }
}
