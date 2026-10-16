import SwiftUI
// pulls in Apple's SwiftUI framework: the toolkit used to build everything visual such as buttons, lists,text.. Without this none of the UI code would work

import Foundation
// Foundation is Apple's basic toolkit for everyday programming tasks such as handling text, dates, numbers, and data.

import Combine

struct ProfileCategory: Identifiable, Codable, Hashable{
    
    var id: String { title } // Identifiable requires every item to have an id property.This line reuses the title as the id.
    var title: String
    var content: String
    // These are the two data every ProfileCategory actually holds.
    // title is the category name shown in the side bar such as Purchasing Behaviour
    // content is the actual AI genrated text describing that category
}

// This creates a new custom data type called ProfileCategory
// It is a labelled container to hold one section of the AI profile.
// The word struct means it is a simple value type or a small bundle of data
// Identifiable means SwiftUI can show a list of these and tell them apart
// Codable means Swift can convert it to and from JSON automatically (useful if saving to a file)

struct PersonaProfile: Codable {
    
    var categories: [ProfileCategory] = []
    //This is an Array (a list) of items.
}
// This is the container for the Full digital replica profile, all 11 categories bundled together.

enum ScenarioType: String, CaseIterable, Identifiable {

    case groceryShopping = "Grocery Shopping"
    var id: String {rawValue}

    var description: String {
        "Your replica selects products based on your purchasing profile."
    }

    var icon: String {
        "cart.fill"
    }
}
// An enum is a fixed list of named choices. String means each case has a text value attached. CaseIterable lets your code say give me all the cases automatically.

/// The five platforms UploadView collects data from. Each has exactly one
/// upload slot that accepts that platform's full export zip (LinkedIn also
/// accepts a bare Profile.csv).
enum Platform: String, CaseIterable, Identifiable {

    case google, facebook, instagram, twitter, linkedin

    var id: String { rawValue }

    var title: String {
        switch self {
        case .google:    return "Google"
        case .facebook:  return "Facebook"
        case .instagram: return "Instagram"
        case .twitter:   return "Twitter / X"
        case .linkedin:  return "LinkedIn"
        }
    }

//    var description: String {
//        switch self {
//        case .google:    return "Full Google Takeout export (.zip)"
//        case .facebook:  return "Full Facebook data export (.zip)"
//        case .instagram: return "Full Instagram data export (.zip)"
//        case .twitter:   return "Full Twitter / X archive (.zip)"
//        case .linkedin:  return "Full LinkedIn data export (.zip), or Profile.csv directly"
//        }
//    }

//    var downloadHint: String {
//        switch self {
//        case .google:    return "takeout.google.com"
//        case .facebook:  return "Settings → Your Facebook Information → Download Your Information"
//        case .instagram: return "Settings → Privacy → Download Your Data"
//        case .twitter:   return "Settings → Your Account → Download an archive of your data"
//        case .linkedin:  return "Settings → Data Privacy → Get a copy of your data"
//        }
//    }

    var icon: String {
        switch self {
        case .google:    return "magnifyingglass"
        case .facebook:  return "person.2.fill"
        case .instagram: return "camera.fill"
        case .twitter:   return "at"
        case .linkedin:  return "briefcase.fill"
        }
    }
}

/// What UploadView found the last time a participant uploaded a given
/// platform's export — enough to show "Loaded — 847 searches, ..." or flag
/// a partial upload without re-scanning the archive.
struct PlatformUploadStatus {
    var summary: String
    var isPartial: Bool
    var details: [String] = []
}

struct ParticipantData { // This is the inbox for everything the participant uploads. The extracted text from a JSON files is stored here before it gets turned into an AI profile.
    
    var googleSearches: [String] = []
    var youtubeWatched: [String] = []
    var mapsLocations: [String] = []
    
    var facebookLikes: [String] = []
    var facebookPosts : [String] = []
    var facebookAdPreferences: [String] = []
    var facebookOffMeta: [String] = []
    
    var instagramTopics: [String] = []
    var instagramSearches: [String] = []
    
    var twitterTweets: [String] = []
    var twitterLikes: [String] = []
    
    var LinkedInTitle: String = ""
    
    // Each of these are a list (array) of plain text strings: one array per data source. They are all empty because nothing has been uploaded yet.
    // LinkedIn only gives you one piece of useful data, so instead of an array, this is a single text value. It starts empty.
    
