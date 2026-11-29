import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var note: NoteController?
    private var statusItem: NSStatusItem?
    private var hotKey: HotKey?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildMainMenu()
        hotKey = HotKey(keyCode: kVK_ANSI_N, modifiers: cmdKey | optionKey) { [weak self] in
            self?.newNote()
        }
        if Settings.showInMenuBar { createStatusItem() }
        if ProcessInfo.processInfo.environment["QORSAR_DEMO"] != nil { newNote() }
    }

    private func buildMainMenu() {
        let main = NSMenu()
        let app = NSMenuItem()
        app.submenu = NSMenu()
        app.submenu?.addItem(quitItem())
        main.addItem(app)

        let edit = NSMenuItem(title: "Правка", action: nil, keyEquivalent: "")
        let em = NSMenu(title: "Правка")
        em.addItem(withTitle: "Отменить", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = em.addItem(withTitle: "Повторить", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        em.addItem(.separator())
        em.addItem(withTitle: "Вырезать", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        em.addItem(withTitle: "Скопировать", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        em.addItem(withTitle: "Вставить", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        em.addItem(withTitle: "Выбрать все", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.submenu = em
        main.addItem(edit)
        NSApp.mainMenu = main
    }

    private func createStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = trayIcon()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    private func trayIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            let outline = NSBezierPath(
                roundedRect: NSRect(x: 3.5, y: 2.5, width: 11, height: 13),
                xRadius: 2.5, yRadius: 2.5
            )
            outline.lineWidth = 1.4
            outline.stroke()

            let lines = NSBezierPath()
            lines.lineWidth = 1.4
            for y: CGFloat in [6.5, 9, 11.5] {
                lines.move(to: NSPoint(x: 6, y: y))
                lines.line(to: NSPoint(x: 12, y: y))
            }
            lines.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let new = item("Новая заметка", #selector(newNote), key: "n")
        new.keyEquivalentModifierMask = [.command, .option]
        menu.addItem(new)
        menu.addItem(.separator())
        menu.addItem(item("Открыть папку с заметками", #selector(openFolder)))

        let folder = NSMenuItem(title: "Папка для заметок", action: nil, keyEquivalent: "")
        folder.submenu = folderMenu()
        menu.addItem(folder)

        let size = NSMenuItem(title: "Размер окна", action: nil, keyEquivalent: "")
        size.submenu = sizeMenu()
        menu.addItem(size)

        menu.addItem(.separator())
        let visibility = item("Показывать в строке меню", #selector(toggleMenuBar))
        visibility.state = .on
        menu.addItem(visibility)
        menu.addItem(.separator())
        menu.addItem(quitItem())
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func quitItem() -> NSMenuItem {
        let quit = NSMenuItem(title: "Выйти из Qorsar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        return quit
    }

    private func folderMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let path = (Settings.folder.path as NSString).abbreviatingWithTildeInPath
        let location = NSMenuItem(title: path, action: nil, keyEquivalent: "")
        location.isEnabled = false
        menu.addItem(location)
        menu.addItem(.separator())
        menu.addItem(item("Показать в Finder", #selector(openFolder)))
        menu.addItem(item("Выбрать другую папку…", #selector(chooseFolder)))
        let reset = item("Вернуть ~/Documents/Qorsar", #selector(resetFolder))
        reset.isEnabled = Settings.folder != Settings.defaultFolder
        menu.addItem(reset)
        return menu
    }

    private func sizeMenu() -> NSMenu {
        let menu = NSMenu()
        let current = Settings.size
        for (index, size) in Settings.sizes.enumerated() {
            let entry = item("\(size.title) — \(Int(size.w))×\(Int(size.h))", #selector(pickSize(_:)))
            entry.tag = index
            entry.state = size.id == current.id ? .on : .off
            menu.addItem(entry)
        }
        return menu
    }

    @objc private func openFolder() {
        let folder = Settings.folder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            NSSound.beep()
            return
        }
        if !NSWorkspace.shared.open(folder) { NSSound.beep() }
    }

    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.message = "Куда сохранять заметки Qorsar"
        panel.prompt = "Выбрать"
        panel.directoryURL = Settings.folder
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            Settings.folder = url
        }
    }

    @objc private func resetFolder() {
        Settings.folder = Settings.defaultFolder
    }

    @objc private func pickSize(_ sender: NSMenuItem) {
        guard Settings.sizes.indices.contains(sender.tag) else { return }
        let size = Settings.sizes[sender.tag]
        Settings.size = size
        note?.applySize(size)
    }

    @objc private func toggleMenuBar() {
        let alert = NSAlert()
        alert.messageText = "Спрятать иконку Qorsar?"
        alert.informativeText = "Новая заметка по-прежнему открывается по ⌥⌘N.\n\nЧтобы вернуть иконку, просто запусти Qorsar ещё раз — через Spotlight, Launchpad или папку «Программы»."
        alert.addButton(withTitle: "Спрятать")
        alert.addButton(withTitle: "Отмена")

        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn, let statusItem else { return }
        Settings.showInMenuBar = false
        NSStatusBar.system.removeStatusItem(statusItem)
        self.statusItem = nil
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if statusItem == nil {
            Settings.showInMenuBar = true
            createStatusItem()
        }
        return false
    }

    @objc private func newNote() {
        if let note {
            NSApp.activate(ignoringOtherApps: true)
            note.window.makeKeyAndOrderFront(nil)
            return
        }

        let controller = NoteController()
        note = controller
        controller.onClose = { [weak self] in self?.note = nil }
        controller.show()
    }
}
