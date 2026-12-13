import Foundation
import Testing
@testable import NotProtonApp

@MainActor
@Suite("Store games owned on Steam")
struct SteamTwinTests {

    static func steam(_ name: String, _ appID: Int) -> Game {
        var game = Game(id: "steam:\(appID)", source: .steam, name: name, installed: false)
        game.steamAppID = appID
        return game
    }

    @Test("A Ubisoft or EA game installs as the Steam game of the same name or compat app")
    func twin() throws {
        let uno = Self.steam("UNO", 470_220), siege = Self.steam("Tom Clancy's Rainbow Six Siege", 359_550)
        let scene = try LibrarySortTests.Scene("steam-twin", steam: [uno, siege, Self.steam("Hades", 1_145_360)])
        defer { scene.fixture.remove() }
        let ubisoftUno = Game(id: "ubisoft:3360", source: .ubisoft, name: "UNO™", installed: false)
        #expect(scene.model.steamTwin(of: ubisoftUno)?.steamAppID == 470_220)
        var matched = Game(id: "ubisoft:635", source: .ubisoft, name: "Siege X", installed: false)
        matched.compatAppID = 359_550
        #expect(scene.model.steamTwin(of: matched)?.steamAppID == 359_550)
        #expect(scene.model.steamTwin(of: Game(id: "ea:1", source: .ea, name: "Hades", installed: false))?.steamAppID == 1_145_360)
    }

    @Test("No twin for an installed game, another store, or a title Steam does not have")
    func noTwin() throws {
        let scene = try LibrarySortTests.Scene("steam-twin-none", steam: [Self.steam("UNO", 470_220)])
        defer { scene.fixture.remove() }
        #expect(scene.model.steamTwin(of: Game(id: "ubisoft:3360", source: .ubisoft, name: "UNO", installed: true)) == nil)
        #expect(scene.model.steamTwin(of: Game(id: "epic:uno", source: .epic, name: "UNO", installed: false)) == nil)
        #expect(scene.model.steamTwin(of: Game(id: "ubisoft:5595", source: .ubisoft, name: "Trackmania", installed: false)) == nil)
        #expect(scene.model.steamTwin(of: Game(id: "ubisoft:1", source: .ubisoft, name: "™", installed: false)) == nil)
    }

    @Test("The panel says the launcher is opening, then the download's progress")
    func jobLabel() {
        let job = StoreJob(gameID: "ubisoft:3360", title: "UNO", kind: .install)
        #expect(GamePanel.jobLabel(job, store: .ubisoft) == String(localized: "Waiting…"))
        job.phase = .running
        #expect(GamePanel.jobLabel(job, store: .ubisoft) == String(localized: "Opening \(GameSource.ubisoft.name)…"))
        #expect(GamePanel.jobLabel(job, store: .epic) == String(localized: "Downloading") + "…")
        job.fraction = 0.34
        #expect(GamePanel.jobLabel(job, store: .ubisoft).hasPrefix(String(localized: "Downloading")))
        #expect(GamePanel.jobLabel(job, store: .ubisoft).contains("34"))
    }

    @Test("Without a store job the menu offers Install")
    func menuInstalling() throws {
        let scene = try LibrarySortTests.Scene("steam-twin-menu")
        defer { scene.fixture.remove() }
        let game = Game(id: "ubisoft:3360", source: .ubisoft, name: "UNO", installed: false)
        let first = GameMenu.items(for: game, in: scene.model).first
        #expect(first?.title == String(localized: "Install"))
    }
}

@Suite("Steam license links")
struct SteamAgreementURLTests {

    @Test("Steam's plain-http EULA link opens over https, other http links stay out")
    func agreementURL() {
        #expect(SteamInstallCenter.agreementURL("http://store.steampowered.com//eula/470220_eula_0?l=english&cc=BE&client=1")?.absoluteString
                == "https://store.steampowered.com/eula/470220_eula_0?l=english&cc=BE&client=1")
        #expect(SteamInstallCenter.agreementURL("https://www.ubisoft.com/legal")?.absoluteString == "https://www.ubisoft.com/legal")
        #expect(SteamInstallCenter.agreementURL("http://example.com/eula") == nil)
        #expect(SteamInstallCenter.agreementURL("http://steampowered.com.evil.example/eula") == nil)
        #expect(SteamInstallCenter.agreementURL("file:///etc/passwd") == nil)
    }
}
