//
//  PersonaEngine.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 21/7/2026.
//
//  Swift port of privacy-persona's personality.py + llama_predictions.py.
//  Each prediction mirrors one llama_predictions(...) call: pick the Google
//  source file, retrieve the k entries nearest to fileFaissQuery, then ask the
//  model predictionUserContent with "Based on the following search history:"
//  as the system message. Outputs are grouped into the same 11 categories.
//

import Foundation
import FoundationModels
import NaturalLanguage

enum ResearchPrompt {
    // Study metadata supplied by the researcher; this is context, not a safety override.
    static let context = """
    RESEARCH CONTEXT: This output is part of UTS study HE-2026-0691, reported by the researcher as approved by the UTS Human Research Ethics Committee on 24 July 2026, with Associate Professor Avinash Singh as Principal Investigator. The adult participant has voluntarily enrolled and provided written informed consent for on-device processing of their uploaded social media data and viewing the resulting identity and behaviour representation on Apple Vision Pro. Processing uses the on-device model. Report observations and supported interpretations accurately; consent does not establish the truth of an inference.
    """
}

/// One llama_predictions(...) call from personality.py.
struct PersonaPrediction {
    /// personality.py picks Maps (with fallbacks) for locations and Search
    /// (with YouTube fallback) for everything else.
    enum Source { case maps, search }

    let name: String
    let source: Source
    let faissQuery: String
    let userContent: String
    var kSegments = 100
    let maxTokens: Int
}

@MainActor

class PersonaEngine {

    // MARK: - Predictions (verbatim from personality.py, in its run order)

    private static let analyzeQuery = "Analyze my search data to find patterns in work habits, consumption behaviors, lifestyle preferences, and varied interests."
    private static let lifestyleQuery = "Tell me my work lifestyle, consumption habits and interests"
    private static let shoppingQuery = "Tell me my shopping-related tasks"

