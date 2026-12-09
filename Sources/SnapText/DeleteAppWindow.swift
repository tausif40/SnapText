import AppKit

/// The page that opens from Settings → Delete SnapText Completely. It lists everything that deleting removes, and
/// asks once more before doing it, since none of it can be brought back.
final class DeleteAppWindow: NSObject, NSWindowDelegate {
    private static let width: CGFloat = 460
    private static let margin: CGFloat = 28
    /// The width the rows' text can take: the page, less its margins, the row insets, the icon tile and its gap.
    private static let detailWidth = width - 2 * margin - 2 * 14 - tileSize - 12
    private static let tileSize: CGFloat = 30

    /// Called once the user has confirmed, to remove everything and quit.
    var onDelete: () -> Void = {}

    private let history: ClipboardHistory
    private let window = CommandWWindow(
        contentRect: NSRect(x: 0, y: 0, width: DeleteAppWindow.width, height: 600),
        styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: true)
    private let historyDetail = DeleteAppWindow.label("", size: 11.5, color: .secondaryLabelColor)

    init(history: ClipboardHistory) {
        self.history = history
        super.init()
        window.title = "Delete SnapText"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = makeContent()
        update()
        // Measured at the page's real width, so the wrapping text gets all the height it needs.
        let content = window.contentView!
        content.frame.size.width = Self.width
        content.layoutSubtreeIfNeeded()
        window.setContentSize(NSSize(width: Self.width, height: content.fittingSize.height))
        window.center()
    }

    func show() {
        update()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func update() {
        let count = history.entries.count
        historyDetail.stringValue = switch count {
        case 0: "Nothing is saved right now, and nothing more will be."
        case 1: "The 1 copy saved, and the history file."
        default: "All \(count.formatted()) copies saved, and the history file."
        }
    }

    // MARK: - Actions

    @objc private func cancelClicked() {
        window.performClose(nil)
    }

    @objc private func deleteClicked() {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Delete SnapText and all its data?"
        alert.informativeText = """
            Your clipboard history, settings, caches and permissions are removed, the app is deleted, and SnapText \
            quits. This can’t be undone.
            """
        alert.addButton(withTitle: "Delete Completely").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            self?.window.orderOut(nil)
            self?.onDelete()
        }
    }

    // MARK: - Layout

