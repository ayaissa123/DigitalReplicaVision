//
//  LinkedInParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum LinkedInParser {

    // Returns a summary string of key LinkedIn profile fields
    // stored in AppState.participantData.linkedInTitle
    static func parseProfile(_ data: Data) -> String {

        // Step 1 — convert bytes to text
        guard let csv = String(data: data, encoding: .utf8)
        else { return "" }

        // Step 2 — split into rows, skip empty lines
        let rows = csv
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard rows.count >= 2 else { return "" }

        // Step 3 — parse header row and data row
        let headers = parseCSVRow(rows[0])
        let values  = parseCSVRow(rows[1])

        // Step 4 — extract the 3 most useful fields
        let headline = value(for: "Headline", headers: headers, values: values)
        let summary  = value(for: "Summary",  headers: headers, values: values)
        let industry = value(for: "Industry", headers: headers, values: values)

        // Step 5 — combine into one summary string
        return [headline, summary, industry]
            .filter { !$0.isEmpty }
            .joined(separator: ". ")
    }

    // Splits a CSV row — handles quoted fields with commas inside
    private static func parseCSVRow(_ row: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        for char in row {
            if char == "\"" { inQuotes.toggle() }
            else if char == "," && !inQuotes {
                fields.append(current.trimmingCharacters(in: .init(charactersIn: "\"")))
                current = ""
            } else { current.append(char) }
        }
        fields.append(current.trimmingCharacters(in: .init(charactersIn: "\"")))
        return fields
    }

    // Looks up a value by column name
    private static func value(
        for column: String,
        headers: [String], values: [String]
    ) -> String {
        guard let idx = headers.firstIndex(where: {
            $0.caseInsensitiveCompare(column) == .orderedSame
        }), idx < values.count else { return "" }
        return values[idx]
    }
}


// this includes all the linkein data that the user inputs