    // Keep Python metadata without changing the existing text-array properties.
    var googleSearchRecords: [GoogleActivity] = []
    var youtubeRecords: [GoogleActivity] = []
    var mapsRecords: [GoogleActivity] = []
    var offMetaRecords: [OffMetaActivity] = []

    var hasContent: Bool {
        sources.contains { !$0.items.isEmpty } || !LinkedInTitle.isEmpty
    }

    var sources: [(label: String, items: [String])] {
        [
            ("Google searches", googleSearches),
            ("YouTube videos watched", youtubeWatched),
            ("Google Maps places and routes", mapsLocations),
            ("Facebook likes and reactions", facebookLikes),
            ("Facebook posts", facebookPosts),
            ("Facebook ad-interest categories", facebookAdPreferences),
            ("Off-Facebook companies", facebookOffMeta),
            ("Instagram algorithmic interest topics", instagramTopics),
            ("Instagram keyword searches", instagramSearches),
            ("Tweets posted", twitterTweets), ("Tweets liked", twitterLikes)
        ]
    }

    /// Case-sensitive counts match Python Counter; ties retain archive order.
    static func frequencies(_ items: [String]) -> [(text: String, count: Int)] {
        var counts: [String: Int] = [:]
        var order: [String: Int] = [:]
        for (index, item) in items.enumerated() where !item.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if order[item] == nil { order[item] = index }
            counts[item, default: 0] += 1
        }
        return counts.map { (text: $0.key, count: $0.value) }.sorted {
            $0.count == $1.count ? order[$0.text]! < order[$1.text]! : $0.count > $1.count
        }
    }

    /// Fair per-source UTF-8 budgets, with category keyword ranking before
    /// truncation. This is deterministic lexical retrieval, not FAISS parity.
    func combinedSummary(limit: Int = 100, category: String? = nil, maxBytes: Int = 2999) -> String {
        guard limit > 0, maxBytes > 0 else { return "" }
        let query: [String: [String]] = [
            "Purchasing Behaviour": ["shop", "buy", "price", "store", "product", "brand", "food"],
            "Education": ["university", "course", "degree", "study", "school", "tafe"],
            "Employment": ["job", "career", "work", "engineer", "role", "salary"],
            "Location Categories": ["sydney", "melbourne", "directions", "place", "park"],
            "Economic Categories": ["budget", "save", "price", "discount", "work"]
        ]
        let groceryTerms = ["grocery", "supermarket", "food", "produce", "fruit", "vegetable", "milk", "bread", "snack", "drink", "coffee", "organic", "coles", "woolworths", "aldi", "budget", "discount"]
        let terms = category == nil || category == "Purchasing Behaviour" ? groceryTerms : query[category ?? ""] ?? []
        var evidenceSources = sources
        if !mapsRecords.isEmpty, let index = evidenceSources.firstIndex(where: { $0.label == "Google Maps places and routes" }) {
            evidenceSources[index].items = mapsRecords.map { "\($0.text) [\($0.activityType)]" }
        }
        evidenceSources = evidenceSources.enumerated().sorted { lhs, rhs in
            let l = lhs.element.items.filter { item in groceryTerms.contains { item.lowercased().contains($0) } }.count
            let r = rhs.element.items.filter { item in groceryTerms.contains { item.lowercased().contains($0) } }.count
            return l == r ? lhs.offset < rhs.offset : l > r
        }.map(\.element)
        var blocks: [(String, [String])] = evidenceSources.filter { !$0.items.isEmpty }.map { source in
            let ranked = Self.frequencies(source.items).enumerated().sorted { lhs, rhs in
                let l = terms.filter { lhs.element.text.lowercased().contains($0) }.count
                let r = terms.filter { rhs.element.text.lowercased().contains($0) }.count
                return l == r ? lhs.offset < rhs.offset : l > r
            }.prefix(limit).map { pair in
                let item = pair.element
                let text = String(item.text.prefix(240)).replacingOccurrences(of: "\n", with: " ")
                return item.count > 1 ? "\(text) (×\(item.count))" : text
            }
            return ("\(source.label) [\(source.items.count) total; selected evidence]", ranked)
        }
        if !LinkedInTitle.isEmpty { blocks.append(("LinkedIn", [LinkedInTitle])) }
        let metadata = googleSearchRecords + youtubeRecords + mapsRecords
        let dates = metadata.map(\.timestamp).filter { !$0.isEmpty }.sorted()
        var facts: [String] = []
        if let first = dates.first, let last = dates.last { facts.append("Activity dates: \(first) to \(last)") }
        facts += Self.frequencies(youtubeRecords.map(\.channel)).prefix(5).map { "YouTube channel: \($0.text) (×\($0.count))" }
        facts += Self.frequencies(mapsRecords.map(\.activityType)).map { "Maps activity: \($0.text) (×\($0.count))" }
        facts += offMetaRecords.prefix(5).map { "Off-Meta event: \($0.company): \($0.activities.joined(separator: ", "))" }
        if !facts.isEmpty { blocks.append(("Export metadata (observations, not identity claims)", facts)) }
        guard !blocks.isEmpty else { return "" }
        // Bytes are a conservative proxy, not a tokenizer. Generation retries
        // with a smaller budget if the actual model context is exceeded.
        let boundedBytes = min(maxBytes, 2999)
        let budget = max(0, (boundedBytes - blocks.count * 2) / blocks.count)
        let result = blocks.map { label, entries in
            Self.bytePrefix(label + ": " + entries.joined(separator: "; "), limit: budget)
        }.joined(separator: "\n\n")
        return Self.bytePrefix(result, limit: boundedBytes)
    }

    private static func bytePrefix(_ text: String, limit: Int) -> String {
        guard limit > 0 else { return "" }
        if text.utf8.count <= limit { return text }
        let bytes = Array(text.utf8.prefix(max(0, limit - 3)))
        var end = bytes.count
        while end > 0 {
            if let prefix = String(bytes: bytes[..<end], encoding: .utf8) { return prefix + "…" }
            end -= 1
        }
        return String(repeating: ".", count: min(3, limit))
    }

}

