import AppKit

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: alpha
        )
    }
}

enum Theme {
    static let background = NSColor(hex: 0x2A2A2D, alpha: 0.86)
    static let blurRadius = 14
    static let text = NSColor(hex: 0xE5E5EA)
    static let bold = NSColor(hex: 0xFFFFFF)
    static let cursor = NSColor(hex: 0xE5E5EA)
    static let selection = NSColor(hex: 0x4A4A55)
    static let selectedText = NSColor(hex: 0xFFFFFF)
    static let dim = NSColor(hex: 0x8E8E93)
    static let faint = NSColor(hex: 0x636366)
    static let rule = NSColor(white: 1, alpha: 0.08)
    static let button = NSColor(hex: 0x48484A)
    static let close = NSColor(hex: 0xFF6961)
    static let minimize = NSColor(hex: 0xFFD55C)
    static let link = NSColor(hex: 0x5AA9FF)
    static let green = NSColor(hex: 0x5ED37A)
    static let yellow = NSColor(hex: 0xFFD55C)
    static let red = NSColor(hex: 0xFF6961)
    static let codeBg = NSColor(white: 1, alpha: 0.06)
    static let fontSize: CGFloat = 15
    static let lineHeightMultiple: CGFloat = 1.08

    static func mono(_ size: CGFloat = fontSize, _ style: String = "Regular") -> NSFont {
        NSFont(name: "JetBrainsMonoNF-\(style)", size: size)
            ?? NSFont(name: "JetBrainsMono-\(style)", size: size)
            ?? NSFont.monospacedSystemFont(ofSize: size, weight: style.contains("Bold") ? .semibold : .regular)
    }

    static var font: NSFont { mono() }

    static func small(_ size: CGFloat = 12) -> NSFont { mono(size) }

    static var paragraph: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = lineHeightMultiple
        return style
    }

    static var textAttributes: [NSAttributedString.Key: Any] {
        [.font: font, .foregroundColor: text, .paragraphStyle: paragraph]
    }
}
