import Foundation

/// Metadata is kept separately from the original string-array API.
struct GoogleActivity: Codable, Equatable {
    var text: String
    var timestamp: String
    var channel: String = ""
    var activityType: String = ""
}

enum GoogleParser {
    static func searchRecords(_ data: Data) -> [GoogleActivity] {
        ExportJSON.rows(data).compactMap { row in
            guard row["header"] as? String == "Search", let title = row["title"] as? String else { return nil }
            let query = title.replacingOccurrences(of: "Searched for ", with: "")
            guard !query.isEmpty, !["1 notification", "Visited Google Search"].contains(query) else { return nil }
            return GoogleActivity(text: query, timestamp: row["time"] as? String ?? "")
        }
    }
    /// Like Python, the parser accepts headerless watch-history records.
    /// The archive loader routes only YouTube files/rows here.
    static func youtubeRecords(_ data: Data) -> [GoogleActivity] {
        ExportJSON.rows(data).compactMap { row in
            guard let title = row["title"] as? String, !title.isEmpty,
                  title.range(of: #"https?://[^\s]+"#, options: .regularExpression) == nil else { return nil }
            let subtitles = ExportJSON.dictionaries(row["subtitles"])
            return GoogleActivity(text: title, timestamp: row["time"] as? String ?? "",
                                  channel: subtitles.first?["name"] as? String ?? "")
        }
    }
    static func mapRecords(_ data: Data) -> [GoogleActivity] {
        ExportJSON.rows(data).compactMap { row in
            guard row["header"] as? String == "Maps", let title = row["title"] as? String, !title.isEmpty else { return nil }
            var place = title
            var kind = "Place Visit"
            if title.contains("Searched for ") {
                place = title.replacingOccurrences(of: "Searched for ", with: ""); kind = "Search"
            } else if title.contains("Viewed area around ") {
                place = title.replacingOccurrences(of: "Viewed area around ", with: ""); kind = "View Area"
            } else if title.contains("Directions to ") {
                place = title.replacingOccurrences(of: "Directions to ", with: ""); kind = "Directions"
            } else if title.contains("Explored on Google Maps") || title.contains("Viewed area in Google Maps") || title.contains("notification") {
                place = "Explored"; kind = "Explore"
            }
            return GoogleActivity(text: place, timestamp: row["time"] as? String ?? "", activityType: kind)
        }
    }
    static func parseSearches(_ data: Data) -> [String] { searchRecords(data).map(\.text) }
    static func parseYoutube(_ data: Data) -> [String] { youtubeRecords(data).map(\.text) }
    static func parseMaps(_ data: Data) -> [String] { mapRecords(data).map(\.text) }

    /// Best-effort fallback for Google Takeout's HTML "My Activity" export
    /// (used only when no JSON activity files are found in the zip). Produces
    /// JSON-row-shaped dictionaries so the existing searchRecords/mapRecords/
    /// youtubeRecords parsers above can be reused unchanged: each is fed the
    /// re-serialized rows exactly as it would receive rows decoded from JSON.
    static func htmlActivityRows(_ html: String, header: String) -> [[String: Any]] {
        // A trailing timezone abbreviation (AEDT, AEST, GMT...) is stripped
        // before parsing: DateFormatter's "zzz" token only reliably resolves
        // a handful of US abbreviations under a fixed locale, so anything
        // else (which is most of what a non-US participant's export contains)
        // would silently fail to parse and get excluded as "undated".
        let timestampFormats = [
            "d MMM yyyy, HH:mm:ss", "MMM d, yyyy, h:mm:ss a",
            "d MMM yyyy, h:mm:ss a", "MMM d, yyyy, HH:mm:ss"
        ]
        let formatters: [DateFormatter] = timestampFormats.map {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone.current
            formatter.dateFormat = $0
            return formatter
        }
        let iso = ISO8601DateFormatter()
        func parseTimestamp(_ raw: String) -> String {
            let abbreviation = raw.split(separator:" ").last.map(String.init) ?? ""
            let offsets = ["UTC":0, "GMT":0, "AEST":36000, "AEDT":39600, "ACST":34200, "ACDT":37800, "AWST":28800]
            let zone = offsets[abbreviation].flatMap(TimeZone.init(secondsFromGMT:)) ?? TimeZone(abbreviation:abbreviation)
            let hasZone = abbreviation.range(of:#"^[A-Z]{2,5}$"#,options:.regularExpression) != nil && abbreviation != "AM" && abbreviation != "PM"
            if hasZone && zone == nil { return "" }
            let text = hasZone ? String(raw.dropLast(abbreviation.count)).trimmingCharacters(in:.whitespaces) : raw
            for formatter in formatters {
                formatter.timeZone = zone ?? .current
                if let date = formatter.date(from: text) { return iso.string(from: date) }
            }
            return ""
        }
        var rows: [[String: Any]] = []
        // Each activity is an "outer-cell" block; its title + timestamp live
        // in the nested "content-cell" div, e.g. "Searched for X<br>1 Jan 2026, ...".
        for block in html.components(separatedBy: "outer-cell").dropFirst() {
            guard let contentRange = block.range(of: "content-cell"),
                  let tagEnd = block[contentRange.upperBound...].firstIndex(of: ">") else { continue }
            let contentStart = block.index(after: tagEnd)
            guard let contentEnd = block.range(of: "</div>", range: contentStart..<block.endIndex) else { continue }
            var content = String(block[contentStart..<contentEnd.lowerBound])
            content = content.replacingOccurrences(of: #"<br\s*/?>"#, with: "\n", options: .regularExpression)
            content = content.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            content = content.replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&#39;", with: "'")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
            let lines = content.components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard let title = lines.first else { continue }
            let time = lines.dropFirst().map(parseTimestamp).first(where: { !$0.isEmpty }) ?? ""
            let inferredHeader = title.hasPrefix("Watched ") ? "YouTube" :
                (title.hasPrefix("Directions to ") || title.hasPrefix("Viewed area ") ? "Maps" : header)
            rows.append(["header": inferredHeader, "title": title, "time": time])
        }
        return rows
    }
}
