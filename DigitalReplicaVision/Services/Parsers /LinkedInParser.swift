//
//  LinkedInParser.swift
//  DigitalReplicaVision
//
//  Created by Aya Issa on 3/7/2026.
//

import Foundation

enum LinkedInParser {

    // MARK: - Public API

    /// Single-file path: a participant hands the app `Profile.csv` directly.
    /// Returns a short summary string (headline, summary, industry) stored in
    /// `AppState.participantData.LinkedInTitle`.
    static func parseProfile(_ data: Data) -> String {
        parseArchive(["profile.csv": data])
    }

    /// Full-archive path: the LinkedIn export ("Basic_LinkedInDataExport_*.zip")
    /// contains one CSV per section. The original project's frontend
    /// (LinkedInDataUpload.jsx) read several of these to derive objective
    /// cues for its narcissism/intelligence models. Those trained models
    /// aren't part of the on-device Apple Intelligence pipeline, so instead
    /// we pull the *human-readable* content out of the same files —
    /// headline, industry, roles, skills, education — to give the language
    /// model a much richer LinkedIn picture than a lone headline.
    ///
    /// `files` is keyed by lowercased filename (e.g. "positions.csv").
    static func parseArchive(_ files: [String: Data]) -> String {
        var parts: [String] = []

        // Profile.csv — Headline, Summary, Industry
        if let rows = rows(from: files["profile.csv"]), rows.count >= 2 {
            let headers = rows[0], values = rows[1]
            let headline = value("Headline", headers, values)
            let summary  = value("Summary",  headers, values)
            let industry = value("Industry", headers, values)
            if !headline.isEmpty { parts.append("Headline: \(headline)") }
            if !industry.isEmpty { parts.append("Industry: \(industry)") }
            if !summary.isEmpty  { parts.append("Profile summary: \(summary)") }
        }

        // Positions.csv — job Title @ Company Name (most recent first, capped)
        if let rows = rows(from: files["positions.csv"]), rows.count >= 2 {
            let headers = rows[0]
            let roles: [String] = rows.dropFirst().compactMap { row in
                let title = value("Title", headers, row)
                let company = value("Company Name", headers, row)
                switch (title.isEmpty, company.isEmpty) {
                case (false, false): return "\(title) at \(company)"
                case (false, true):  return title
                case (true, false):  return company
                default:             return nil
                }
            }
            if !roles.isEmpty {
                parts.append("Roles: " + roles.prefix(8).joined(separator: "; "))
            }
        }

        // Education.csv — Degree Name, School Name
        if let rows = rows(from: files["education.csv"]), rows.count >= 2 {
            let headers = rows[0]
            let schools: [String] = rows.dropFirst().compactMap { row in
                let school = value("School Name", headers, row)
                let degree = value("Degree Name", headers, row)
                switch (degree.isEmpty, school.isEmpty) {
                case (false, false): return "\(degree), \(school)"
                case (true, false):  return school
                case (false, true):  return degree
                default:             return nil
                }
            }
            if !schools.isEmpty {
                parts.append("Education: " + schools.prefix(4).joined(separator: "; "))
            }
        }

        // Skills.csv — Name column
        if let rows = rows(from: files["skills.csv"]), rows.count >= 2 {
            let headers = rows[0]
            let skills = rows.dropFirst().map { value("Name", headers, $0) }.filter { !$0.isEmpty }
            if !skills.isEmpty {
                parts.append("Skills: " + skills.prefix(25).joined(separator: ", "))
            }
        }

        // Honors.csv — count only (objective cue, matches the original intent)
        if let rows = rows(from: files["honors.csv"]), rows.count >= 2 {
            let headers = rows[0]
            let count = rows.dropFirst().filter { !value("Title", headers, $0).isEmpty }.count
            if count > 0 { parts.append("Honors/awards listed: \(count)") }
        }

        // Preserve the objective inputs consumed by LinkedInDataUpload.jsx.
        let cues: [(String, String, String, Bool)] = [
            ("profile.csv", "Headline", "name_with_title", true),
            ("positions.csv", "Title", "num_professional_positions", false),
            ("endorsement_received_info.csv", "Skill Name", "num_endorsements", false),
            ("honors.csv", "Title", "share_honors", true),
            ("skills.csv", "Name", "num_skills", false),
            ("education.csv", "School Name", "share_schools", true)
        ]
        for (file, column, label, binary) in cues {
            guard let rows = rows(from: files[file]), rows.count >= 2, let headers = rows.first,
                  headers.contains(where: { $0.caseInsensitiveCompare(column) == .orderedSame }) else { continue }
            let count = rows.dropFirst().filter { !value(column, headers, $0).isEmpty }.count
            parts.append("\(label): \(binary ? min(count, 1) : count)")
        }
        if let rows = rows(from: files["ad_targeting.csv"]), let headers = rows.first {
            for column in ["Member Age", "Member Gender"] {
                if let stated = rows.dropFirst().map({ value(column, headers, $0) }).first(where: { !$0.isEmpty }) {
                    parts.append("LinkedIn-reported \(column): \(stated)")
                }
            }
        }

        return parts.joined(separator: ". ")
    }

    static func isValidCSV(_ data: Data) -> Bool { rows(from: data) != nil }

    // MARK: - CSV helpers

    /// Splits raw CSV bytes into rows of fields. Handles quoted fields that
    /// contain commas or newlines, and trims stray tab padding LinkedIn
    /// sometimes leaves inside cells (e.g. "18 to 24\t").
    private static func rows(from data: Data?) -> [[String]]? {
        guard let data, let text = String(data: data, encoding: .utf8) else { return nil }

        var rows: [[String]] = []
        var field = ""
        var row: [String] = []
        var inQuotes = false
        var iterator = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").replacingOccurrences(of: "\u{FEFF}", with: "").makeIterator()
        var pending: Character? = nil

        func nextChar() -> Character? {
            if let p = pending { pending = nil; return p }
            return iterator.next()
        }

        func endField() {
            row.append(field.trimmingCharacters(in: CharacterSet(charactersIn: " \t")))
            field = ""
        }
        func endRow() {
            endField()
            if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
            row = []
        }

        while let ch = nextChar() {
            if inQuotes {
                if ch == "\"" {
                    if let peek = iterator.next() {
                        if peek == "\"" { field.append("\"") }
                        else { inQuotes = false; pending = peek }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                switch ch {
                case "\"": inQuotes = true
                case ",":  endField()
                case "\r": break
                case "\n": endRow()
                default:   field.append(ch)
                }
            }
        }
        guard !inQuotes else { return nil }
        if !field.isEmpty || !row.isEmpty { endRow() }

        return rows.isEmpty ? nil : rows
    }

    private static func value(_ column: String, _ headers: [String], _ values: [String]) -> String {
        guard let idx = headers.firstIndex(where: {
            $0.caseInsensitiveCompare(column) == .orderedSame
        }), idx < values.count else { return "" }
        return values[idx].trimmingCharacters(in: .whitespacesAndNewlines)
    }
}


// Mirrors linkedin_parser.py + the CSV handling in the original project's
// LinkedInDataUpload.jsx. The visionOS app feeds this text into Apple
// Intelligence as context rather than into a separate trained model.