    private func makeContent() -> NSView {
        let header = makeHeader()
        let banner = makeBanner()

        let removed = Groups.box([
            Self.row(symbol: "clock.arrow.circlepath", title: "Clipboard history", detail: historyDetail),
            Self.row(
                symbol: "gearshape", title: "Settings",
                detail: "Both shortcuts, the history limits and every other choice."),
            Self.row(symbol: "internaldrive", title: "Caches", detail: "Files kept to make text capture faster."),
            Self.row(
                symbol: "hand.raised", title: "Permissions",
                detail: "Taken off the Screen Recording and Accessibility lists."),
            Self.row(symbol: "power", title: "Open at login", detail: "SnapText stops opening when you log in."),
            Self.row(symbol: "app.dashed", title: "The SnapText app", detail: Self.pathLabel()),
        ])

        let info = NSImageView(
            image: NSImage(systemSymbolName: "info.circle", accessibilityDescription: nil) ?? NSImage())
        info.contentTintColor = .tertiaryLabelColor
        let afterwardsText = Self.label(
            "Text on the clipboard right now stays there. To use SnapText again, download and install it afresh.",
            size: 11, color: .secondaryLabelColor)
        afterwardsText.preferredMaxLayoutWidth = Self.width - 2 * Self.margin - 24
        let afterwards = NSStackView(views: [info, afterwardsText])
        afterwards.alignment = .top
        afterwards.spacing = 6

        let line = NSBox()
        line.boxType = .separator

        let cancel = FilledButton(title: "Cancel", height: 32, target: self, action: #selector(cancelClicked))
        cancel.keyEquivalent = "\u{1b}"
        let delete = FilledButton(
            title: "Delete Completely", symbol: "trash.fill", color: .systemRed, height: 32,
            target: self, action: #selector(deleteClicked))
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let buttons = NSStackView(views: [spacer, cancel, delete])
        buttons.spacing = 10

        let content = NSStackView(views: [
            header, banner, Groups.heading("What gets deleted"), removed, afterwards, line, buttons,
        ])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 8
        content.setCustomSpacing(20, after: header)
        content.setCustomSpacing(20, after: banner)
        content.setCustomSpacing(10, after: removed)
        content.setCustomSpacing(18, after: afterwards)
        content.setCustomSpacing(16, after: line)

        let root = NSView()
        content.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: root.topAnchor, constant: 34),
            content.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: Self.margin),
            content.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -Self.margin),
            content.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -22),
            header.widthAnchor.constraint(equalTo: content.widthAnchor),
            banner.widthAnchor.constraint(equalTo: content.widthAnchor),
            line.widthAnchor.constraint(equalTo: content.widthAnchor),
            afterwards.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 4),
            buttons.widthAnchor.constraint(equalTo: content.widthAnchor),
            cancel.widthAnchor.constraint(greaterThanOrEqualToConstant: 96),
        ])
        return root
    }

    /// A red trash can in a soft red circle, with the title and a line about it, centred.
    private func makeHeader() -> NSView {
        let circle = Self.tile(symbol: "trash.fill", size: 64, pointSize: 28, radius: 32, alpha: 0.15)
        let title = NSTextField(labelWithString: "Delete SnapText Completely")
        title.font = .systemFont(ofSize: 20, weight: .bold)
        title.alignment = .center
        let subtitle = Self.label(
            "This removes SnapText and everything it keeps from this Mac.", size: 13, color: .secondaryLabelColor)
        subtitle.alignment = .center
        subtitle.preferredMaxLayoutWidth = Self.width - 2 * Self.margin

        let header = NSStackView(views: [circle, title, subtitle])
        header.orientation = .vertical
        header.alignment = .centerX
        header.spacing = 6
        header.setCustomSpacing(14, after: circle)
        return header
    }

    /// A red strip that says plainly that this is for good.
    private func makeBanner() -> NSView {
        let icon = NSImageView(
            image: NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Warning")
                ?? NSImage())
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        icon.contentTintColor = .systemRed
        // One line each, which fits, so their height is exact and nothing can squeeze them against the border.
        let bold = NSTextField(labelWithString: "This can’t be undone.")
        bold.font = .systemFont(ofSize: 12, weight: .semibold)
        let rest = NSTextField(labelWithString: "Nothing deleted here can be brought back.")
        rest.font = .systemFont(ofSize: 12)
        rest.textColor = .secondaryLabelColor
        for label in [bold, rest] {
            label.setContentCompressionResistancePriority(.required, for: .vertical)
        }
        let text = NSStackView(views: [bold, rest])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 2

        // The box only paints the background. The icon and text are pinned inside the banner with fixed margins,
        // so the banner is always as tall as the text plus those margins.
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 10
        box.borderWidth = 1
        box.borderColor = NSColor.systemRed.withAlphaComponent(0.35)
        box.fillColor = NSColor.systemRed.withAlphaComponent(0.10)
        let banner = NSView()
        for view in [box, icon, text] {
            view.translatesAutoresizingMaskIntoConstraints = false
            banner.addSubview(view)
        }
        NSLayoutConstraint.activate([
            box.topAnchor.constraint(equalTo: banner.topAnchor),
            box.bottomAnchor.constraint(equalTo: banner.bottomAnchor),
            box.leadingAnchor.constraint(equalTo: banner.leadingAnchor),
            box.trailingAnchor.constraint(equalTo: banner.trailingAnchor),
            icon.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            icon.centerYAnchor.constraint(equalTo: banner.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 22),
            text.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            text.trailingAnchor.constraint(lessThanOrEqualTo: banner.trailingAnchor, constant: -14),
            text.topAnchor.constraint(equalTo: banner.topAnchor, constant: 12),
            text.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -12),
        ])
        return banner
    }

    /// An icon tile, a title, and a line about it underneath that wraps rather than cuts off.
    private static func row(symbol: String, title: String, detail: String) -> NSView {
        row(symbol: symbol, title: title, detail: label(detail, size: 11.5, color: .secondaryLabelColor))
    }

    private static func row(symbol: String, title: String, detail: NSTextField) -> NSView {
        let icon = tile(symbol: symbol, size: tileSize, pointSize: 14, radius: 8, alpha: 0.12)
        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        detail.preferredMaxLayoutWidth = detailWidth

        let text = NSStackView(views: [titleLabel, detail])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1

        let row = NSStackView(views: [icon, text])
        row.alignment = .centerY
        row.spacing = 12
        row.edgeInsets = NSEdgeInsets(top: 9, left: 14, bottom: 9, right: 14)
        return row
    }

    /// Where the app is, on one line, in a fixed-width font as paths are shown.
    private static func pathLabel() -> NSTextField {
        let path = NSTextField(labelWithString: Bundle.main.bundlePath)
        path.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        path.textColor = .secondaryLabelColor
        path.lineBreakMode = .byTruncatingMiddle
        path.toolTip = Bundle.main.bundlePath
        path.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        path.widthAnchor.constraint(lessThanOrEqualToConstant: detailWidth).isActive = true
        return path
    }

    /// A red symbol on a soft red rounded square or circle.
    private static func tile(
        symbol: String, size: CGFloat, pointSize: CGFloat, radius: CGFloat, alpha: CGFloat
    ) -> NSView {
        let image = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        image.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        image.contentTintColor = .systemRed
        let inside = NSView()
        image.translatesAutoresizingMaskIntoConstraints = false
        inside.addSubview(image)

        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = radius
        box.borderWidth = 0
        box.fillColor = NSColor.systemRed.withAlphaComponent(alpha)
        box.contentViewMargins = .zero
        box.contentView = inside
        NSLayoutConstraint.activate([
            box.widthAnchor.constraint(equalToConstant: size),
            box.heightAnchor.constraint(equalToConstant: size),
            image.centerXAnchor.constraint(equalTo: inside.centerXAnchor),
            image.centerYAnchor.constraint(equalTo: inside.centerYAnchor),
        ])
        return box
    }

    private static func label(_ text: String, size: CGFloat, color: NSColor) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: size)
        label.textColor = color
        // A window a point too short squeezes wrapped text first; this keeps every line whole.
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        return label
    }
}

