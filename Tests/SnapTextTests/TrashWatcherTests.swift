import Foundation
import Testing
@testable import SnapText

/// Uses a stand-in app folder, which these tests move to the real Trash and then delete from it.
@MainActor @Suite(.serialized) struct TrashWatcherTests {
    private func makeApp() throws -> URL {
        let app = FileManager.default.temporaryDirectory
            .appending(path: "TrashWatcherTests-\(UUID().uuidString).app", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        return app
    }

    /// Lets the main queue deliver the folder's events.
    private func waitFor(_ condition: () -> Bool) async throws {
        for _ in 0..<40 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func anAppInPlaceIsNotTrashed() throws {
        let app = try makeApp()
        defer { try? FileManager.default.removeItem(at: app) }
        #expect(!TrashWatcher(app: app).isTrashed)
    }

    @Test func movingTheAppToTheTrashIsNoticed() async throws {
        let app = try makeApp()
        let watcher = TrashWatcher(app: app)
        var trashed = false
        watcher.onTrashed = { trashed = true }
        watcher.start()
        defer { watcher.stop() }

        var inTrash: NSURL?
        try FileManager.default.trashItem(at: app, resultingItemURL: &inTrash)
        defer { if let inTrash { try? FileManager.default.removeItem(at: inTrash as URL) } }
        try await waitFor { trashed }

        #expect(trashed)
        #expect(watcher.isTrashed)
    }

    @Test func deletingTheAppIsNoticed() async throws {
        let app = try makeApp()
        let watcher = TrashWatcher(app: app)
        var trashed = false
        watcher.onTrashed = { trashed = true }
        watcher.start()
        defer { watcher.stop() }

        try FileManager.default.removeItem(at: app)
        try await waitFor { trashed }

        #expect(trashed)
    }

    @Test func movingTheAppElsewhereKeepsItRunning() async throws {
        let app = try makeApp()
        let moved = app.deletingLastPathComponent().appending(path: "Moved-\(app.lastPathComponent)")
        defer { try? FileManager.default.removeItem(at: moved) }
        let watcher = TrashWatcher(app: app)
        var trashed = false
        watcher.onTrashed = { trashed = true }
        watcher.start()
        defer { watcher.stop() }

        try FileManager.default.moveItem(at: app, to: moved)
        try await Task.sleep(for: .milliseconds(300))

        #expect(!trashed)
        #expect(!watcher.isTrashed)
    }
}
