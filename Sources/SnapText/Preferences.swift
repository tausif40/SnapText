import Foundation

/// Settings that persist between launches.
enum Preferences {
    private static let defaults = UserDefaults.standard

    /// Whether copied text keeps the line breaks it has on screen, or is joined into one line.
    static var keepLineBreaks: Bool {
        get { defaults.object(forKey: "keepLineBreaks") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "keepLineBreaks") }
    }

    /// Whether every copy is confirmed with a notice. Off, only a copy that kept the user waiting is.
    static var showCopiedNotice: Bool {
        get { defaults.object(forKey: "showCopiedNotice") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "showCopiedNotice") }
    }

    static var shortcut: Shortcut {
        get { Shortcut(propertyList: defaults.object(forKey: "shortcut")) ?? .default }
        set { defaults.set(newValue.propertyList, forKey: "shortcut") }
    }

    static var historyShortcut: Shortcut {
        get { Shortcut(propertyList: defaults.object(forKey: "historyShortcut")) ?? .defaultHistory }
        set { defaults.set(newValue.propertyList, forKey: "historyShortcut") }
    }

    /// Whether SnapText has asked macOS for the Accessibility permission that pasting needs.
    static var hasAskedToPaste: Bool {
        get { defaults.bool(forKey: "hasAskedToPaste") }
        set { defaults.set(newValue, forKey: "hasAskedToPaste") }
    }

    /// Whether text the user copies is added to the clipboard history.
    static var keepsHistory: Bool {
        get { defaults.object(forKey: "keepsHistory") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "keepsHistory") }
    }

    /// Whether copies that password managers and similar apps mark as private, such as passwords, are saved in
    /// the history too. Off unless the user turns it on.
    static var savesPrivateCopies: Bool {
        get { defaults.bool(forKey: "savesPrivateCopies") }
        set { defaults.set(newValue, forKey: "savesPrivateCopies") }
    }

    /// Whether copying files or folders saves their locations in the history. Off unless the user turns it on;
    /// either way their names are not saved.
    static var savesFileLocations: Bool {
        get { defaults.bool(forKey: "savesFileLocations") }
        set { defaults.set(newValue, forKey: "savesFileLocations") }
    }

    /// Whether SnapText has turned on opening at login for the first time. After that the user's choice stands.
    static var hasSetUpLaunchAtLogin: Bool {
        get { defaults.bool(forKey: "hasSetUpLaunchAtLogin") }
        set { defaults.set(newValue, forKey: "hasSetUpLaunchAtLogin") }
    }

    /// Whether SnapText shows its icon in the menu bar. Off unless the user turns it on: the shortcuts and the
    /// SnapText window, opened from Spotlight or Launchpad, do everything the icon's menu does.
    static var showsMenuBarIcon: Bool {
        get { defaults.bool(forKey: "showsMenuBarIcon") }
        set { defaults.set(newValue, forKey: "showsMenuBarIcon") }
    }

    /// Whether the history is limited by the age of its copies rather than by their number.
    static var limitsHistoryByDays: Bool {
        get { defaults.bool(forKey: "limitsHistoryByDays") }
        set { defaults.set(newValue, forKey: "limitsHistoryByDays") }
    }

    static let defaultHistoryCopies = 1000
    static let defaultHistoryDays = 30
    /// The most days of copies the history keeps.
    static let maxHistoryDays = 100

    /// How many copies the history keeps when it is limited by their number.
    static var historyCopies: Int {
        get { defaults.object(forKey: "historyCopies") as? Int ?? defaultHistoryCopies }
        set { defaults.set(newValue, forKey: "historyCopies") }
    }

    /// How many days of copies the history keeps when it is limited by their age.
    static var historyDays: Int {
        // Earlier versions allowed up to 365 days.
        get { min(defaults.object(forKey: "historyDays") as? Int ?? defaultHistoryDays, maxHistoryDays) }
        set { defaults.set(newValue, forKey: "historyDays") }
    }

    static var historyLimit: HistoryLimit {
        limitsHistoryByDays ? .days(historyDays) : .copies(historyCopies)
    }

    static let historyOpacityRange = 0.3...1.0

    /// How opaque the clipboard history popup's background is, from 0.3 to 1.
    static var historyOpacity: Double {
        get { defaults.object(forKey: "historyOpacity") as? Double ?? 1 }
        set {
            defaults.set(newValue, forKey: "historyOpacity")
            NotificationCenter.default.post(name: .historyOpacityChanged, object: nil)
        }
    }

    /// Where the user last dragged the history window to, or nil if they never have.
    static var historyWindowOrigin: CGPoint? {
        get {
            guard let point = defaults.array(forKey: "historyWindowOrigin") as? [Double], point.count == 2 else {
                return nil
            }
            return CGPoint(x: point[0], y: point[1])
        }
        set { defaults.set(newValue.map { [Double($0.x), Double($0.y)] }, forKey: "historyWindowOrigin") }
    }
}

extension Notification.Name {
    /// Posted when the clipboard history popup's background opacity changes.
    static let historyOpacityChanged = Notification.Name("historyOpacityChanged")
}
