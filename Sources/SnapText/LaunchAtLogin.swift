import AppKit
import ServiceManagement

/// Whether macOS opens SnapText when the user logs in.
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Turns it on the first time SnapText runs, so the shortcuts and the history keep working after the Mac
    /// restarts. From then on the user's own choice stands. Quiet if macOS refuses, as for a development build.
    static func turnOnFirstTime() {
        guard !Preferences.hasSetUpLaunchAtLogin else { return }
        Preferences.hasSetUpLaunchAtLogin = true
        try? SMAppService.mainApp.register()
    }

    /// Turns it on or off. Explains in an alert if macOS refuses.
    static func set(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }
}
