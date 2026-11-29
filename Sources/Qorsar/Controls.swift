import AppKit

final class DimButton: NSView {
    enum Kind { case close, minimize }

    static let size: CGFloat = 12
    var hover = false { didSet { needsDisplay = true } }
    var action: (() -> Void)?
    private let kind: Kind

    init(_ kind: Kind) {
        self.kind = kind
        super.init(frame: NSRect(x: 0, y: 0, width: Self.size, height: Self.size))
    }

    required init?(coder: NSCoder) { nil }

    override var mouseDownCanMoveWindow: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let color = kind == .close ? Theme.close : Theme.minimize
        (hover ? color : Theme.button).setFill()
        NSBezierPath(ovalIn: bounds).fill()

        guard hover else { return }
        let glyph = NSBezierPath()
        glyph.lineWidth = 1.2
        glyph.lineCapStyle = .round
        switch kind {
        case .close:
            let inset = bounds.insetBy(dx: 3.5, dy: 3.5)
            glyph.move(to: NSPoint(x: inset.minX, y: inset.minY))
            glyph.line(to: NSPoint(x: inset.maxX, y: inset.maxY))
            glyph.move(to: NSPoint(x: inset.minX, y: inset.maxY))
            glyph.line(to: NSPoint(x: inset.maxX, y: inset.minY))
        case .minimize:
            glyph.move(to: NSPoint(x: bounds.minX + 3, y: bounds.midY))
            glyph.line(to: NSPoint(x: bounds.maxX - 3, y: bounds.midY))
        }
        NSColor(white: 0, alpha: 0.55).setStroke()
        glyph.stroke()
    }

    override func mouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) {
            action?()
        }
    }
}

final class ButtonGroup: NSView {
    private let buttons: [DimButton]
    private var tracking: NSTrackingArea?

    init(buttons: [DimButton]) {
        self.buttons = buttons
        let gap: CGFloat = 8
        let width = CGFloat(buttons.count) * DimButton.size + CGFloat(max(0, buttons.count - 1)) * gap
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: DimButton.size))
        for (index, button) in buttons.enumerated() {
            button.setFrameOrigin(NSPoint(x: CGFloat(index) * (DimButton.size + gap), y: 0))
            addSubview(button)
        }
    }

    required init?(coder: NSCoder) { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil
        )
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        buttons.forEach { $0.hover = true }
    }

    override func mouseExited(with event: NSEvent) {
        buttons.forEach { $0.hover = false }
    }
}

final class ModeSwitch: NSView {
    var reading = false { didSet { needsDisplay = true } }
    var onPick: ((Bool) -> Void)?

    private let titles = ["чтение", "правка"]
    private let font = Theme.small(12)
    private let padding: CGFloat = 10
    private let height: CGFloat = 22
    private var hovered: Int? { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?

    init() {
        super.init(frame: .zero)
        setFrameSize(intrinsicContentSize)
    }

    required init?(coder: NSCoder) { nil }

    private var widths: [CGFloat] {
        titles.map { ($0 as NSString).size(withAttributes: [.font: font]).width + 2 * padding }
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: widths.reduce(0, +), height: height)
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        NSColor(white: 1, alpha: 0.05).setFill()
        border.fill()
        Theme.rule.setStroke()
        border.stroke()

        var x: CGFloat = 0
        for (index, width) in widths.enumerated() {
            let rect = NSRect(x: x, y: 0, width: width, height: bounds.height)
            let active = reading == (index == 0)
            if active {
                NSColor(white: 1, alpha: 0.10).setFill()
                NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: 5, yRadius: 5).fill()
            }

            let title = titles[index] as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: active || hovered == index ? Theme.text : Theme.dim
            ]
            let textHeight = title.size(withAttributes: attrs).height
            title.draw(at: NSPoint(x: rect.minX + padding, y: rect.midY - textHeight / 2), withAttributes: attrs)
            x += width
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil
        )
        addTrackingArea(area)
        tracking = area
    }

    private func segment(for event: NSEvent) -> Int? {
        let point = convert(event.locationInWindow, from: nil)
        guard bounds.contains(point) else { return nil }
        return point.x < widths[0] ? 0 : 1
    }

    override func mouseEntered(with event: NSEvent) { hovered = segment(for: event) }
    override func mouseMoved(with event: NSEvent) { hovered = segment(for: event) }
    override func mouseExited(with event: NSEvent) { hovered = nil }

    override func mouseDown(with event: NSEvent) {
        guard let segment = segment(for: event) else { return }
        reading = segment == 0
        onPick?(reading)
    }
}

/// Булавка «поверх всех окон»: контур — обычное окно, залитая жёлтая — закреплено
final class PinButton: NSView {
    var pinned = false { didSet { needsDisplay = true; toolTip = tip } }
    var onToggle: ((Bool) -> Void)?
    private var hover = false { didSet { needsDisplay = true } }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 24, height: 22))
        toolTip = tip
    }

    required init?(coder: NSCoder) { nil }

    private var tip: String { pinned ? "Открепить (⌘P)" : "Поверх всех окон (⌘P)" }

    override var mouseDownCanMoveWindow: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }

    override func mouseDown(with event: NSEvent) {
        pinned.toggle()
        onToggle?(pinned)
    }

    override func draw(_ dirtyRect: NSRect) {
        if hover {
            NSColor(white: 1, alpha: 0.08).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
        }
        let color = pinned ? Theme.yellow : (hover ? Theme.text : Theme.dim)
        let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .medium)
            .applying(.init(paletteColors: [color]))
        guard let image = NSImage(systemSymbolName: pinned ? "pin.fill" : "pin", accessibilityDescription: "Булавка")?
            .withSymbolConfiguration(config) else { return }
        let size = image.size
        image.draw(in: NSRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                              width: size.width, height: size.height))
    }
}
