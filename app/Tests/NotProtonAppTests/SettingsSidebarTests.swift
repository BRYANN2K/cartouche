import AppKit
import Foundation
import Testing

@testable import NotProtonApp

@Suite("Settings sidebar")
struct SettingsSidebarTests {
    // The row's chrome around its title: list padding, row padding, icon and spacing
    static let chrome: CGFloat = 10 * 2 + 8 + 10 + 20 + 9 + 4
    static let keys: [String.LocalizationValue] = ["General", "Library", "Accounts", "Steam", "Wine Prefixes", "Runners",
                                                    "Privacy", "Consoles", "Controllers", "Agents", "Resources",
                                                    "In-Game Menu", "Advanced"]

    @Test("Every tab title fits a selected row, in English and French")
    func titlesFit() throws {
        let french = try #require(Bundle.module.path(forResource: "fr", ofType: "lproj").flatMap(Bundle.init(path:)))
        let english = try #require(Bundle.module.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        for bundle in [english, french] {
            for key in Self.keys {
                let title = String(localized: key, bundle: bundle)
                let width = (title as NSString).size(withAttributes: [.font: font]).width
                #expect(width + Self.chrome <= SettingsWindow.sidebarWidth, "\(title) needs \(width + Self.chrome) pt")
            }
        }
        #expect(SettingsTab.allCases.count == Self.keys.count)
    }
}