/// A button filled with one colour, such as red for deleting. Unlike a bezel colour, which macOS greys out while
/// the window is in the background, the fill always shows, so the button reads as dangerous wherever it is.
final class FilledButton: NSButton {
    private let fill: NSColor?
    private var isHovered = false {
        didSet { needsDisplay = true }
    }

    /// A button `height` points tall. With no `color` it is a quiet grey, for the safe choice beside a red one.
    init(
        title: String, symbol: String? = nil, color: NSColor? = nil, height: CGFloat,
        target: AnyObject?, action: Selector?
    ) {
        fill = color
        super.init(frame: .zero)
        self.target = target
        self.action = action
        isBordered = false
        let textColor: NSColor = color == nil ? .labelColor : .white
        let font = NSFont.systemFont(ofSize: height >= 30 ? 13 : 12, weight: color == nil ? .medium : .semibold)
        attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: textColor, .font: font])
        if let symbol {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: font.pointSize - 1, weight: .semibold))
            imagePosition = .imageLeading
            imageHugsTitle = true
            contentTintColor = textColor
        }
        // The fill already shows the press, so the title and symbol keep their colour.
        (cell as? NSButtonCell)?.highlightsBy = []
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        let size = super.intrinsicContentSize
        return NSSize(width: size.width + 32, height: size.height)
    }

    override var isHighlighted: Bool {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        var color = fill ?? NSColor.labelColor.withAlphaComponent(0.10)
        if isHighlighted {
            color = fill?.blended(withFraction: 0.25, of: .black) ?? NSColor.labelColor.withAlphaComponent(0.22)
        } else if isHovered {
            color = fill?.blended(withFraction: 0.12, of: .black) ?? NSColor.labelColor.withAlphaComponent(0.16)
        }
        color.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()
        super.draw(dirtyRect)
    }

    // SnapText is never the active app, so the hover has to be tracked regardless.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }
}