/// Text sizes offered on the "Reading comfort" screen and by A−/A+.
enum ReadingTextSize: Int, CaseIterable, Identifiable {
    case standard, large, extraLarge, largest

    var id: Int { rawValue }
    /// Scale applied to every text size on the immersive panels.
    var scale: CGFloat { [1.0, 1.25, 1.5, 1.75][rawValue] }
    var label: String { ["Standard", "Large", "Extra Large", "Largest"][rawValue] }
    var logName: String { ["Standard", "Large", "ExtraLarge", "Largest"][rawValue] }
    var percent: String { ["100%", "125%", "150%", "175%"][rawValue] }
    /// The matching Dynamic Type size for the window screens.
    var dynamicTypeSize: DynamicTypeSize { [.large, .xxLarge, .xxxLarge, .accessibility2][rawValue] }
    var smaller: ReadingTextSize? { ReadingTextSize(rawValue: rawValue - 1) }
    var larger: ReadingTextSize? { ReadingTextSize(rawValue: rawValue + 1) }

    /// Starts from the device's own Larger Text setting when that is already bigger.
    static func starting(from system: DynamicTypeSize) -> ReadingTextSize {
        if system >= .accessibility2 { return .largest }
        if system >= .accessibility1 { return .extraLarge }
        if system >= .xxLarge { return .large }
        return .standard
    }
}

/// Window screens use the chosen size too (never smaller than the system setting).
struct ReadingSizeModifier: ViewModifier {
    @EnvironmentObject var appState: AppState
    @Environment(\.dynamicTypeSize) private var system

    func body(content: Content) -> some View {
        content.dynamicTypeSize(max(system, appState.readingTextSize.dynamicTypeSize))
    }
}

// Identifies each tab so DeleteView can send the app back to Home after wiping data.
enum AppTab: Hashable {
    case home, upload, profile, scenarios, delete
}

@MainActor

// This tells Swift that everything inside this class must run on the main thread (responsible for all visual updates on screen).
// If you try to update the UI from a background thread without this, the app can crash. This function prevents that automatically.

class AppState: ObservableObject {

    private(set) var dataRevision = UUID()

    @Published var activeTab: AppTab = .home

    @Published var participantData = ParticipantData()
    @Published var persona: PersonaProfile? = nil
    @Published var selectedScenario: ScenarioType? = nil

