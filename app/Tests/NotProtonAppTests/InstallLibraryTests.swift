import Foundation
import SwiftUI
import Testing

@testable import NotProtonApp

@MainActor
@Suite("Installer in the library")
struct InstallLibraryTests {

    @Test("A finished install is listed under Windows Installers with its exe and Steam App ID")
    func listed() throws {
        let work = try scratchDirectory("installer-library")
        let defaults = ScratchDefaults()
        let model = LibraryModel(store: LibraryStore(folder: work), defaults: defaults.defaults)
        model.otherGames = [Game(id: "console:x", source: .console("NES"), name: "Console Game", installed: true)]

        let installs = work.appending(path: "installs")
        let folder = try GameFolder.fresh(for: "Sample Game", in: installs)
        let game = InstalledGame(id: folder.root.lastPathComponent, name: "Sample Game", appID: 632_470, runnerID: "r",
                                 prefix: folder.prefix.path, exe: folder.prefix.appending(path: "drive_c/Games/Sample Game/game.exe").path,
                                 installedAt: Date(), installerFolder: "/x", redistributables: ["d3dx9"])
        try InstalledGames.save(game, in: folder)
        #expect(!FileManager.default.fileExists(atPath: folder.attempt.path))

        model.showInstalledGames(InstalledGames.all(in: installs))
        model.showInstalledGames(InstalledGames.all(in: installs))
        let listed = model.games(in: .source(.installer))
        #expect(listed.map(\.name) == ["Sample Game"])
        #expect(listed.first?.steamAppID == 632_470)
        #expect(listed.first?.installed == true)
        #expect(listed.first?.executable?.lastPathComponent == "game.exe")
        #expect(model.otherGames.contains { $0.source == .console("NES") })
    }

    @Test("An installer or store game's Cartouche sessions fill its Last Played and Play Time")
    func sessionsReachLibrary() throws {
        let work = try scratchDirectory("installer-sessions")
        let defaults = ScratchDefaults()
        let model = LibraryModel(store: LibraryStore(folder: work), defaults: defaults.defaults)
        let ended = Date(timeIntervalSince1970: 1_800_000_000)
        let installed = InstalledGame(id: "sample", name: "Sample Game", appID: 632_470, runnerID: "r", prefix: "/p",
                                      exe: "/p/game.exe", installedAt: ended, installerFolder: "/x", redistributables: [])
        var store = Game(id: "epic:x", source: .epic, name: "Store Game", installed: true)
        store.compatAppID = 1_000
        model.otherGames = [store, Game(id: "epic:y", source: .epic, name: "Never Played", installed: true)]
        let other = InstalledGame(id: "other", name: "Another Game", appID: nil, runnerID: "r", prefix: "/q",
                                  exe: "/q/game.exe", installedAt: ended, installerFolder: "/y", redistributables: [])
        model.showInstalledGames([other, installed])
        #expect(model.recentlyPlayed.isEmpty)

        func play(_ appID: Int, minutes: Double, ended: Date) -> GamePlay? {
            GamePlay.summarize([StoredSession(appID: appID, setup: PlaySetup(runnerID: "r", translation: .rosetta),
                                              runnerName: "r", started: ended.addingTimeInterval(-minutes * 60),
                                              ended: ended, measurement: .on)])
        }
        model.sessionPlays = [632_470: play(632_470, minutes: 95, ended: ended)!,
                              1_000: play(1_000, minutes: 5, ended: ended.addingTimeInterval(-3600))!]
        let game = try #require(model.game("installer:sample"))
        #expect(game.lastPlayed == ended)
        #expect(game.playtimeMinutes == 95)
        #expect(model.game("epic:x")?.playtimeMinutes == 5)
        #expect(model.game("epic:x")?.lastPlayed == ended.addingTimeInterval(-3600))
        #expect(model.game("epic:y")?.lastPlayed == nil)
        #expect(model.recentlyPlayed.map(\.name) == ["Sample Game"])
        model.sort = .playTime
        #expect(model.games(in: .source(.installer)).map(\.name) == ["Sample Game", "Another Game"])
    }

    @Test("Loaded sessions are handed to the library")
    func playsHandedOver() async throws {
        let work = try scratchDirectory("installer-plays")
        let scratch = ScratchDefaults()
        let store = PerformanceStore(folder: work.appending(path: "performance"))
        try store.add(StoredSession(appID: 632_470, setup: PlaySetup(runnerID: "r", translation: .rosetta), runnerName: "r",
                                    started: Date(timeIntervalSince1970: 0), ended: Date(timeIntervalSince1970: 600),
                                    measurement: .on), folder: "s")
        let performance = PerformanceModel(store: store, defaults: scratch.defaults)
        let model = LibraryModel(store: LibraryStore(folder: work), defaults: scratch.defaults)
        performance.onPlaysChanged = { model.sessionPlays = $0 }
        await performance.refresh()
        #expect(model.sessionPlays[632_470]?.played == 600)
    }

    @Test("Back from an installer opened from Add Games closes the sheet, then hands back to Add Games")
    func backToAddGames() async throws {
        let work = try scratchDirectory("installer-back")
        let center = InstallCenter(notifier: RecordingNotifier())
        center.sheet.tool = { work.appending(path: "no-innoextract").path }
        center.sheet.loadRunners = { [] }
        center.compat = { nil }
        let returned = Box(0)
        center.open([work], back: { returned.value += 1 })
        #expect(center.sheet.step == .analysis)
        #expect(await waitFor { !center.sheet.isAnalyzing })
        center.sheet.back()
        #expect(!center.isSheetPresented)
        #expect(returned.value == 0)
        center.sheetDismissed()
        #expect(returned.value == 1)
        #expect(center.sheet.step == .drop)
        center.sheetDismissed()
        #expect(returned.value == 1)

        // Opened on its own, Back stays in the sheet at its drop step
        center.open([work])
        center.sheet.back()
        #expect(center.isSheetPresented)
        #expect(center.sheet.step == .drop)
        center.sheetDismissed()
        #expect(returned.value == 1)
    }

    @Test("Opening the center without a folder shows the drop step")
    func openDrop() {
        let center = InstallCenter(notifier: RecordingNotifier())
        center.open()
        #expect(center.isSheetPresented)
        #expect(center.sheet.step == .drop)
    }

    @Test("A ready free Wine build can run installs, with its own Wine")
    func freeWineBuild() throws {
        let runners = try scratchDirectory("runners")
        let loader = WineRunnerInstaller.folder(for: "wine-11.0", runners: runners).appending(path: "bin/wine")
        try FileManager.default.createDirectory(at: loader.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n".utf8).write(to: loader)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: loader.path)
        let runner = Runner(id: "wine-11.0", kind: .wineBuild, version: "11.0", displayVersion: "11.0", flavors: [.rosetta],
                            state: .ready, build: nil, source: nil, isInstalled: true)
        #expect(InstallRunners.choices(RunnerRegistry(runners: [runner])).map(\.id) == ["wine-11.0"])
        #expect(InstallRunners.wine(for: runner, runners: runners)?.loader.path == loader.path)
    }
}
