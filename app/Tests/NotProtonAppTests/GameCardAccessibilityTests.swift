import Foundation
import Testing

@testable import NotProtonApp

@Suite("Game card with VoiceOver")
struct GameCardAccessibilityTests {
    @Test("Pressing a game card selects it, and the star's label never leads the card's")
    func gameCard() throws {
        let card = try SourceScan.body(of: "GameCard: View", in: "Library/Views/GameCard.swift")
        #expect(card.contains(".accessibilityAction { onSelect() }"))
        let star = try #require(card.range(of: "FavoriteStar(isOn:"))
        #expect(card[star.upperBound...].prefix(200).contains(".accessibilityHidden(true)"))
    }
}
