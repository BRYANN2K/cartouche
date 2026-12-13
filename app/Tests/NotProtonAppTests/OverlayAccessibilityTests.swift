import Foundation
import Testing

@testable import NotProtonApp

@Suite("In-game menu with VoiceOver")
struct OverlayAccessibilityTests {
    @Test("The in-game menu's switches, sliders and HUD corners read a label")
    func overlayControls() throws {
        for type in ["OverlaySwitch: View", "OverlaySlider: View"] {
            let view = try SourceScan.body(of: type, in: "Overlay/OverlayControls.swift")
            #expect(view.contains("let label: String"), "\(type)")
            #expect(view.contains(".accessibilityLabel(Text(verbatim: label))"), "\(type)")
        }
        let corners = try SourceScan.body(of: "CornerPicker: View", in: "Overlay/OverlayControls.swift")
        #expect(corners.contains("PageCornerPicker.name"))
        let rows = try SourceScan.text("Overlay/OverlaySectionView.swift")
        #expect(!rows.contains("OverlaySwitch(isOn:") && !rows.contains("OverlaySlider(value:"))
    }
}
