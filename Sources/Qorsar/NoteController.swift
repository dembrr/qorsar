import AppKit

final class NoteController: NSObject, NSWindowDelegate, NSTextViewDelegate, NSLayoutManagerDelegate {
    static let titleBar: CGFloat = 38
    static let footer: CGFloat = 30
    private static let inset = NSSize(width: 18, height: 14)
    private static let footerMargin: CGFloat = 18
    private static let footerGap: CGFloat = 16

    static var folder: URL { Settings.folder }

    let window = NoteWindow()
    let textView = NSTextView(frame: .zero)
    let readView = NSTextView(frame: .zero)
    private let editScroll = NSScrollView()
    private let readScroll = NSScrollView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let modeSwitch = ModeSwitch()
    private let pinButton = PinButton()
    private let hints = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let titleStrip = NSView()
    private let titleRule = NSView()
    private let footerRule = NSView()
    private let closeButton = DimButton(.close)
    private let minimizeButton = DimButton(.minimize)
    private lazy var buttons = ButtonGroup(buttons: [closeButton, minimizeButton])

    private var fileURL: URL?
    private var dirty = false
    private var reading = false
    private var savedTime: String?
    private var keyMonitor: Any?
    var onClose: (() -> Void)?

    private var hintVariants: [String] {
        if reading {
            return [
                "⌘E правка · ⌘S сохранить · esc закрыть",
                "⌘E правка · ⌘S · esc",
                "⌘E · ⌘S · esc"
            ]
        }
        return [
            "⌘E читать · ⌘S сохранить · ⌘↩ сохранить и закрыть · esc закрыть",
            "⌘E читать · ⌘S сохранить · ⌘↩ и закрыть · esc закрыть",
            "⌘E читать · ⌘S сохранить · ⌘↩ · esc",
            "⌘E · ⌘S · ⌘↩ · esc"
        ]
    }

    override init() {
        super.init()
        window.delegate = self
        window.acceptsMouseMovedEvents = true
        configureViews()
        updateTitle()
    }

    private func configureViews() {
        guard let content = window.contentView else { return }
        configure(textView, in: editScroll, richText: false)
        configure(readView, in: readScroll, richText: true)
        readView.isEditable = false
        readView.isSelectable = true
        readView.linkTextAttributes = [.foregroundColor: Theme.link, .cursor: NSCursor.pointingHand]
        readView.layoutManager?.delegate = self
        readScroll.isHidden = true

        titleStrip.autoresizingMask = [.width, .minYMargin]
        titleLabel.font = Theme.small(12)
        titleLabel.textColor = Theme.dim
        titleLabel.alignment = .center
        titleLabel.maximumNumberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        modeSwitch.autoresizingMask = [.minXMargin]
        closeButton.action = { [weak self] in self?.close() }
        minimizeButton.action = { [weak self] in self?.window.miniaturize(nil) }
        modeSwitch.onPick = { [weak self] in self?.setReading($0) }
        pinButton.onToggle = { [weak self] in self?.setPinned($0) }

        for rule in [titleRule, footerRule] {
            rule.wantsLayer = true
            rule.layer?.backgroundColor = Theme.rule.cgColor
            rule.autoresizingMask = [.width]
        }
        titleRule.autoresizingMask.insert(.minYMargin)

        hints.font = Theme.small(11.5)
        hints.textColor = Theme.faint
        statusLabel.font = Theme.small(11.5)
        statusLabel.textColor = Theme.dim
        statusLabel.autoresizingMask = [.minXMargin]

        for view in [editScroll, readScroll, titleStrip, titleRule, footerRule, hints, statusLabel] {
            content.addSubview(view)
        }
        for view in [buttons, titleLabel, modeSwitch, pinButton] {
            titleStrip.addSubview(view)
        }
        layoutFooter()
    }