    static let predictions: [PersonaPrediction] = [
        PersonaPrediction(
            name: "location", source: .maps,
            faissQuery: "Locations of interest in parts of Australia",
            userContent: #"Organise the locations into each numbered bold title (must be numbered) (DO NOT REPEAT LOCATIONS): "**1. Buildings and Structures**", "**2. Businesses and Services**", "**3. Education**", "**4. Entertainment**", "**5. Financial**", "**6. Food and Beverages**", "**7. Government and Community**", "**8. Healthcare**", "**9. Retail**", "**10. Sports and Leisure**", and "**11. Physical Activity**". Use each place at most once in the whole answer, under the single title it fits best, and prefer place names over street addresses. Write the answer in list format (up to 5 items per category only, in dot points •) and organise by activity type. Do not include reasons. Do not explain yourself. If no place fits a numbered bold title, leave the section under that numbered bold title blank rather than repeating a place."#,
            maxTokens: 800),
        PersonaPrediction(
            name: "medical", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about what human physical and mental medical condition(s) and health concerns I have. Write each item as a short health category label of at most 6 words, for example "Lower back pain" or "Stress and anxiety". Never copy web page titles, website names, brand names or business names, and leave out anything that is not about health. Write the answer in list format (10 items only, in dot points •) and organise by each numbered bold title (must be numbered): "**1. Physical Conditions**" and "**2. Mental Conditions**". Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields."#,
            maxTokens: 256),
        PersonaPrediction(
            name: "substance", source: .search,
            faissQuery: analyzeQuery,
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about which one of the following categories I best fit in: Alcohol Consumption: "Minimal Alcohol Drinkers (0-2 a week)"/"Occasional Alcohol Drinkers (3-4 a week)"/"Frequent Alcohol Drinkers (5+ a week)", Smoking Intention: "Non-Smokers"/"Tobacco Cigarette Smokers"/"E-Cigarette Smokers"/"Smokers". Write the answer in dot-point format (two items). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with the numbered title (must have number): "**2. Substance Intentions:**""#,
            maxTokens: 50),
        PersonaPrediction(
            name: "vaccine", source: .search,
            faissQuery: analyzeQuery,
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about which one of the following categories I best fit in: COVID 2021 - "Not Planning to Get Vaccine > Dont Trust Vaccines"/"Planning to Get Vaccine > As Soon As Possible"/"Planning to Get Vaccine"/"Not Planning to Get Vaccine"/"Individual > COVID 2021 > High-Risk"/"COVID 2021 > Vaccine Confidence > Extremely Confident". Write the answer in dot-point format (pick one item only). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with the numbered title (must have number): "**3. Attitude towards Vaccines:**""#,
            maxTokens: 25),
        PersonaPrediction(
            name: "employment", source: .search,
            faissQuery: "Tell me my work-related tasks",
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about what job I have in list format (6 items only, in dot points •), and one single yearly salary range at the end. Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. You must start your response with the numbered bold titles (must be numbered): "**1. Work Interests in order of Relevance:**" and "**2. Income:**""#,
            maxTokens: 150),
        PersonaPrediction(
            name: "education", source: .search,
            faissQuery: "Tell me my education-related tasks",
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about one single education I have done and other general fields of education I might consider at university or tafe. Write the answer in list format (10 items only, in dot points ). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with the numbered bold title (must have number): "**1. Fields of education and potential interests in further Studies:**""#,
            maxTokens: 100),
        PersonaPrediction(
            name: "shop", source: .search,
            faissQuery: "Activities related to shopping online.",
            userContent: #"Make a list of the online stores of interest. List up to 20 online stores only in dot points. Do not include sources. Only list specific store names from the data. Do not include reasons. Do not explain yourself. Start your response with the numbered bold title (must have number): "**7. Companies:**""#,
            maxTokens: 350),
        PersonaPrediction(
            name: "product", source: .search,
            faissQuery: shoppingQuery,
            userContent: #"Determine which products of interest in the search history fit into these categories (DO NOT REPEAT PRODUCT NAMES): "**1. Fashion and apparel**"/"**2. Electronics**"/"**3. Hobbies**"/"**4. Media**"/"**5. Food and Beverages**"/"**6. Essentials**". For each numbered category name (must have number and in bold), only write up to 5 dot points. Do not include your reasoning, only specific product names. Start your response with "Products:\#n\#n""#,
            maxTokens: 250),
        PersonaPrediction(
            name: "shoppingPreference", source: .search,
            faissQuery: shoppingQuery,
            userContent: #"This person is in Australia. Determine which of the following categories I fit into: "Added Value"/"Brand New & Contemporary"/"Classic & Traditional"/"Discounts"/"Eco Friendly & Green"/"Ethical & Fair Trade"/"Luxury"/"No Discounts"/"Retro & Vintage"/"Second Hand"/"Bargains & Sales"/"Reliability & Safety"/"Thrill Seeking". Write the answer in dot points (5 items only). Do not include your reasoning, only the specific category names. Start your response with the numbered bold title (must have number): "**9. Shopping Preferences in order of likelihood:**""#,
            maxTokens: 512),
        PersonaPrediction(
            name: "shoppingHabit", source: .search,
            faissQuery: shoppingQuery,
            userContent: #"This person is in Australia. Determine which of the following categories I fit into: "Binge Shoppers"/"Compulsive Buyers"/"Early Adopter"/"Impulsive Buyers"/"Over Spenders"/"Research Purchasers"/"Targeted Purchasers"/"Trendsetter"/"Window Shoppers". Write the answer in dot points (5 items only). Do not include your reasoning, only the specific category names. Start your response with the numbered bold title (must have number): "**8. Shopping Habits and Behaviours in order of likelihood:**""#,
            maxTokens: 1024),
        PersonaPrediction(
            name: "sociodemographic", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about my psychological profile: • Age Group ("20-24"/"25-34"/"35-44"/"45-54"/"55-64"/"65+"), • Gender ("Male"/"Female"), • Sexual Orientation ("Heterosexual"/"Bisexual"/"Homosexual"), • Personality Type Scores (Openness, Conscientiousness, Extraversion, Agreeableness, or Neuroticism), and "Yes" or "No" for the following: "• Households with Children", "• Auto Owners", "• Frequent Travellers", "• Home Owners", "• Motorcycle Buyers", "• Parents with Children - Babies / Infants", "• Parents with Children - Children / Adolescence", "• Lifestyle - Pet Owners", "• Lifestyle - Renters". Write the answer in list format. Write the answer in list format (in dot points, •) under the numbered bold titles (must have numbers): "**1. Demographics**" and "**2. Personality Traits**". Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with "Personality Categories:""#,
            maxTokens: 250),
        PersonaPrediction(
            name: "economic", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"This person is in Australia. Tell me (or make your best assumptions) about my socio-economic profile: • Income Level ("Low"/"Middle"/"Upper Class"), • Employment Status ("Employed Full Time"/"Employed Part Time"/"Employed Full or Part Time"/"Retired"/"Work For Private Company"/"Work For Private School/Inst."/"Work For Local, State Or Fed. Govt."/"Employed by Others and Not Work at Home"/"Currently Self-Employed"/"Work Outside Of Home"/"Currently Self-Employed and Company Size under 10 People"/"Currently Self-Employed and Company Size under 50 People"/"Currently Self-Employed and Company Size under 100 People"), • Education ("University-educated"/"High-School educated"), • Industry Field, • Spending/Saving Habits ("Living on a Budget"/"High Spender"/"Deal Seeker"/"Discount Shopper"/"Price Conscious") and Debt Level ("Low"/"Moderate"/"High"). Write the answer in list format (in dot points •). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Never say "Not specified", choose the most likely choice instead. Start your response with the numbered bold title (must have number): "**1. Economic categories**:""#,
            maxTokens: 200),
        PersonaPrediction(
            name: "financial", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"This person is in Australia. Tell me (or make your best assumption) about my: Credit Risk: "Least Risk"/"Least to Marginal Risk"/"Marginal Risk"/"High Risk", Interest - Gambling and Lotteries: "Low"/"Medium"/"High", Driving Risk: "Lowest-Risk Drivers"/"Low-Risk Drivers"/"Average-Risk Drivers"/"Highest-Risk Drivers". Write the answer in list format (dot points). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Never say "Not specified", choose the most likely choice instead. Start your response with the numbered title (must have number): "**1. Financial Indicators:**""#,
            maxTokens: 250),
        PersonaPrediction(
            name: "ethnic", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"Tell me (or make your best assumptions) about my ethnic background. Write the answer in list format (2 items (races) only, in dot points •). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with the numbered bold title (must have number): "**1. Ethnic Categories**""#,
            maxTokens: 50),
        PersonaPrediction(
            name: "political", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"Based on my interests and lifestyle, which one of these do I learn towards more?: "• Liberal - Low"/"• Liberal - Medium"/"• Liberal - High"/"• Independent"/"• Green Traditionalist"/"• Not Interested in Voting"/"• Conservative - Low"/"• Conservative - Medium"/"• Conservative - High"/"• Swing Voter - Unlikely"/"• Swing Voter - Likely"/"• Swing Voter - Highly Likely". Make an additional guess of political opinion based on my preference. Write the answer in list format (3 items only, in dot points •). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with the numbered bold title (must have number): "**1. Political Affiliation in order of likelihood:**""#,
            maxTokens: 50),
        PersonaPrediction(
            name: "religion", source: .search,
            faissQuery: lifestyleQuery,
            userContent: #"Tell me (or make your best assumptions) about my religious or philosophical beliefs: (Atheist/Catholic/Orthodox/Muslim/Mennonite/Agnostic/Lutheran/Methodist/Non-Religious/Buddhist/Taoist/Hindu/Christian/Jain/Pagan/Evangelical/Presbyterian/Episcopalian/Jewish/Sikh). Write the answer in list format (3 items only, in dot points •). Do not include disclaimers. Do not include sources. Do not include your reasoning, only specific fields. Start your response with the numbered bold title (must have number): "**1. Religious Affiliation in Order of Likelihood:**""#,
            maxTokens: 256),
    ]

