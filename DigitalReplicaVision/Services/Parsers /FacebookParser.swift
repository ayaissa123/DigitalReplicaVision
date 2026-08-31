//
//  FacebookParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum FacebookParser {
    
    static func parseLikes(_ data: Data) -> [String] {
        guard let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
                
        else { return [] }
        
        let validReactions: Set<String> = ["LIKE", "HAHA", "WOW", "LOVE"]
        // Matches Python's facebook_parser.parseFacebookLikes:
        //   r"(?:likes|liked|reacted to)\s+(.*)"
        // e.g. "John Smith likes Jason Statham's post." -> "Jason Statham's post."
        let pattern = #"(?:likes|liked|reacted to)\s+(.*)"#
        
        return array.compactMap { entry in
            
            guard let dataArr = entry["data"] as? [[String: Any]],
                  let reaction = dataArr.first?["reaction"] as? [String: Any],
                  let reactionType = reaction["reaction"] as? String,
                  validReactions.contains(reactionType),
                  let title = entry["title"] as? String
            
            else { return nil }
            return extractMatch (from: title, pattern: pattern)
            
        }
        
        .filter { !$0.isEmpty }
    }
    
    static func parsePosts(_ data: Data) -> [String] {
        guard let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
                
        else { return [] }
        
        return array.compactMap { entry in
            let dataArr = entry["data"] as? [[String: Any]]
            return dataArr?.first?["post"] as? String
        }.filter { !$0.isEmpty }
    }
    
    static func parseAdPreferences(_ data: Data) -> [String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let labelValues = root["label_values"] as? [[String: Any]]
                
        else { return [] }
        
        return labelValues.flatMap { entry in
                
            let dicts = entry["dict"] as? [[String: Any]] ?? []
            return dicts.compactMap { d in
                let inner = d["dict"] as? [[String: Any]]
                return inner?.first?["value"] as? String
                
            }
        }.filter { !$0.isEmpty }
    }
    
    static func parseOffMeta(_ data: Data) -> [String] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let activities = root["off_facebook_activity_v2"] as? [[String: Any]]
        
        else { return [] }
        
        return activities.compactMap { $0["name"] as? String}
            .filter { !$0.isEmpty }
    }
    
    private static func extractMatch(from text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern)
                
        else { return nil }
        
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range)
                
        else { return nil }
        
        let matchRange = Range(match.range(at: 1), in: text)
        return matchRange.map { String(text[$0]) }
    }
}

/*
 
 Reads 4 different facebook data export files and extracts meaningful text from each one.
 Facebook provides the richest dataset of all the platforms: like reveal intrest, posts reveal personality, ad preferences reveal what Facebook thinks you want to buy, and off-meta activity reveals which other websited and apps have beem tracking you via Facebook.
 
 Together these 4 sources paint the most detailed picture of a participant's digital identity on the entire study.
 
 
 
 
 
 */
