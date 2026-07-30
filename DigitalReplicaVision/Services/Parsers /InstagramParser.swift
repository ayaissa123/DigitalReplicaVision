//
//  InstagramParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

// Foundation gices access to JSONSerialisation. No third-part libraries needed. This is the Swift equivalent of Python's 'import json'.

enum InstagramParser {
    //Using an enum is a Swift pattern for a name space; a container for related static funtions.
    //It means you call it as InstagramParser.parseTpics() from anywhere in the app without needing to directly create an instance.\
    // Mirrors parseInstagramTopics() in instagram_parser.py
    
    static func parseTopics(_ data: Data) -> [String] {
        
        //'static' means it belongs to the enum type itself, not an instance.
        //'data: Data' is the raw bytes of the JSON file the participant uploaded.
        //'-> [String]' means it returns an array of topic name strings.
        
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                
                else { return [] }
        
        // Converts raw bytes into a usable data structure.
        // guard let means: try to do this, and if it fails, immediately retuen an empty array intead of crashing.
        // as? [String: Any] casts the result to a Swift dictionary.
        // The try? means if JSON parsing throws errors, it just returns nil safely rather than crashing the app.
        
        guard let topics = root["topics_your_topics"] as? [[String: Any]]
                
                else { return [] }
        
        // This gets the topics_your_topics array from the root dictionary.
        // The [[String: Any]] type means an array of dictionaries.
        // If this key does not exist in the file, guard returns an empty array instead of crashing.
        
        return topics.compactMap { entry in
            
            let stringMap = entry["string_map_data"] as? [String: Any]
            let nameObj = stringMap?["Name"] as? [String: Any]
            return nameObj?["value"] as? String
        }
        .filter {!$0.isEmpty}
    }
}

/* Explanations:
 
 PURPOSE:
 Reads the participant's Instagram data export and extracts the list of topics instagram has algorithmically assigned to them based on their activity.
 These topics reveal what Instagram's algorithm infers about the participant's identity: which is central to the research study.
 
 GITHUB REPO CONNECTION:
 This file is a Swift reimplementation of instagram_parser.py from backend/app/services/parsers/ in the GitHub repo.
 The Python function parseInstagram() does the same job: it loops through the topics_your_topics array in the JSON and extracts the "value" field from each entry.
 No Python code was copies: this is a reimplementation using Swift's own JSON parsing toold (JSONSerialisation from Foundation).
 
 INPUT FILE:
 your_topics.json — downloaded from Instagram's "Download Your Data"
 The file structure looks like this:
 {
 "topics_your_topics": [
 {
 "string_map_data": {
 "Name": {
 "value": "Basketball" ← this is what we extract
 }
 }
 }
 ]
 }
 
 OUTPUT:
 An array of plain text strings: one topic name per entry.
 This array gets sorted in AppState.participantData.instagramTopics and later included in the combined summary sent to Apple Intelligence.
 
 HOW THE CODE WORKS: LINE BY LINE:
 enum InstagramParser
 Using an enum with no cases is a Swift pattern for creating a namespace: a container for related functions that cannot be accidentally instantiated.
 You call it as InstagramParser.parseTopics() from anywhere in the app without creating an object first.
 
 static func parseTopics(_ data: Data) -> [String]
 Accepts the raw bytes of the uploaded JSON file (Data type) and returns a plain array of topic name strings.
 "static" means it belongs to the enum type, not an instance.
 
 guard let topics = root["topics_your_topics"]
 Gets the topics_your_topics array from teh root dictionary.
 If this key does not exist, returns empty array.
 
 topics.compactMap {entry in ...}
 Loops through every topic entry and runs the code inside the braces.
 compactMap is Swift's version of Python's for loop with append(); it collects results and automatically skips entries that return nill.
 
 let stringMap → let nameObj → return nameObj?["value"]
 These three lines navigate 4 levels deep into the JSON structure:
 entry -> string_map_data -> Name -> value
 The ? after each variable is optional chaining: if any level is missing, Swift safely returns nill istead of crashing.
 This mirrors Python's entry["string_map_data"]["Name"].get("value", "")
 
 .filter { !$0.isEmpty }
 Removes any empty strings from the final result, so only meaningful topic names are passed to Apple Intelligence. */
