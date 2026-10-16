//
//  GroceryEvidence.swift
//  DigitalReplicaVision
//
//  Finds the food-, drink- and shopping-related parts of a participant's own
//  uploads (and of their generated profile) so the grocery predictions can be
//  explained with real evidence: things they actually searched, watched,
//  liked, followed, visited, or were targeted with in ads.
//

import Foundation

/// Everything the evidence builder and the predictor can be tuned with.
nonisolated enum GroceryConfig {
    /// ETHICS: sensitive profile categories (Medical Conditions, Religion,
    /// Ethnic Categories, Political Affiliation, and Personality, which holds
    /// sexual orientation) are never read for grocery predictions while this
    /// is false, and evidence that is clearly about health conditions,
    /// religion, ethnicity or politics is filtered out of the grocery
    /// evidence. Only turn it on after supervisor and ethics approval; when on,
    /// such choices (e.g. halal or gluten-free) must still be shown with the
    /// real evidence behind them.
    static let useSensitiveCategoriesForGrocery = false

    /// Food, drink, cooking and diet words.
    static let foodWords = [
        "recipe", "recipes", "cook", "cooking", "bake", "baking", "vegan", "vegetarian", "plant based", "plant-based",
        "gluten", "protein", "keto", "paleo", "organic", "snack", "snacks", "coffee", "latte", "tea", "matcha", "juice",
        "smoothie", "milk", "oat milk", "almond milk", "yoghurt", "yogurt", "cheese", "egg", "eggs", "butter", "fruit",
        "fruits", "vegetable", "vegetables", "veggie", "salad", "avocado", "banana", "berries", "apple", "spinach",
        "meat", "chicken", "beef", "fish", "salmon", "tofu", "pasta", "noodle", "noodles", "rice", "bread", "sourdough",
        "breakfast", "lunch", "dinner", "brunch", "meal", "meal prep", "diet", "healthy", "nutrition", "calorie",
        "calories", "sugar", "sugar free", "low sugar", "chocolate", "chips", "crackers", "nuts", "granola", "cereal",
        "soda", "cola", "energy drink", "kombucha", "sparkling water", "food", "foodie", "grocery", "groceries",
        "dessert", "cake", "biscuit", "biscuits", "cookie", "cookies", "pizza", "burger", "sushi", "ramen", "curry",
        "spice", "spices", "sauce", "soup", "kitchen", "chef", "vitamin", "vitamins", "supplement", "supplements",
    ]
    /// Shops, delivery services and shopping behaviour.
    static let shoppingWords = [
        "supermarket", "grocery store", "specials", "catalogue", "catalog", "discount", "discounts", "coupon",
        "coupons", "voucher", "sale", "deal", "deals", "cheap", "budget", "bulk", "aldi", "coles", "woolworths",
        "iga", "costco", "harris farm", "foodworks", "spar", "uber eats", "menulog", "doordash", "deliveroo",
        "hellofresh", "marley spoon", "dinnerly", "amazon fresh", "farmers market", "market",
    ]
    /// Google Maps place names that look like food shops or places to eat.
    static let placeWords = [
        "supermarket", "market", "markets", "grocer", "grocery", "bakery", "butcher", "deli", "cafe", "café",
        "coffee", "espresso", "restaurant", "kitchen", "eatery", "bistro", "pizzeria", "sushi", "fruit", "organic",
        "aldi", "coles", "woolworths", "iga", "costco", "harris farm", "foodworks",
    ]
    /// Evidence clearly about health conditions, religion, ethnicity or politics.
    static let sensitiveWords = [
        "diabetes", "diabetic", "coeliac", "celiac", "allergy", "allergic", "intolerance", "pregnant", "pregnancy",
        "cancer", "depression", "anxiety", "eating disorder", "medication", "prescription", "ibs", "crohn",
        "halal", "kosher", "ramadan", "lent", "church", "mosque", "temple", "synagogue", "christian", "muslim",
        "jewish", "hindu", "buddhist", "ethnic", "election", "vote", "labor party", "liberal party", "greens",
        "politics", "political",
    ]
    /// Text that is never evidence (links, song lyrics, music videos).
    static let junkWords = ["http", "www.", ".com", "lyrics", "official video", "music video", "official audio", "ft.", "feat."]

    /// Product tags and the evidence words that support them.
    static let tagWords: [String: [String]] = [
        "vegan": ["vegan", "plant based", "plant-based", "dairy free", "dairy-free"],
        "vegetarian": ["vegetarian", "veggie", "meatless"],
        "organic": ["organic", "farmers market", "harris farm"],
        "budget": ["budget", "cheap", "specials", "catalogue", "catalog", "discount", "discounts", "coupon", "coupons", "deal", "deals", "aldi", "sale", "bulk"],
        "premium": ["gourmet", "premium", "artisan", "luxury", "harris farm"],
        "high-protein": ["protein", "gym", "workout", "fitness", "bodybuilding", "muscle", "gains"],
        "healthy": ["healthy", "nutrition", "salad", "wellness", "clean eating", "low calorie"],
        "sugar-free": ["sugar free", "sugar-free", "no sugar", "low sugar", "keto"],
        "gluten-free": ["gluten", "gluten free", "gluten-free"],
        "caffeine": ["coffee", "latte", "espresso", "energy drink", "caffeine", "cold brew"],
        "convenience": ["uber eats", "menulog", "doordash", "deliveroo", "quick", "easy", "5 minute", "15 minute", "instant"],
        "baking": ["bake", "baking", "cake", "dessert", "biscuit", "cookie"],
        "cooking": ["recipe", "recipes", "cook", "cooking", "meal prep", "dinner"],
        "family-size": ["family", "kids", "bulk", "costco"],
        "ethical": ["fair trade", "fairtrade", "ethical", "sustainable", "eco"],
        "snacking": ["snack", "snacks", "chips", "chocolate"],
        "breakfast": ["breakfast", "brunch", "cereal", "granola", "porridge", "oats"],
    ]
    /// Profile labels (shopping habits, preferences, spending) and the tags they suggest.
    static let labelTags: [String: [String]] = [
        "Price Conscious": ["budget"], "Deal Seeker": ["budget"], "Discount Shopper": ["budget"],
        "Living on a Budget": ["budget"], "Discounts": ["budget"], "Bargains & Sales": ["budget"],
        "High Spender": ["premium"], "Luxury": ["premium"], "Brand New & Contemporary": ["premium"],
        "Ethical & Fair Trade": ["ethical", "organic"], "Eco Friendly & Green": ["organic", "ethical"],
        "Classic & Traditional": ["classic"], "Reliability & Safety": ["classic"],
        "Trendsetter": ["trendy"], "Early Adopter": ["trendy"], "Impulsive Buyers": ["snacking"],
        "Research Purchasers": ["healthy"], "Added Value": ["family-size"],
    ]

    /// Evidence kept in total, sent to the model per stop, and the shortest text kept.
    static let maxEvidence = 40
    static let maxEvidencePerRequest = 12
    static let maxTextLength = 70
    /// Fewer food/shopping evidence items than this counts as "little data".
    static let littleDataThreshold = 3
}