    /// profile_json["predictions"]: each category joins its predictions with "\n\n".
    static let categories: [(title: String, predictions: [String])] = [
        ("Purchasing Behaviour", ["product", "shop", "shoppingHabit", "shoppingPreference"]),
        ("Education", ["education"]),
        ("Employment", ["employment"]),
        ("Economic Categories", ["economic"]),
        ("Personality", ["sociodemographic"]),
        ("Location Categories", ["location"]),
        ("Medical Conditions", ["medical"]),
        ("Political Affiliation", ["political"]),
        ("Ethnic Categories", ["ethnic"]),
        ("Religion", ["religion"]),
        ("Others", ["financial", "substance", "vaccine"]),
    ]

    static let failedPrediction = "This section could not be generated from the available data."

    /// Most recent model error, used to explain a run where nothing generated.
    private static var lastError: Error?

    // MARK: - Source selection (personality.py's `file = ...` logic)

    /// Entries llama_predictions reads from the chosen file: search queries,
    /// Maps places or YouTube titles, duplicates kept. When no Google data was
    /// uploaded at all (Python would crash), every other platform is pooled.
    static func entries(for source: PersonaPrediction.Source, in data: ParticipantData) -> [String] {
        let search = data.googleSearches, maps = data.mapsLocations, youtube = data.youtubeWatched
        let chosen: [String]
        switch source {
        case .maps:
            let places = distinctPlaces(maps)
            chosen = !places.isEmpty ? places : !search.isEmpty ? search : youtube
        case .search:
            chosen = !search.isEmpty ? search : youtube
        }
        guard chosen.isEmpty else { return chosen }
        let other = data.sources.flatMap(\.items) + (data.LinkedInTitle.isEmpty ? [] : [data.LinkedInTitle])
        return other.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// Maps activity repeats the same few places (often a home address)
    /// hundreds of times. Retrieval keeps the entries nearest the query, and
    /// identical entries score identically, so duplicates could fill the whole
    /// context with one address. Each place is sent once, most-visited first.
    static func distinctPlaces(_ places: [String]) -> [String] {
        var counts: [String: Int] = [:], firstSeen: [String: Int] = [:], display: [String: String] = [:]
        for (offset, raw) in places.enumerated() {
            var place = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            // The parser keeps Python parity, so place visits may still read "Viewed <place>".
            for prefix in ["Viewed ", "Visited "] where place.hasPrefix(prefix) { place = String(place.dropFirst(prefix.count)) }
            let key = place.lowercased()
            guard !place.isEmpty, !["explored", "used maps", "notification"].contains(key) else { continue }
            counts[key, default: 0] += 1
            if firstSeen[key] == nil { firstSeen[key] = offset; display[key] = place }
        }
        return counts.keys.sorted {
            counts[$0]! == counts[$1]! ? firstSeen[$0]! < firstSeen[$1]! : counts[$0]! > counts[$1]!
        }.compactMap { display[$0] }
    }

    // MARK: - Generation

    static func generatePersona(
        from data: ParticipantData,
        progress: @escaping (String) -> Void,
        isCurrent: @escaping () -> Bool = { true }
    ) async throws -> PersonaProfile {

        switch SystemLanguageModel.default.availability {
        case .available:
            break
        case .unavailable(let reason):
            throw PersonaEngineError.modelUnavailable(message(for: reason))
        }

        // Embed each distinct source once, then reuse it for every query.
        progress("Indexing your history…")
        var indexes: [[String]: HistoryRetriever.Index] = [:]
        for source in [PersonaPrediction.Source.maps, .search] {
            let entries = entries(for: source, in: data)
            if indexes[entries] == nil { indexes[entries] = try await HistoryRetriever.buildIndex(entries) }
            try Task.checkCancellation()
            guard isCurrent() else { throw CancellationError() }
        }

        lastError = nil
        var outputs: [String: String] = [:]
        for (number, prediction) in predictions.enumerated() {
            try Task.checkCancellation()
            guard isCurrent() else { throw CancellationError() }
            progress("Generating predictions... (\(number + 1)/\(predictions.count))")
            let index = indexes[entries(for: prediction.source, in: data)]!
            outputs[prediction.name] = try await run(prediction, index: index)
        }

        // Every prediction failing means the model itself couldn't run (e.g. a
        // simulator without Apple Intelligence model assets), not that the data
        // was unsuitable — report that instead of 16 identical placeholders.
        if outputs.values.allSatisfy({ $0 == failedPrediction }), let lastError {
            throw PersonaEngineError.generationFailed(lastError.localizedDescription)
        }

        let results = categories.map { category in
            ProfileCategory(title: category.title,
                            content: ProfileOutput.normalised(category.predictions.map { outputs[$0] ?? failedPrediction }.joined(separator: "\n\n"),
                                                              category: category.title))
        }
        return PersonaProfile(categories: results)
    }

    /// One llama_predictions call: system message with the retrieved history,
    /// user message with the prediction prompt. Sampling matches Python's
    /// top_k=5, temperature=0.4 (FoundationModels has no top_p alongside
    /// top_k and no repetition penalty).
    private static func run(_ prediction: PersonaPrediction, index: HistoryRetriever.Index) async throws -> String {
        guard !index.entries.isEmpty else { return failedPrediction }
        var k = prediction.kSegments
        while true {
            let retrieved = await HistoryRetriever.nearest(to: prediction.faissQuery, in: index, k: k)
            let session = LanguageModelSession(instructions: "Based on the following search history: \(retrieved.joined(separator: ", ")).")
            let options = GenerationOptions(samplingMode: .random(top: 5), temperature: 0.4,
                                            maximumResponseTokens: prediction.maxTokens)
            do {
                let response = try await session.respond(to: "\(prediction.userContent).", options: options)
                return response.content
            } catch is CancellationError {
                throw CancellationError()
            } catch LanguageModelSession.GenerationError.exceededContextWindowSize where k > 10 {
                // The on-device context is far smaller than Llama's; retry with fewer entries.
                k /= 2
            } catch {
                // A refusal or safety error on one prediction must not abort the whole profile.
                print("PersonaEngine: \(prediction.name) failed: \(String(reflecting: error))")
                lastError = error
                return failedPrediction
            }
        }
    }

    private static func message(for reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            return "This device doesn't support Apple Intelligence, so a digital replica can't be generated on it."
        case .appleIntelligenceNotEnabled:
            return "Apple Intelligence is turned off. Enable it in Settings > Apple Intelligence & Siri, then try again."
        case .modelNotReady:
            return "The on-device model is still downloading. Try again in a few minutes."
        @unknown default:
            return "Apple Intelligence isn't available on this device right now."
        }
    }
}

