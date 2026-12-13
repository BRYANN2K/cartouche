import Foundation
import Testing

@testable import NotProtonApp

@Suite("Menu bar item with VoiceOver")
struct StatusItemAccessibilityTests {
    @Test("The menu bar item reads « Cartouche », not its glyph's asset name")
    func statusItem() throws {
        #expect(CartoucheApp.statusItemName == "Cartouche")
        let label = try SourceScan.body(of: "StatusItemLabel: View", in: "App/StatusItemMenu.swift")
        #expect(label.contains(".accessibilityLabel(Text(verbatim: CartoucheApp.statusItemName))"))
        let app = try SourceScan.text("App.swift")
        #expect(app.contains("StatusItemLabel()"))
    }
}