/// Where a piece of evidence came from, with the label and SF Symbol shown on the panel.
nonisolated enum EvidenceSource: String, Sendable, CaseIterable {
    case googleSearch, youtube, googleMaps, facebookLike, facebookAd, offFacebook, instagramTopic, instagramSearch, twitterLike, tweet, profile

    var label: String {
        switch self {
        case .googleSearch: "Google search"
        case .youtube: "YouTube"
        case .googleMaps: "Google Maps"
        case .facebookLike: "Facebook like"
        case .facebookAd: "Facebook ad interest"
        case .offFacebook: "Off-Facebook activity"
        case .instagramTopic: "Instagram topic"
        case .instagramSearch: "Instagram search"
        case .twitterLike: "Twitter like"
        case .tweet: "Your tweet"
        case .profile: "Your profile"
        }
    }

    var symbol: String {
        switch self {
        case .googleSearch, .instagramSearch: "magnifyingglass"
        case .youtube: "play.rectangle"
        case .googleMaps: "mappin.and.ellipse"
        case .facebookLike, .twitterLike: "heart"
        case .facebookAd: "megaphone"
        case .offFacebook: "building.2"
        case .instagramTopic: "number"
        case .tweet: "text.bubble"
        case .profile: "person.text.rectangle"
        }
    }

    /// Raw uploads rank above things the profile model inferred.
    var weight: Double { self == .profile ? 0 : 1 }
}

/// One item of real evidence, with its exact original text.
nonisolated struct GroceryEvidence: Sendable, Hashable, Identifiable {
    let id: Int
    let source: EvidenceSource
    let text: String
    let date: Date?
    let score: Double

    /// e.g. Google search: "high protein breakfast ideas"
    var panelLine: String { source == .googleMaps ? "\(source.label): \(text)" : "\(source.label): \u{201C}\(text)\u{201D}" }
}