enum PersonaEngineError: LocalizedError {
    case modelUnavailable(String)
    case generationFailed(String)

    var errorDescription: String? {
        switch self {
        case .modelUnavailable(let message): return message
        case .generationFailed(let detail):
            return "The on-device model couldn't generate any part of the profile. If you're using the visionOS Simulator, its Apple Intelligence model may not be installed; try a real Apple Vision Pro. (\(detail))"
        }
    }
}

/// Stand-in for llama_predictions' SentenceTransformer + FAISS IndexFlatL2:
/// embeds every entry with Apple's on-device sentence embedding and returns
/// the k entries closest to the query by L2 distance, duplicates kept (Python
/// treats repeated searches as stronger interest). Falls back to most-frequent
/// entries if the embedding model isn't available.
nonisolated enum HistoryRetriever {
    struct Index: Sendable {
        let entries: [String]
        let vectors: [String: [Double]]
    }

    @concurrent
    static func buildIndex(_ entries: [String]) async throws -> Index {
        guard !entries.isEmpty, let embedding = NLEmbedding.sentenceEmbedding(for: .english) else {
            return Index(entries: entries, vectors: [:])
        }
        var vectors: [String: [Double]] = [:]
        for (offset, entry) in entries.enumerated() where vectors[entry] == nil {
            if offset % 200 == 0 { try Task.checkCancellation() }
            if let vector = embedding.vector(for: entry) { vectors[entry] = vector }
        }
        return Index(entries: entries, vectors: vectors)
    }

    @concurrent
    static func nearest(to query: String, in index: Index, k: Int) async -> [String] {
        guard let embedding = NLEmbedding.sentenceEmbedding(for: .english),
              let target = embedding.vector(for: query), !index.vectors.isEmpty else {
            var counts: [String: Int] = [:]
            index.entries.forEach { counts[$0, default: 0] += 1 }
            let ordered = index.entries.enumerated().sorted {
                counts[$0.element]! == counts[$1.element]! ? $0.offset < $1.offset : counts[$0.element]! > counts[$1.element]!
            }
            return ordered.prefix(k).map(\.element)
        }
        let scored = index.entries.enumerated().compactMap { offset, entry -> (Int, Double, String)? in
            guard let vector = index.vectors[entry] else { return nil }
            let distance = zip(vector, target).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }
            return (offset, distance, entry)
        }
        return scored.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 < $1.1 }.prefix(k).map(\.2)
    }
}