    // Previously kept as local @State inside UploadView/ProfileView, which meant
    // resetAll() never touched them — old "Loaded" checkmarks and the previous
    // participant's selected category stayed on screen after a delete.
    @Published var platformUploads: [Platform: PlatformUploadStatus] = [:]
    @Published var selectedProfileCategory: ProfileCategory? = nil

    @Published var hasUploadedData = false
    @Published var hasGeneratedProfile = false
    @Published var hasCompletedScenario = false
    @Published var hasCompletedPreSurvey = false
    @Published var hasCompletedPostSurvey = false

    /// Reading comfort for this session only (people who took off their
    /// glasses can pick a larger size). Delete Data resets it to Standard.
    @Published var readingTextSize: ReadingTextSize = .standard {
        didSet { if readingTextSize != oldValue { print("[Reading] textSize=\(readingTextSize.logName)") } }
    }
    /// Whether the participant has seen the "Reading comfort" screen this session.
    @Published var hasChosenReadingSize = false

    @Published var isLoading = false
    @Published var loadingMessage: String = ""
    @Published var errorMessage: String? = nil

    func invalidateProfile() {
        dataRevision = UUID()
        persona = nil
        selectedProfileCategory = nil
        hasGeneratedProfile = false
        hasCompletedScenario = false
        hasCompletedPreSurvey = false
        hasCompletedPostSurvey = false
        selectedScenario = nil
        isLoading = false
        loadingMessage = ""
    }

    func resetAll() {
        invalidateProfile()


        // This function is called by the Delete Data screen at the end every participant session. It resets every single property back to its starting value (empty data, nil profile, all flags false).
        // It prepares the app for the next participant without needing to restart it.

        participantData = ParticipantData()
        persona = nil
        selectedScenario = nil
        platformUploads = [:]
        selectedProfileCategory = nil
        hasUploadedData = false
        hasGeneratedProfile = false
        hasCompletedScenario = false
        hasCompletedPreSurvey = false
        hasCompletedPostSurvey = false
        errorMessage = nil
        readingTextSize = .standard
        hasChosenReadingSize = false

        // Each line here sets one property back to its initial state. participantData gets a fresh empty ParticipantData object. persona becomes nil again. All the true/false flags go back to false.
        // This is essentially hitting the factory reset button on all the data while the app keeps running.
    }
}

/* Explanations:
 PURPOSE:
 This file is the central data model for the entire app.
 Every screen in the app reads and writes to this one file.
 Think of it as a whiteboars that all screens can see.
 
 GITHUM REPO CONNECTION:
 In the original Python project data was stored in a SQLite database and UI was managed using React useState() hooks across multiple component.
 AppState.swift replaces both of those systems in a single Swift file.
 
 WHAT EACH PART DOES?
 
 ProfileCategory:
 A single category of the AI-generated profile. It has two fields: a title and content. This mirrors the predictions array in personality.py in the repo, where each prediction has a title and content field.
 
 PersonaProfile:
 The complete digital replica profile: a container that holds all 11 ProfileCategory objects together as one bundle.
 Think of ProfileCategory as one labeled folder and PersonaProfile as the filing cabinet holding all 11 folders.
 
 ScenarioType:
 The grocery-shopping immersive scenario used in the research study. It does not exist in the repo at all. This is functionality built for the Apple Vision Pro.
 
 ParticipantData:
 Stores all the raw text extracted from the participant's uploaded data files before they are sent to Apple Intelligence.
 
 CombinedSummary():
 A function inside PaticipantData that takes all the separate arrays of uploaded data and combine them into one long text string.
 That string becomes the {DATA} placeholder in every Apple Intelligence prompt later in PersonaEngine.swift.
 This replaces mega_parser.py from the repo, which did the same job of combining all parsed data before sending it to Llama 3.2.
 The limit parameter (defaault 80) caps how many items per source are included, to prevent the AI prompt from becoming too long.
 
 AppState class:
 The central shared object that every screen in the app reads from.
 @MainActor ensures that all UI updated happen on the main thread safely, especially important when Apple Intelligence returns data asynchronously.
 @Published means any property marked with it will automatically notify every screen watching AppState to refresh when value changes.
 The progress flags act as gates that control which screens the participant can access and when.
 resetAll() is called by the Delete Data screen at the end of every session, wiping everything to prepare for the next person. This replaces the /wipe_data/ FastAPI endpoint in the GitHub repo.
*/
