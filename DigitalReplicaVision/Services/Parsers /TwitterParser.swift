//
//  TwitterParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum TwitterParser {
    
    static func parseTweets(_ data: Data) -> [String] {
        let array = stripJSAndParse(data) ?? []
        return array.compactMap { entry in
            let tweet = entry["tweet"] as? [String: Any]
            let note = (tweet?["note_tweet"] as? [String: Any])?["note_tweet_results"] as? [String: Any]
            return ((note?["result"] as? [String: Any])?["text"] as? String) ?? tweet?["full_text"] as? String
        }
        
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
    }
    
    static func parseLikes(_ data: Data) -> [String] {
        let array = stripJSAndParse(data) ?? []
        return array.compactMap { entry in
            let like = entry["like"] as? [String: Any]
            return like?["fullText"] as? String
        }
        
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
    }
    
    static func isValidArchive(_ data: Data) -> Bool { stripJSAndParse(data) != nil }

    private static func stripJSAndParse(_ data: Data) -> [[String: Any]]? {
        guard var text = String(data: data, encoding: .utf8) else { return nil }

        text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))

        // Twitter/X wraps every export file as `window.YTD.<name>.part<n> = [ … ]`
        // (sometimes `;`-terminated). This mirrors the regex the original
        // project's frontend used in DataUpload.jsx:
        //   /window\.YTD\.\w+\.part\d+\s*=\s*(\[ … \]);?/
        // Matching the assignment explicitly (rather than splitting on the
        // first "= ") avoids being tripped up by an "=" inside tweet text.
        if let assignRange = text.range(
            of: #"^window\.YTD\.[A-Za-z0-9_]+\.part\d+\s*=\s*"#,
            options: .regularExpression
        ) {
            text = String(text[assignRange.upperBound...])
        }

        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix(";") {
            text = String(text.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let jsonData = text.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: jsonData, options: []) as? [Any] else {
            return nil
        }
        return array.compactMap { $0 as? [String: Any] }
    }
}


/*
 
 PURPOSE:
 Reads the participant's Twitter data export and extracts two types of data: the text of their own tweet, and the text of thr tweets thet have liked.
 Together these reveal what the participan posts publicly, what content they privately engage with, and what topics and opinions they are drawn to.
 
 GITHUB REPO CONNECTION:
 This file is the Swift equivalent reimplementation of twitter_parser.py.
 The Python file has two functions:
 parseTwitterTweets() -> replaced by TwitterParser.parseTweets()
 parseTwitterLikes() -> replaced by TwitterParser.parseLikes()
 No python code was copied: this is a replacement using Swift's own string and JSON tools from the Foundation framework.
 
 INPUT FILES:
 tweets.js and like.js: downloaded from Twitter's "Download Your Data
 
 IMPORTANT: THESE ARE .JS FILES, NOT .JSON:
 Twitter wraps its exported data in a JavaScript variable assignment:
 tweets.js looks like: window.YTD.tweets.part0 = [{...}]
 like.js looks like: window.YTD.like.part0 = [{...}]
 This is valid JavaScript but NOT valid JSON.
 The Python repo handled this by having FastAPI store the data in SQLite first, which stripped the JS wrapper automatically.
 In Swift, we read the raw file directly so we must strip the JavaScript prefix ourselves before parsing as JSON. That is the job of the private stripJSAndParse() helper function.
 
 CRITICAL DIFFERENCE BETWEEN THE TWO FILES:
 tweets.js uses "full_text" (with underscore) for the tweet text
 like.js uses "fullText" (camelCase, no underscore) for the liked text
 These are different field names for the same concept — mixing them up would cause the parser to return empty results silently.
 
 enum TwitterParser
 A namespace container — same pattern as InstagramParser.
 Lets you call TwitterParser.parseTweets() and
 TwitterParser.parseLikes() from anywhere in the app without needing to create an object instance first.
 
 parseTweets() and parseLikes()
 Both follow the exact same pattern:
    1. Call stripJSAndParse() to get a clean Swift array
    2. Loop through each entry with compactMap
    3. Navigate into the nested dictionary to get the text
    4. Filter out empty strings
 The only difference between them is which keys they look for.

 private static func stripJSAndParse(_ data: Data)
 A shared private helper used by both parseTweets and parseLikes.
 "private" means only TwitterParser can use it — it is an internal detail not exposed to the rest of the app.
    Step 1: Convert raw bytes to a text string
    Step 2: Find the "= " in the JS prefix and take everything after it
    Step 3: Trim whitespace and remove any trailing semicolon (some Twitter exports end with ";" which breaks JSON parsing)
    Step 4: Convert back to bytes and parse as JSON Result is a [[String: Any]] — an array of dictionaries
 
 compactMap vs a regular for loop
 compactMap is Swift's cleaner alternative to Python's for loop with if/append. It loops through every entry, runs the code inside the braces, and automatically skips any entry that returns nil — for example entries where the "tweet" or "like" key is missing or the text field is empty.
 
 Optional chaining with ?
 tweet?["full_text"] and like?["fullText"] use the ? operator which means: only try to access this key if the variable is not nil.
 If tweet is nil (key was missing), the whole expression safely returns nil instead of crashing the app.
 This is Swift's safe equivalent of Python's .get() method.
 */
