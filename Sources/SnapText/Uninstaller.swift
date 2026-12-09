import AppKit
import ServiceManagement

/// Notices when the SnapText app is moved to the Trash or deleted. macOS keeps an app running after that, and a menu
/// bar app shows no sign of it in the Dock, so without this its shortcuts and clipboard history would seem to
/// outlive it.
final class TrashWatcher {
    /// Called once the app is in the Trash or gone.
    var onTrashed: () -> Void = {}

    /// Where the app was when it started.
    let originalPath: String
    /// Finds the app wherever it is moved to, which a path cannot.
    private let bookmark: Data?
    private var source: DispatchSourceFileSystemObject?

    /// Watches `app`, which tests set to a folder of their own.
    init(app: URL = Bundle.main.bundleURL) {
        originalPath = app.path(percentEncoded: false)
        bookmark = try? app.bookmarkData()
    }

    /// Whether the app is in the Trash, or deleted.
    var isTrashed: Bool {
        guard let bookmark else { return !FileManager.default.fileExists(atPath: originalPath) }
        var isStale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: .withoutUI, bookmarkDataIsStale: &isStale)
        else { return true }
        // The user's Trash is ~/.Trash, and each other disk has its own .Trashes.
        return url.standardizedFileURL.pathComponents.contains { $0 == ".Trash" || $0 == ".Trashes" }
    }

    /// Watches the app's folder. Moving it, to the Trash or anywhere else, renames it, and deleting it deletes it,
    /// so the system says when to look without any polling.
    func start() {
        guard source == nil else { return }
        let descriptor = open(originalPath, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.rename, .delete], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.check() }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        self.source = source
    }

    func stop() {
        source?.cancel()
        source = nil
    }

    private func check() {
        guard isTrashed else { return }
        stop()
        onTrashed()
    }
}

/// Removes SnapText and everything it keeps from this Mac.
enum Uninstaller {
    private static let bundleID = Bundle.main.bundleIdentifier ?? "com.tausif.SnapText"

    /// Stops SnapText opening at login, unless a newer copy has taken the old one's place, as happens when an update
    /// is dragged over it in Finder. That copy shares the login item.
    static func removeLoginItem(ifNothingAt path: String) {
        guard !FileManager.default.fileExists(atPath: path) else { return }
        try? SMAppService.mainApp.unregister()
    }

    /// Removes the login item, the settings, the clipboard history, the caches and the permissions, then deletes the
    /// app itself. Returns false if the app could be neither deleted nor moved to the Trash.
    static func removeEverything() -> Bool {
        try? SMAppService.mainApp.unregister()
        UserDefaults.standard.removePersistentDomain(forName: bundleID)
        for url in dataLocations {
            try? FileManager.default.removeItem(at: url)
        }
        for service in ["ScreenCapture", "Accessibility"] {
            resetPermission(service)
        }
        return deleteApp()
    }

    /// The folders and files SnapText, or macOS on its behalf, keeps outside the app.
    private static var dataLocations: [URL] {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        var urls = [
            ClipboardHistory.standardFile.deletingLastPathComponent(),
            library.appending(path: "Caches/\(bundleID)"),
            library.appending(path: "Preferences/\(bundleID).plist"),
            library.appending(path: "Saved Application State/\(bundleID).savedState"),
            library.appending(path: "HTTPStorages/\(bundleID)"),
        ]
        // macOS keeps per-app caches, such as compiled graphics shaders, in a private folder too.
        for name in [_CS_DARWIN_USER_CACHE_DIR, _CS_DARWIN_USER_TEMP_DIR] {
            if let folder = systemFolder(name) { urls.append(folder.appending(path: bundleID)) }
        }
        return urls
    }

    private static func systemFolder(_ name: Int32) -> URL? {
        let length = confstr(name, nil, 0)
        guard length > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: length)
        guard confstr(name, &buffer, length) > 0 else { return nil }
        let path = buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    /// Takes SnapText off a list in System Settings → Privacy & Security.
    private static func resetPermission(_ service: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", service, bundleID]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
        process.waitUntilExit()
    }

    /// Deletes the app, or moves it to the Trash if it cannot be deleted. A running app can delete itself: macOS
    /// keeps its code in memory until it quits.
    private static func deleteApp() -> Bool {
        let app = Bundle.main.bundleURL
        // A development build run with `swift run` has no app bundle, only the build folder.
        guard app.pathExtension == "app" else { return true }
        if (try? FileManager.default.removeItem(at: app)) != nil { return true }
        return (try? FileManager.default.trashItem(at: app, resultingItemURL: nil)) != nil
    }
}
