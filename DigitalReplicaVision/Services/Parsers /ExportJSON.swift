import Foundation

/// Decode rows independently so a malformed element cannot discard valid neighbours.
enum ExportJSON {
    static func object(_ data: Data) -> Any? {
        guard let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        return (object as? [String: Any])?["content"] ?? object
    }
    static func dictionaries(_ value: Any?) -> [[String: Any]] {
        (value as? [Any] ?? []).compactMap { $0 as? [String: Any] }
    }
    static func rows(_ data: Data, keys: [String] = []) -> [[String: Any]] {
        let value = object(data)
        if value is [Any] { return dictionaries(value) }
        let root = value as? [String: Any]
        for key in keys where root?[key] is [Any] { return dictionaries(root?[key]) }
        return []
    }
}
