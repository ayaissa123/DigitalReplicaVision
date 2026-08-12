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
    case targetedAdvertising = "Targeted Advertising"
    case consumingMedia = "Consuming Media"
    var id: String {rawValue}
    
    var description: String {
        switch self {
        case .groceryShopping:       return "Your replica selects products based on your purchasing profile."
        case .consumingMedia:        return "Your replica curates a feed based on your personality and politics."
        case .targetedAdvertising:   return "Your replica is served ads based on sensitive profile inferences."
        }
    }

    var icon: String {
        switch self {
        case .groceryShopping:       return "cart.fill"
        case .consumingMedia:        return "play.rectangle.fill"
        case .targetedAdvertising:   return "megaphone.fill"
        }
    }
}
// An enum is a fixed list of named choices. String means each case has a text value attached. CaseIterable lets your code say give me all the cases automatically.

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
    
    func combinedSummary(limit: Int = 80) -> String {
        // This defines a function: a reusable block of code that does one job. It takes all the separate arrays and squash them into one big text summary that gets sent to Apple Intelligence.
        // The limit 80 means that it accepts an optional number (how many items to include per category) defaulting to 80 if not specified.
        
        var parts: [String] = []
        // An empty list that will collect each finished sentence as the function builds them.
        
        if !googleSearches.isEmpty {
            parts.append("Google searched: " + googleSearches.prefix(limit).joined(separator: ", "))
        }
        
        if !youtubeWatched.isEmpty {
            parts.append("Youtube videos watched: " + youtubeWatched.prefix(limit).joined(separator: ", "))
        }
        
        if !mapsLocations.isEmpty {
            parts.append("Places visited: " + mapsLocations.prefix(limit).joined(separator: ", "))
        }
        
        if !facebookLikes.isEmpty {
            parts.append("Facebook likes: " + facebookLikes.prefix(limit).joined(separator: ", "))
        }
        
        if !facebookPosts.isEmpty {
            parts.append("Facebook posts: " + facebookPosts.prefix(40).joined(separator: ", "))
        }
        
        if !facebookAdPreferences.isEmpty {
            parts.append("Facebook ad preferences: " + facebookAdPreferences.prefix(limit).joined(separator: ", "))
        }
        
        if !facebookOffMeta.isEmpty {
            parts.append("Off-Facebook activity: " + facebookOffMeta.prefix(limit).joined(separator: ", "))
        }
        
        if !instagramTopics.isEmpty {
            parts.append("Instagram interests: " + instagramTopics.prefix(limit).joined(separator: ", "))
        }
        
        if !twitterTweets.isEmpty {
            parts.append("Tweets posted: " + twitterTweets.prefix(limit).joined(separator: ", "))
        }
        
        if !twitterLikes.isEmpty {
            parts.append("Twitter likes: " + twitterLikes.prefix(limit).joined(separator: ", "))
        }
        
        if !LinkedInTitle.isEmpty {
            parts.append("LinkedIn job titles " + LinkedInTitle)
        }
        
        // The ! means NOT. This check avoids writing useless empty sentences when the participant never uploaded any data.
        
        return parts.joined(separator: ". ")
        
        // The final step: Take every sentence collected in parts and stich them into one paragraph.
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
    @Published var uploadedSources: Set<UploadView.DataSource> = []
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
        uploadedSources = []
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