    private func configure(_ view: NSTextView, in scroll: NSScrollView, richText: Bool) {
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder
        scroll.autoresizingMask = [.width, .height]

        view.isRichText = richText
        view.allowsUndo = true
        view.drawsBackground = false
        view.font = Theme.font
        view.textColor = Theme.text
        view.insertionPointColor = Theme.cursor
        view.selectedTextAttributes = [.backgroundColor: Theme.selection, .foregroundColor: Theme.selectedText]
        view.typingAttributes = Theme.textAttributes
        view.defaultParagraphStyle = Theme.paragraph
        view.textContainerInset = Self.inset
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isHorizontallyResizable = false
        view.isVerticallyResizable = true
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.textContainer?.heightTracksTextView = false
        view.delegate = self
        scroll.documentView = view
    }

    private func layoutFooter() {
        guard let content = window.contentView else { return }
        let width = content.bounds.width
        let height = content.bounds.height
        let pixel = 1 / window.backingScaleFactor
        let titleY = height - Self.titleBar
        titleStrip.frame = NSRect(x: 0, y: titleY, width: width, height: Self.titleBar)
        buttons.setFrameOrigin(NSPoint(x: 14, y: (Self.titleBar - buttons.frame.height) / 2))
        modeSwitch.setFrameOrigin(NSPoint(
            x: width - modeSwitch.frame.width - 12, y: (Self.titleBar - modeSwitch.frame.height) / 2
        ))
        pinButton.setFrameOrigin(NSPoint(
            x: modeSwitch.frame.minX - pinButton.frame.width - 6, y: (Self.titleBar - pinButton.frame.height) / 2
        ))
        let titleWidth = max(0, width - 2 * 180)
        let titleHeight = titleLabel.intrinsicContentSize.height
        titleLabel.frame = NSRect(
            x: (width - titleWidth) / 2, y: (Self.titleBar - titleHeight) / 2,
            width: titleWidth, height: titleHeight
        )

        titleRule.frame = NSRect(x: 0, y: titleY - pixel, width: width, height: pixel)
        footerRule.frame = NSRect(x: 0, y: Self.footer, width: width, height: pixel)
        let bodyY = footerRule.frame.maxY
        let body = NSRect(x: 0, y: bodyY, width: width, height: max(0, titleRule.frame.minY - bodyY))
        editScroll.frame = body
        readScroll.frame = body

        statusLabel.sizeToFit()
        statusLabel.setFrameOrigin(NSPoint(
            x: width - Self.footerMargin - statusLabel.frame.width,
            y: (Self.footer - statusLabel.frame.height) / 2
        ))
        let available = width - 2 * Self.footerMargin - statusLabel.frame.width - Self.footerGap
        let attrs: [NSAttributedString.Key: Any] = [.font: Theme.small(11.5)]
        hints.stringValue = hintVariants.first { ($0 as NSString).size(withAttributes: attrs).width <= available } ?? ""
        hints.sizeToFit()
        hints.setFrameOrigin(NSPoint(x: Self.footerMargin, y: (Self.footer - hints.frame.height) / 2))
    }

    func windowDidResize(_ notification: Notification) { layoutFooter() }
    func windowDidChangeBackingProperties(_ notification: Notification) { layoutFooter() }

    func show() {
        let size = Settings.size
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        var frame = NSRect(x: 0, y: 0, width: size.w, height: size.h)
        if let visible = screen?.visibleFrame {
            frame.origin = NSPoint(x: visible.midX - size.w / 2, y: visible.midY - size.h / 2)
        }
        window.setFrame(frame, display: true)
        setPinned(Settings.pinned)
        layoutFooter()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.applyBlur(radius: Theme.blurRadius)
        window.makeFirstResponder(textView)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    func applySize(_ s: Settings.Size) {
        let frame = window.frame
        let resized = NSRect(x: frame.midX - s.w / 2, y: frame.midY - s.h / 2, width: s.w, height: s.h)
        window.setFrame(resized, display: true, animate: true)
    }

    func setReading(_ on: Bool) {
        if on {
            renderReading()
        }
        readScroll.isHidden = !on
        editScroll.isHidden = on
        window.makeFirstResponder(on ? readView : textView)
        modeSwitch.reading = on
        reading = on
        layoutFooter()
    }

    private func renderReading() {
        readView.textStorage?.setAttributedString(MD.render(textView.string))
    }

    /// Поверх всех окон, в том числе над полноэкранными приложениями
    func setPinned(_ on: Bool) {
        pinButton.pinned = on
        Settings.pinned = on
        window.level = on ? .floating : .normal
        if on { window.collectionBehavior.insert(.fullScreenAuxiliary) }
        else { window.collectionBehavior.remove(.fullScreenAuxiliary) }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        if event.keyCode == 53 {
            close()
            return true
        }

        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if event.keyCode == 36, modifiers.contains(.command) {
            save()
            close()
            return true
        }

        guard modifiers == .command else { return false }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "e", "у": setReading(!reading)
        case "s", "ы": save()
        case "p", "з": setPinned(!pinButton.pinned)
        default: return false
        }
        return true
    }