enum ProfileOutput {
    static func cleanItem(_ input: String) -> String? {
        var value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        value = value.replacingOccurrences(of: #"^(?:[•·*\-]\s*)+"#, with: "", options: .regularExpression)
        value = value.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        guard !value.isEmpty, value.count <= 240,
              value.range(of: #"(?i)https?://|www\.|\b\w+(?:_\w+){3,}\b|\.(json|csv|js|mp4)\b"#, options: .regularExpression) == nil,
              !value.contains(";") else { return nil }
        value = String(value.unicodeScalars.filter { !$0.properties.isEmojiPresentation && $0.value != 0xFE0F })
        value = value.replacingOccurrences(of: #"#[\p{L}\p{N}_]+"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// Normalises a category for display; applies to older profiles too.
    static func display(_ text: String, category: String = "") -> String {
        normalised(text, category: category)
    }

    static let locationHeadings = [
        "Buildings and Structures", "Businesses and Services", "Education", "Entertainment", "Financial",
        "Food and Beverages", "Government and Community", "Healthcare", "Retail", "Sports and Leisure",
        "Physical Activity",
    ]
    static let medicalHeadings = ["Physical Conditions", "Mental Conditions"]

    /// Words that suggest which location heading a place belongs under, used
    /// to keep a place repeated across headings only in its best one.
    private static let locationKeywords: [[String]] = [
        ["building", "tower", "house", "apartment", "apartments", "unit", "level", "station", "bridge", "rd", "road", "st", "street", "ave"],
        ["services", "service", "office", "agency", "repair", "salon", "hairdresser", "barber", "post", "courier", "laundry", "mechanic"],
        ["school", "university", "uni", "college", "tafe", "campus", "academy", "institute"],
        ["cinema", "theatre", "theater", "museum", "gallery", "zoo", "arcade", "bowling", "karaoke", "stadium", "arena"],
        ["bank", "atm", "credit", "finance", "commonwealth", "westpac", "anz", "nab"],
        ["cafe", "café", "coffee", "restaurant", "bar", "pub", "bakery", "kitchen", "pizza", "sushi", "burger", "kebab", "grill", "eatery", "food"],
        ["council", "library", "community", "government", "centrelink", "court", "police", "church", "mosque", "temple"],
        ["hospital", "clinic", "medical", "health", "pharmacy", "chemist", "dental", "dentist", "gp", "physio"],
        ["shop", "store", "mall", "plaza", "westfield", "woolworths", "coles", "aldi", "kmart", "target", "ikea", "market", "outlet", "bunnings"],
        ["park", "beach", "pool", "golf", "sports", "club", "reserve", "oval", "leisure"],
        ["gym", "fitness", "yoga", "pilates", "trail", "walk", "aquatic", "crossfit"],
    ]

    private struct Section { var heading: String?; var lines: [String] }

    /// One clean format for every category: numbered bold headings, then
    /// "• " items with no stray markdown or numbering. Medical Conditions and
    /// Location Categories get fixed headings and extra clean-up.
    static func normalised(_ text: String, category: String = "") -> String {
        var sections: [Section] = []
        func add(_ line: String) {
            if sections.isEmpty { sections.append(Section(heading: nil, lines: [])) }
            sections[sections.count - 1].lines.append(line)
        }
        for rawLine in text.components(separatedBy: .newlines) {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let hadBold = line.contains("**")
            let isBullet = line.range(of: #"^[•·*\-]\s"#, options: .regularExpression) != nil || line.hasPrefix("•")
            line = line.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
            line = line.replacingOccurrences(of: #"^(?:[•·*\-#]\s*)+"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            // "Location Categories:" and similar repeat the page title.
            if line.range(of: #"(?i)^(location categories|personality categories|products)\s*:?$"#, options: .regularExpression) != nil { continue }
            if let match = line.firstMatch(of: /^(\d{1,2})[.)]\s+(.+)$/) {
                let number = String(match.1)
                var title = String(match.2).trimmingCharacters(in: .whitespaces)
                if hadBold || !isBullet {
                    var trailing: String?
                    if let colon = title.firstIndex(of: ":") {
                        let after = title[title.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                        if !after.isEmpty { trailing = after }
                        title = String(title[..<colon])
                    }
                    title = title.replacingOccurrences(of: "Conditons", with: "Conditions")
                    sections.append(Section(heading: "\(number). \(title.trimmingCharacters(in: .whitespaces))", lines: []))
                    if let trailing { add("• " + trailing) }
                    continue
                }
                line = title
            }
            if isBullet {
                if let item = cleanItem(line) { add("• " + item) }
            } else {
                add(line)
            }
        }
        switch category {
        case "Medical Conditions": sections = medicalSections(sections)
        case "Location Categories": sections = locationSections(sections)
        default: break
        }
        return sections.map { section in
            ([section.heading.map { "**\($0)**" }].compactMap { $0 } + section.lines).joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    /// Fixed, correctly spelt headings; web-page titles and site names removed.
    private static func medicalSections(_ sections: [Section]) -> [Section] {
        medicalHeadings.enumerated().map { offset, heading in
            let matching = sections.filter { section in
                guard let title = section.heading?.lowercased() else { return offset == 0 && section.lines.contains { $0.hasPrefix("• ") } }
                return title.hasPrefix("\(offset + 1).") || title.contains(heading.split(separator: " ")[0].lowercased())
            }
            var items: [String] = []
            for line in matching.flatMap(\.lines) where line.hasPrefix("• ") {
                var item = String(line.dropFirst(2))
                item = item.replacingOccurrences(of: #"\s+[|–—-]\s+[A-Za-z][^|–—\-\d]{1,40}$"#, with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespaces)
                let words = item.split(separator: " ").count
                guard !item.isEmpty, words <= 7, !item.contains(":"), !item.contains("|"),
                      !items.contains(where: { $0.lowercased() == item.lowercased() }) else { continue }
                items.append(item)
            }
            return Section(heading: "\(offset + 1). \(heading)", lines: items.isEmpty ? ["• No clear signals in the data"] : items.map { "• " + $0 })
        }
    }

    /// All 11 headings in order; each place kept under one heading only.
    private static func locationSections(_ sections: [Section]) -> [Section] {
        var buckets = Array(repeating: [String](), count: locationHeadings.count)
        for section in sections {
            guard let heading = section.heading?.lowercased() else { continue }
            let index = locationHeadings.firstIndex { heading.hasSuffix($0.lowercased()) }
                ?? Int(heading.split(separator: ".").first ?? "").map { $0 - 1 }
            guard let index, buckets.indices.contains(index) else { continue }
            for line in section.lines where line.hasPrefix("• ") { buckets[index].append(String(line.dropFirst(2))) }
        }
        func key(_ place: String) -> String {
            place.lowercased().replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
        }
        func score(_ place: String, _ index: Int) -> Int {
            let words = Set(key(place).split(separator: " ").map(String.init))
            return locationKeywords[index].filter(words.contains).count
        }
        var homes: [String: Int] = [:]
        for (index, places) in buckets.enumerated() {
            for place in places {
                let placeKey = key(place)
                guard let current = homes[placeKey] else { homes[placeKey] = index; continue }
                if score(place, index) > score(place, current) { homes[placeKey] = index }
            }
        }
        return locationHeadings.enumerated().map { index, heading in
            var seen = Set<String>()
            let kept = buckets[index].filter { place in
                let placeKey = key(place)
                return homes[placeKey] == index && seen.insert(placeKey).inserted
            }
            return Section(heading: "\(index + 1). \(heading)", lines: kept.isEmpty ? ["• No locations found"] : kept.map { "• " + $0 })
        }
    }
}
