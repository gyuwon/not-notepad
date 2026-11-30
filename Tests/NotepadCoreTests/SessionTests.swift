import Foundation
import Testing
@testable import NotepadCore

@Suite struct SessionTests {
    private func untitled(_ text: String) -> SessionTab {
        SessionTab(path: nil, unsavedText: text, encoding: .utf8, lineEnding: .lf)
    }

    private func file(_ path: String, unsaved: String? = nil) -> SessionTab {
        SessionTab(path: path, unsavedText: unsaved, encoding: .utf16LE, lineEnding: .crlf, selection: 3, zoom: 150)
    }

    @Test func pruningDropsEmptyUntitledTabsAndEmptyWindows() {
        let session = Session(windows: [
            SessionWindow(tabs: [untitled(""), file("/a.txt"), untitled("note")], selectedTab: 2),
            SessionWindow(tabs: [untitled("")]),
        ])
        #expect(session.pruned() == Session(windows: [
            SessionWindow(tabs: [file("/a.txt"), untitled("note")], selectedTab: 1),
        ]))
    }

    @Test func pruningMovesSelectionToPrecedingTabWhenSelectedTabIsDropped() {
        let session = Session(windows: [
            SessionWindow(tabs: [file("/a.txt"), file("/b.txt"), untitled("")], selectedTab: 2),
        ])
        #expect(session.pruned().windows[0].selectedTab == 1)
    }

    @Test func pruningKeepsUntitledTabsWithText() {
        #expect(!untitled(" ").isEmptyUntitled)
        #expect(untitled("").isEmptyUntitled)
        #expect(!file("/a.txt").isEmptyUntitled)
    }
}

@Suite struct SessionStoreTests {
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("NotepadSessionTests-\(UUID().uuidString)")

    @Test func roundTripsSession() throws {
        let store = SessionStore(directory: directory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let session = Session(windows: [
            SessionWindow(
                tabs: [
                    SessionTab(path: nil, unsavedText: "한글 메모", encoding: .utf8BOM, lineEnding: .crlf, selection: 2, zoom: 120),
                    SessionTab(path: "/tmp/a.txt", unsavedText: nil, encoding: .ansi, lineEnding: .cr),
                ],
                selectedTab: 1,
                frame: "{{10, 20}, {800, 600}}"
            ),
        ])
        try store.save(session)
        #expect(store.load() == session)
    }

    @Test func loadReturnsNilWithoutFile() {
        #expect(SessionStore(directory: directory).load() == nil)
    }

    @Test func loadReturnsNilForCorruptFile() throws {
        let store = SessionStore(directory: directory)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: store.fileURL)
        #expect(store.load() == nil)
    }

    @Test func savingEmptySessionRemovesFile() throws {
        let store = SessionStore(directory: directory)
        defer { try? FileManager.default.removeItem(at: directory) }
        try store.save(Session(windows: [SessionWindow(tabs: [SessionTab(path: nil, unsavedText: "x", encoding: .utf8, lineEnding: .lf)])]))
        try store.save(Session(windows: []))
        #expect(!FileManager.default.fileExists(atPath: store.fileURL.path))
    }
}
