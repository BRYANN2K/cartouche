import AppKit
import Testing

@testable import NotProtonApp

@MainActor
@Suite("Store sign-in window")
struct StoreSignInWindowTests {
    @Test("The Window menu neither offers the sign-in window nor lists it once it closed")
    func notInWindowMenu() throws {
        let window = NSWindow(contentRect: .init(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        #expect(!window.isExcludedFromWindowsMenu)
        window.contentView?.addSubview(ExcludedFromWindowsMenu.Anchor())
        #expect(window.isExcludedFromWindowsMenu)

        #expect(try SourceScan.body(of: "StoreSignInWindow: View", in: "Stores/StoreSignInWindow.swift")
            .contains(".background(ExcludedFromWindowsMenu())"))
        let app = try SourceScan.text("App.swift")
        let scene = try #require(app.range(of: "Window(\"Sign In\", id: Self.signInWindow)"))
        #expect(app[scene.upperBound...].prefix(200).contains(".commandsRemoved()"))
    }
}
