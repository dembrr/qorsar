import AppKit
import Darwin

final class NoteWindow: NSWindow {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        titlebarAppearsTransparent = true
        titleVisibility = .hidden
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        isOpaque = false
        backgroundColor = Theme.background
        hasShadow = true
        isMovableByWindowBackground = true
        appearance = NSAppearance(named: .darkAqua)
        isReleasedWhenClosed = false
        minSize = NSSize(width: 360, height: 220)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    private typealias MainConn = @convention(c) () -> Int32
    private typealias SetBlur = @convention(c) (Int32, Int32, Int32) -> Int32

    func applyBlur(radius: Int) {
        guard let h = dlopen(nil, RTLD_NOW),
              let c = dlsym(h, "CGSMainConnectionID"),
              let s = dlsym(h, "CGSSetWindowBackgroundBlurRadius") else { return }
        let cid = unsafeBitCast(c, to: MainConn.self)()
        _ = unsafeBitCast(s, to: SetBlur.self)(cid, Int32(windowNumber), Int32(radius))
    }
}
