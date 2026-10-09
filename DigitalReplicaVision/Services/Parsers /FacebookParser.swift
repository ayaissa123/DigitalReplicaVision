//
//  FacebookParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum FacebookParser {
    
    static func parseLikes(_ data: Data) -> [String] {
        let array = ExportJSON.rows(data, keys: ["likes_and_reactions", "reactions_v2", "your_posts", "posts_v2"])
        
        let validReactions: Set<String> = ["LIKE", "HAHA", "WOW", "LOVE"]
        // Matches Python's facebook_parser.parseFacebookLikes:
        //   r"(?:likes|liked|reacted to)\s+(.*)"
        // e.g. "John Smith likes Jason Statham's post." -> "Jason Statham's post."
        let pattern = #"(?:likes|liked|reacted to)\s+(.*)"#
        
        return array.compactMap { entry in
            
            let dataArr = ExportJSON.dictionaries(entry["data"])
            guard let reaction = dataArr.first?["reaction"] as? [String: Any],
                  let reactionType = reaction["reaction"] as? String,
                  validReactions.contains(reactionType),
                  let title = entry["title"] as? String
            
            else { return nil }
            return extractMatch (from: title, pattern: pattern)
            
        }
        
        .filter { !$0.isEmpty }
    }
    
    static func parsePosts(_ data: Data) -> [String] {
        let array = ExportJSON.rows(data, keys: ["likes_and_reactions", "reactions_v2", "your_posts", "posts_v2"])
        
        return array.compactMap { entry in
            let dataArr = ExportJSON.dictionaries(entry["data"])
            return dataArr.first?["post"] as? String
        }.filter { !$0.isEmpty }
    }
    
    static func parseAdPreferences(_ data: Data) -> [String] {
        guard let root = ExportJSON.object(data) as? [String: Any],
              let labelValues = root["label_values"] as? [Any]
                
        else { return [] }
        
        return ExportJSON.dictionaries(labelValues).flatMap { entry in
                
            let dicts = ExportJSON.dictionaries(entry["dict"])
            return dicts.compactMap { d in
                let inner = ExportJSON.dictionaries(d["dict"])
                return inner.first?["value"] as? String
                
            }
        }.filter { !$0.isEmpty }
    }
    
    static func parseOffMeta(_ data: Data) -> [String] {
        offMetaRecords(data).map(\.company)
    }

    static func offMetaRecords(_ data: Data) -> [OffMetaActivity] {
        ExportJSON.rows(data, keys: ["off_facebook_activity_v2", "off_facebook_activity"]).compactMap { row in
            guard let name = row["name"] as? String, !name.isEmpty else { return nil }
            let firstEvent = ExportJSON.dictionaries(row["events"]).first
            return OffMetaActivity(company: name, activities: [firstEvent?["type"] as? String ?? ""])
        }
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

struct OffMetaActivity: Codable, Equatable {
    var company: String
    var activities: [String]
}
