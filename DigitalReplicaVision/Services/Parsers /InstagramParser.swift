import Foundation

enum InstagramParser {
    static func parseTopics(_ data: Data) -> [String] {
        ExportJSON.rows(data, keys: ["topics_your_topics"]).compactMap { row in
            let map = row["string_map_data"] as? [String: Any]
            let name = map?["Name"] as? [String: Any]
            guard let value = name?["value"] as? String, !value.isEmpty else { return nil }
            return value
        }
    }
    /// Read explicit exported interests only; viewed ads and subscription settings are not interests.
    static func parseAdInterests(_ data: Data) -> [String] {
        guard let root = ExportJSON.object(data) as? [String: Any] else { return [] }
        var values: [String] = []
        for key in ["interests", "ads_interests", "inferred_data_ig_interest", "interests_v2"] {
            if let strings = root[key] as? [String] { values += strings }
            for row in ExportJSON.dictionaries(root[key]) {
                if let title = row["title"] as? String { values.append(title) }
                if let map = row["string_map_data"] as? [String: Any] {
                    for field in ["Interest", "Name"] {
                        if let value = (map[field] as? [String: Any])?["value"] as? String { values.append(value) }
                    }
                }
            }
        }
        var seen = Set<String>()
        return values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    static func parseSearches(_ data: Data) -> [String] {
        ExportJSON.rows(data, keys: ["searches_keyword"]).compactMap { row in
            let map = row["string_map_data"] as? [String: Any]
            let search = map?["Search"] as? [String: Any]
            guard let value = search?["value"] as? String else { return nil }
            let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        }
    }
}