    func textDidChange(_ notification: Notification) {
        guard notification.object as? NSTextView === textView else { return }
        dirty = true
        updateTitle()
    }

    private func updateTitle() {
        let line = textView.string.components(separatedBy: "\n").lazy
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        let stripped = line?.drop(while: { $0 == "#" || $0 == " " }) ?? ""
        let title = (stripped.isEmpty ? "новая заметка" : String(stripped)) + (dirty ? " •" : "")
        titleLabel.stringValue = title
        window.title = title
    }

    func save() {
        let text = textView.string
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        do {
            let manager = FileManager.default
            let folder = Self.folder
            let now = Date()
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd HH-mm-ss"
            let stem = formatter.string(from: now)

            var destination: URL
            if let fileURL {
                destination = fileURL
            } else {
                destination = folder.appendingPathComponent(stem + ".md")
                var suffix = 2
                while manager.fileExists(atPath: destination.path) {
                    destination = folder.appendingPathComponent("\(stem) \(suffix).md")
                    suffix += 1
                }
            }
            try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: destination, atomically: true, encoding: .utf8)
            fileURL = destination
            dirty = false
            formatter.dateFormat = "HH:mm"
            let time = formatter.string(from: now)
            savedTime = time
            statusLabel.stringValue = "сохранено \(time)"
            statusLabel.textColor = Theme.dim
            updateTitle()
        } catch {
            statusLabel.stringValue = "не удалось сохранить"
            statusLabel.textColor = Theme.red
        }
        layoutFooter()
    }

    func close() {
        if dirty { save() }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        window.orderOut(nil)
        window.close()
        onClose?()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        close()
        return false
    }

    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        guard textView === readView, let url = link as? URL else { return false }
        guard url.scheme == MD.taskScheme else {
            if !NSWorkspace.shared.open(url) { NSSound.beep() }
            return true
        }

        var lines = self.textView.string.components(separatedBy: "\n")
        guard let host = url.host, let index = Int(host), lines.indices.contains(index),
              let line = MD.toggleTask(in: lines[index]) else { return true }
        lines[index] = line
        self.textView.string = lines.joined(separator: "\n")
        dirty = true
        updateTitle()
        let clip = readScroll.contentView
        let origin = clip.bounds.origin
        renderReading()
        clip.scroll(to: origin)
        readScroll.reflectScrolledClipView(clip)
        save()
        return true
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldUseTemporaryAttributes attrs: [NSAttributedString.Key: Any],
        forDrawingToScreen toScreen: Bool, atCharacterIndex charIndex: Int, effectiveRange: NSRangePointer?
    ) -> [NSAttributedString.Key: Any]? {
        guard toScreen else { return nil }
        guard (attrs[.foregroundColor] as? NSColor) == Theme.link,
              let storage = layoutManager.textStorage, charIndex < storage.length else { return attrs }
        var range = NSRange()
        let link = storage.attribute(.link, at: charIndex, effectiveRange: &range) as? URL
        if let effectiveRange {
            effectiveRange.pointee = NSIntersectionRange(effectiveRange.pointee, range)
        }
        guard link?.scheme == MD.taskScheme else { return attrs }
        var taskAttrs = attrs
        taskAttrs.removeValue(forKey: .foregroundColor)
        return taskAttrs
    }
}
