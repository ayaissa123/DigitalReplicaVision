//
//  GoogleParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum GoogleParser {
    
    static func parseSearches (_ data: Data) -> [String] {
        return extract(from: data, header: "Search", stripping: "Searched for ")
    }
    
    static func parseYoutube(_ data: Data) -> [String] {
        return extract(from: data, header: "Youtube", stripping: "Watched ")
    }
    
    static func parseMaps(_ data: Data) -> [String] {
        return extract(from: data, header: "Maps", stripping: "")
    }
    
    private static func extract(
        from data: Data,
        header: String,
        stripping prefix: String
    ) -> [String] {
        
        guard let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
                
        else { return [] }
        
        return array.compactMap { entry in
            guard entry["header"] as? String == header,
                  let title = entry["title"] as? String
                    
            else {return nil}
            return title.replacingOccurrences(of: prefix, with: "")
        }
        
        .filter {!$0.isEmpty}
    }
}


/* Replaces 3 separate Python files from the GitHub repo:
 
 search_parser.py -> GoogleParser.parseSearches()
 youtube_parser.py -> GoogleParser.parseYoutube()
 maps_parser.py -> GoogleParser.parseMaps()
 
 All 3 read the same file from Google Takeout
 The file contains entries from all Google services mixed together
 Each entry has a "header" field identifying which services it came from.
 
 */
