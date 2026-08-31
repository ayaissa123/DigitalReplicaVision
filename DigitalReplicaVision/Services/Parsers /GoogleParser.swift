//
//  GoogleParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum GoogleParser {

    // MARK: - Search  (mirrors search_parser.py -> parseSearches)

    /// Google Takeout "My Activity/Search/My Activity.json".
    /// Python keeps entries whose `header == "Search"`, strips the leading
    /// "Searched for " from the title, and drops two known noise rows
    /// ("1 notification", "Visited Google Search").
    static func parseSearches(_ data: Data) -> [String] {
        entries(from: data, header: "Search").compactMap { entry in
            guard let title = entry["title"] as? String else { return nil }
            let query = title.replacingOccurrences(of: "Searched for ", with: "")
            if query == "1 notification" || query == "Visited Google Search" { return nil }
            return query
        }
        .filter { !$0.isEmpty }
    }

    // MARK: - YouTube  (mirrors youtube_parser.py -> parseWatchHistory)

    /// Google Takeout "My Activity/YouTube/My Activity.json".
    /// NOTE: the internal header field is "YouTube" (capital T) — an earlier
    /// version of this parser matched "Youtube" and silently produced zero
    /// results on every real export. Python does not strip the "Watched "
    /// prefix, and skips any entry whose title is just a bare URL (these
    /// appear for videos that were removed/private at export time).
    static func parseYoutube(_ data: Data) -> [String] {
        entries(from: data, header: "YouTube").compactMap { entry -> String? in
            guard let title = entry["title"] as? String, !title.isEmpty else { return nil }
            if looksLikeURL(title) { return nil }
            return title
        }
    }

    // MARK: - Maps  (mirrors maps_parser.py -> parseMapActivity)

    /// Google Takeout "My Activity/Maps/My Activity.json".
    /// Python normalises each title to a bare place name by stripping the
    /// activity-verb prefix ("Directions to ", "Searched for ", …) and
    /// collapsing the various "explored an area" phrasings to "Explored".
    static func parseMaps(_ data: Data) -> [String] {
        entries(from: data, header: "Maps").compactMap { entry -> String? in
            guard let title = entry["title"] as? String, !title.isEmpty else { return nil }

            if title.contains("Searched for ") {
                return title.replacingOccurrences(of: "Searched for ", with: "")
            } else if title.contains("Viewed area around ") {
                return title.replacingOccurrences(of: "Viewed area around ", with: "")
            } else if title.contains("Directions to ") {
                return title.replacingOccurrences(of: "Directions to ", with: "")
            } else if title.contains("Explored on Google Maps")
                        || title.contains("Viewed area in Google Maps")
                        || title.lowercased().contains("notification") {
                return "Explored"
            } else {
                return title
            }
        }
        .filter { !$0.isEmpty }
    }

    // MARK: - Shared helpers

    /// Parses the raw JSON array and returns only the entries whose "header"
    /// field matches (case-sensitive, exactly as Python's `==` comparison).
    /// A single Takeout "My Activity.json" can mix headers from several
    /// Google products, which is why every file is run through all three
    /// parsers at the call site.
    private static func entries(from data: Data, header: String) -> [[String: Any]] {
        guard let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return array.filter { ($0["header"] as? String) == header }
    }

    private static func looksLikeURL(_ text: String) -> Bool {
        text.range(of: #"https?://[^\s]+"#, options: .regularExpression) != nil
    }
}


/* Replaces 3 separate Python files from the GitHub repo:

 search_parser.py -> GoogleParser.parseSearches()
 youtube_parser.py -> GoogleParser.parseYoutube()
 maps_parser.py    -> GoogleParser.parseMaps()

 All 3 read the same shape of file from Google Takeout ("My Activity.json").
 Each entry carries a "header" field identifying which Google product it
 came from, so each parser filters to its own header and then applies the
 same title clean-up the corresponding Python parser does.
 */