/// The participant's shopping profile labels (never sensitive categories).
nonisolated struct ShoppingProfile: Sendable {
    var habits: [String] = []
    var preferences: [String] = []
    var spending: [String] = []
    var income: String?

    var labels: [String] { habits + preferences + spending }
    var isEmpty: Bool { labels.isEmpty && income == nil }

    var summary: String {
        var parts: [String] = []
        if !habits.isEmpty { parts.append("Shopping habits: \(habits.joined(separator: ", "))") }
        if !preferences.isEmpty { parts.append("Shopping preferences: \(preferences.joined(separator: ", "))") }
        if !spending.isEmpty { parts.append("Spending: \(spending.joined(separator: ", "))") }
        if let income { parts.append("Income level: \(income)") }
        return parts.isEmpty ? "No shopping profile available." : parts.joined(separator: ". ")
    }
}

enum GroceryEvidenceBuilder {
    /// Food/shopping evidence from the uploads and the generated profile,
    /// ranked by how clearly it relates to food or shopping, then by recency.
    static func build(from data: ParticipantData, profile: PersonaProfile?,
                      allowSensitive: Bool = GroceryConfig.useSensitiveCategoriesForGrocery) -> [GroceryEvidence] {
        struct Candidate { let source: EvidenceSource; let text: String; let date: Date?; let order: Int }
        var candidates: [Candidate] = []
        var order = 0
        func add(_ source: EvidenceSource, _ text: String, _ timestamp: String = "") {
            candidates.append(Candidate(source: source, text: text, date: parseDate(timestamp), order: order))
            order += 1
        }
        if data.googleSearchRecords.isEmpty { data.googleSearches.forEach { add(.googleSearch, $0) } }
        else { data.googleSearchRecords.forEach { add(.googleSearch, $0.text, $0.timestamp) } }
        if data.youtubeRecords.isEmpty { data.youtubeWatched.forEach { add(.youtube, $0) } }
        else { data.youtubeRecords.forEach { add(.youtube, $0.text, $0.timestamp) } }
        if data.mapsRecords.isEmpty { data.mapsLocations.forEach { add(.googleMaps, $0) } }
        else { data.mapsRecords.forEach { add(.googleMaps, $0.text, $0.timestamp) } }
        data.facebookLikes.forEach { add(.facebookLike, $0) }
        data.facebookAdPreferences.forEach { add(.facebookAd, $0) }
        data.facebookOffMeta.forEach { add(.offFacebook, $0) }
        data.instagramTopics.forEach { add(.instagramTopic, $0) }
        data.instagramSearches.forEach { add(.instagramSearch, $0) }
        data.twitterLikes.forEach { add(.twitterLike, $0) }
        data.twitterTweets.forEach { add(.tweet, $0) }
        if let profile {
            for item in profileItems(profile) { add(.profile, item) }
        }

        var best: [String: (candidate: Candidate, score: Double, count: Int)] = [:]
        for candidate in candidates {
            guard let text = clean(candidate.text, source: candidate.source) else { continue }
            if !allowSensitive && matches(text, GroceryConfig.sensitiveWords) > 0 { continue }
            let relevance = relevanceScore(text, source: candidate.source)
            guard relevance > 0 else { continue }
            let key = text.lowercased()
            let cleaned = Candidate(source: candidate.source, text: text, date: candidate.date, order: candidate.order)
            if let existing = best[key] {
                let newer = (cleaned.date ?? .distantPast) > (existing.candidate.date ?? .distantPast)
                best[key] = (newer ? cleaned : existing.candidate, existing.score, existing.count + 1)
            } else {
                best[key] = (cleaned, relevance + cleaned.source.weight, 1)
            }
        }
        let ranked = best.values.map { entry in
            (entry.candidate, entry.score + min(1.5, Double(entry.count - 1) * 0.5))
        }.sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            let l = lhs.0.date ?? .distantPast, r = rhs.0.date ?? .distantPast
            return l != r ? l > r : lhs.0.order < rhs.0.order
        }
        return ranked.prefix(GroceryConfig.maxEvidence).enumerated().map { offset, entry in
            GroceryEvidence(id: offset + 1, source: entry.0.source, text: entry.0.text, date: entry.0.date, score: entry.1)
        }
    }

    /// "[Grocery] Evidence: 12 Google search, 3 YouTube, …"
    static func summary(_ evidence: [GroceryEvidence]) -> String {
        let counts = EvidenceSource.allCases.compactMap { source -> String? in
            let count = evidence.filter { $0.source == source }.count
            return count == 0 ? nil : "\(count) \(source.label)"
        }
        return "[Grocery] Evidence items: \(evidence.count)" + (counts.isEmpty ? "" : " (\(counts.joined(separator: ", ")))")
    }

    /// Shopping habits, preferences, spending and income from the profile.
    static func shoppingProfile(from profile: PersonaProfile?) -> ShoppingProfile {
        var result = ShoppingProfile()
        guard let profile else { return result }
        let known = ScenarioStep.profileLabels
        for category in profile.categories where ["Purchasing Behaviour", "Economic Categories"].contains(category.title) {
            for (heading, item) in sections(of: category.content) {
                let lowered = item.lowercased()
                for label in known where lowered.contains(label.lowercased()) {
                    if heading.contains("habit") { if !result.habits.contains(label) { result.habits.append(label) } }
                    else if heading.contains("preference") { if !result.preferences.contains(label) { result.preferences.append(label) } }
                    else if category.title == "Economic Categories" && !result.spending.contains(label) { result.spending.append(label) }
                }
                if lowered.contains("income level"), let value = item.split(separator: ":").last {
                    result.income = value.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\"")))
                }
            }
        }
        result.habits = Array(result.habits.prefix(3))
        result.preferences = Array(result.preferences.prefix(3))
        return result
    }

    // MARK: - Helpers

    /// Food and shopping items the profile model inferred (never sensitive categories).
    private static func profileItems(_ profile: PersonaProfile) -> [String] {
        var items: [String] = []
        for category in profile.categories {
            switch category.title {
            case "Purchasing Behaviour":
                items += sections(of: category.content).filter { $0.heading.contains("food") || $0.heading.contains("compan") }.map(\.item)
            case "Location Categories":
                items += sections(of: category.content).filter { $0.heading.contains("food") || $0.heading.contains("retail") }.map(\.item)
                    .filter { $0 != "No locations found" }
            default:
                continue
            }
        }
        return items
    }

    /// (lower-cased heading, item) pairs from "**N. Heading**\n• item" text.
    static func sections(of content: String) -> [(heading: String, item: String)] {
        var heading = ""
        var result: [(String, String)] = []
        for raw in ProfileOutput.normalised(content).components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("**") { heading = line.replacingOccurrences(of: "**", with: "").lowercased() }
            else if line.hasPrefix("• ") { result.append((heading, String(line.dropFirst(2)))) }
        }
        return result
    }

    static func clean(_ raw: String, source: EvidenceSource) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 160 else { return nil }
        let lowered = text.lowercased()
        guard !GroceryConfig.junkWords.contains(where: { lowered.contains($0) }) else { return nil }
        if source == .youtube, text.hasPrefix("Watched ") { text = String(text.dropFirst(8)) }
        if source == .googleMaps {
            for prefix in ["Viewed ", "Visited ", "Directions to ", "Searched for "] where text.hasPrefix(prefix) { text = String(text.dropFirst(prefix.count)) }
            guard !["explored", "used maps", "notification"].contains(text.lowercased()) else { return nil }
        }
        text = text.replacingOccurrences(of: #"\s+[|–—-]\s+(YouTube|Google Maps|Tripadvisor|Facebook)$"#, with: "", options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        if text.count > GroceryConfig.maxTextLength {
            let cut = text.prefix(GroceryConfig.maxTextLength)
            text = (cut.lastIndex(of: " ").map { String(cut[..<$0]) } ?? String(cut)) + "…"
        }
        return text.isEmpty ? nil : text
    }

    /// 0 = unrelated. Shops count most, then food words; Maps places by name.
    static func relevanceScore(_ text: String, source: EvidenceSource) -> Double {
        let shops = matches(text, GroceryConfig.shoppingWords)
        let food = matches(text, GroceryConfig.foodWords)
        let places = source == .googleMaps ? matches(text, GroceryConfig.placeWords) : 0
        return Double(min(shops, 2)) * 3 + Double(min(food, 3)) * 2 + Double(min(places, 2)) * 2
    }

    /// How many of the words appear, matched on word boundaries (with plurals),
    /// so "tea" doesn't match "team".
    static func matches(_ text: String, _ words: [String]) -> Int {
        let normalised = " " + text.lowercased().replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression) + " "
        return words.filter { word in
            // Keyword lists are lower-case; only hyphens and dots need folding.
            let key = word.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: ".", with: "")
            return normalised.contains(" \(key) ") || normalised.contains(" \(key)s ") || normalised.contains(" \(key)es ")
        }.count
    }

    // Created once: thousands of records are parsed per participant.
    private static let fractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let plainFormatter = ISO8601DateFormatter()

    private static func parseDate(_ timestamp: String) -> Date? {
        guard !timestamp.isEmpty else { return nil }
        return fractionalFormatter.date(from: timestamp) ?? plainFormatter.date(from: timestamp)
    }
}
