import Foundation
import Testing
import ZIPFoundation
@testable import DigitalReplicaVision

/// Real-world export shapes that used to fail to upload (made-up data only).
@MainActor
struct UploadArchiveTests {
    /// X/Twitter marks every entry as ZIP64 and puts the first at offset 0, which the
    /// zip library used to read as an empty archive ("No usable Twitter / X records found").
    @Test func twitterZip64ExportImports() throws {
        let zip = Data(base64Encoded: "UEsDBC0ACAgIAAAAAAAAAAAA//////////8OABQAZGF0YS90d2VldHMuanMBABAAAAAAAAAAAAAAAAAAAAAAACvPzEvJL9eLDHHRKylPTS0p1itILCoxULBViFaIBQBQSwcI0bkHgR8AAAAAAAAAHQAAAAAAAABQSwMELQAICAgAAAAAAAAAAAD//////////wwAFABkYXRhL2xpa2UuanMBABAAAAAAAAAAAAAAAAAAAAAAAH3MsQrCMBSF4b1PcchcgjoKLuLinkXE4WKu5dKYhvSWKNJ3t+kquJ3zD1+R6IdiL+5kg/RsE2Xd4IBrA3xgajPY16mFWc++PrM1LcxjCsHxS9fi8ltiB0LkgoEUTwk9AqkyMt8lLcyMuf3L7n7Y4+Q7XjCmgJQ5QTzTuFLN7QtQSwcIStZgBn8AAAAAAAAAvAAAAAAAAABQSwECLQMtAAgICAAAAAAA0bkHgf//////////DgAcAAAAAAAAAAAApIH/////ZGF0YS90d2VldHMuanMBABgAHQAAAAAAAAAfAAAAAAAAAAAAAAAAAAAAUEsBAi0DLQAICAgAAAAAAErWYAb//////////wwAHAAAAAAAAAAAAKSB/////2RhdGEvbGlrZS5qcwEAGAC8AAAAAAAAAH8AAAAAAAAAdwAAAAAAAABQSwYGLAAAAAAAAAAtAC0AAAAAAAAAAAACAAAAAAAAAAIAAAAAAAAArgAAAAAAAABMAQAAAAAAAFBLBgcAAAAA+gEAAAAAAAABAAAAUEsFBgAAAAACAAIArgAAAEwBAAAAAA==")!
        let archive = try Archive(data: zip, accessMode: .read)
        #expect(archive.map(\.path) == ["data/tweets.js", "data/like.js"])
        let result = try ArchiveImporter.scan(archive, platform: .twitter, replacing: ParticipantData())
        #expect(result.data.twitterLikes == ["Trying a new oat milk latte recipe", "Budget meal prep ideas"])
        #expect(result.data.twitterTweets.isEmpty)
    }

    /// Google Takeout parts zipped together into one zip (with one part duplicated)
    /// used to fail with "No Google activity files found".
    @Test func googleTakeoutPartsInsideAZipImport() throws {
        func zip(_ files: [(String, Data)]) throws -> Data {
            let archive = try Archive(accessMode: .create)
            for (name, data) in files {
                try archive.addEntry(with: name, type: .file, uncompressedSize: Int64(data.count)) { offset, size in
                    data.subdata(in: Int(offset)..<Int(offset) + size)
                }
            }
            return archive.data!
        }
        let recent = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-86_400))
        let search = Data(#"[{"header":"Search","title":"Searched for cheap dinner ideas","time":"\#(recent)"}]"#.utf8)
        let part1 = try zip([("Takeout/My Activity/Search/MyActivity.json", search)])
        let part2 = try zip([("Takeout/Drive/notes.txt", Data("not activity".utf8))])
        let outer = try zip([("google/takeout-1-001.zip", part1), ("google/takeout-2-001.zip", part2),
                             ("google/takeout-1-001 2.zip", part1)])
        let result = try ArchiveImporter.scan(try Archive(data: outer, accessMode: .read), platform: .google, replacing: ParticipantData())
        #expect(result.data.googleSearches == ["cheap dinner ideas"])
        #expect(result.status.details.contains { $0.hasPrefix("Skipped duplicate") })
    }

    /// Current Instagram exports have searches but no your_topics.json; that is a
    /// complete upload, not one flagged as missing data.
    @Test func instagramExportWithoutTopicsFileIsComplete() throws {
        let archive = try Archive(accessMode: .create)
        let searches = Data(#"{"searches_keyword":[{"string_map_data":{"Search":{"value":"easy pasta"}}},{"string_map_data":{"Search":{"value":"oat milk"}}},{"string_map_data":{"Search":{"value":"aldi specials"}}}]}"#.utf8)
        try archive.addEntry(with: "logged_information/recent_searches/word_or_phrase_searches.json", type: .file,
                             uncompressedSize: Int64(searches.count)) { offset, size in
            searches.subdata(in: Int(offset)..<Int(offset) + size)
        }
        let result = try ArchiveImporter.scan(try Archive(data: archive.data!, accessMode: .read), platform: .instagram, replacing: ParticipantData())
        #expect(result.data.instagramSearches == ["easy pasta", "oat milk", "aldi specials"])
        #expect(!result.status.isPartial)
        #expect(result.status.summary == "3 keyword searches")
    }

    /// The picked file is copied into the app before it is opened, and a file that
    /// isn't on the device gives a clear message instead of "No such file or directory".
    @Test func pickedFileIsCopiedBeforeOpening() throws {
        let original = FileManager.default.temporaryDirectory.appendingPathComponent("picked-\(UUID().uuidString).zip")
        try Data("zip bytes".utf8).write(to: original)
        defer { try? FileManager.default.removeItem(at: original) }
        let copy = try UploadView.localCopy(of: original)
        defer { try? FileManager.default.removeItem(at: copy) }
        #expect(copy != original)
        #expect(try Data(contentsOf: copy) == Data("zip bytes".utf8))

        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("not-downloaded.zip")
        #expect {
            _ = try UploadView.localCopy(of: missing)
        } throws: { error in
            error.localizedDescription.contains("not downloaded to this headset")
        }
    }
}
