import Foundation
import Testing

// SwiftUI builds its accessibility tree only for a live assistive client, so a hosted view shows
// none of it in a test: these read the views' source for what VoiceOver gets, as QAEnvironmentTests
// reads it for URLs. The QA night of 2026-11-05 checked the same in the running app through the AX API.
enum SourceScan {
    static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/NotProtonApp")

    static func text(_ file: String) throws -> String {
        try String(contentsOf: sources.appending(path: file), encoding: .utf8)
    }

    // The declaration of one type, up to the next top-level type
    static func body(of type: String, in file: String) throws -> String {
        let text = try text(file)
        let start = try #require(text.range(of: "struct \(type)"))
        let rest = text[start.upperBound...]
        let end = rest.range(of: "\nstruct ")?.lowerBound ?? rest.range(of: "\nprivate struct ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }
}
