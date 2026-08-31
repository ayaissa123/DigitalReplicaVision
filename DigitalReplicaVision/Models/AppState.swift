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
        switch self {
        case .groceryShopping:       return "Your replica selects products based on your purchasing profile."
        }
    }

    var icon: String {
        switch self {
        case .groceryShopping:       return "cart.fill"
        }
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

    var description: String {
        switch self {
        case .google:    return "Full Google Takeout export (.zip)"
        case .facebook:  return "Full Facebook data export (.zip)"
        case .instagram: return "Full Instagram data export (.zip)"
        case .twitter:   return "Full Twitter / X archive (.zip)"
        case .linkedin:  return "Full LinkedIn data export (.zip), or Profile.csv directly"
        }
    }

    var downloadHint: String {
        switch self {
        case .google:    return "takeout.google.com"
        case .facebook:  return "Settings → Your Facebook Information → Download Your Information"
        case .instagram: return "Settings → Privacy → Download Your Data"
        case .twitter:   return "Settings → Your Account → Download an archive of your data"
        case .linkedin:  return "Settings → Data Privacy → Get a copy of your data"
        }
    }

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
    
    var twitterTweets: [String] = []
    var twitterLikes: [String] = []
    
    var LinkedInTitle: String = ""
    
    // Each of these are a list (array) of plain text strings: one array per data source. They are all empty because nothing has been uploaded yet.
    // LinkedIn only gives you one piece of useful data, so instead of an array, this is a single text value. It starts empty.
    
    func combinedSummary(limit: Int = 100) -> String {
        // Flattens every uploaded data source into one text block that becomes
        // the {DATA} placeholder in each PersonaEngine prompt.
        //
        // The original project retrieved context with FAISS: for every
        // prediction it embedded ~100 of the *most semantically relevant*
        // entries (and deliberately kept duplicates, because a repeated search
        // term signals stronger interest). Apple Intelligence runs fully
        // on-device with no vector store, so instead of semantic retrieval
        // this frequency-ranks each source — the most-repeated items lead,
        // with an "×N" count — so the strongest signals survive the per-source
        // cap the same way the original's duplicate-retrieval favoured them.

        var parts: [String] = []

        func add(_ label: String, _ items: [String], cap: Int) {
            let cleaned = items
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard !cleaned.isEmpty else { return }

            var counts: [String: Int] = [:]
            var firstSeen: [String] = []
            for item in cleaned {
                let key = item.lowercased()
                if counts[key] == nil { firstSeen.append(item) }
                counts[key, default: 0] += 1
            }
            let ranked = firstSeen.sorted {
                (counts[$0.lowercased()] ?? 0) > (counts[$1.lowercased()] ?? 0)
            }
            let shown = ranked.prefix(cap).map { item -> String in
                let c = counts[item.lowercased()] ?? 1
                return c > 1 ? "\(item) (\u{00D7}\(c))" : item
            }
            let more = ranked.count > cap ? " (+\(ranked.count - cap) more)" : ""
            parts.append("\(label) [\(cleaned.count) total, most frequent first]: "
                         + shown.joined(separator: ", ") + more)
        }

        add("Google searches", googleSearches, cap: limit)
        add("YouTube videos watched", youtubeWatched, cap: limit)
        add("Google Maps places and routes", mapsLocations, cap: limit)
        add("Facebook likes and reactions", facebookLikes, cap: limit)
        add("Facebook posts", facebookPosts, cap: 30)
        add("Facebook ad-interest categories (what Meta thinks you want)", facebookAdPreferences, cap: limit)
        add("Off-Facebook activity (other apps and sites sharing your data with Meta)", facebookOffMeta, cap: limit)
        add("Instagram algorithmic interest topics", instagramTopics, cap: limit)
        add("Tweets posted", twitterTweets, cap: 60)
        add("Tweets liked", twitterLikes, cap: 60)

        if !LinkedInTitle.isEmpty {
            parts.append("LinkedIn profile — " + LinkedInTitle)
        }

        return parts.joined(separator: "\n\n")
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

    @Published var isLoading = false
    @Published var loadingMessage: String = ""
    @Published var errorMessage: String? = nil

    func resetAll() {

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
 The 3 immersive scenarios described in the research paper. They do not exist in the repo at all. This is an entirely new functionality built for the Apple Vision Pro.
 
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
