import AppKit

enum Settings {
    struct Size {
        let id, title: String
        let w, h: CGFloat
    }

    static let sizes = [
        Size(id: "compact", title: "Компактное", w: 480, h: 300),
        Size(id: "medium", title: "Среднее", w: 640, h: 400),
        Size(id: "tall", title: "Высокое", w: 560, h: 640),
        Size(id: "large", title: "Большое", w: 820, h: 540),
        Size(id: "wide", title: "Широкое", w: 1000, h: 480)
    ]

    static var size: Size {
        get {
            let id = UserDefaults.standard.string(forKey: "windowSize") ?? "medium"
            return sizes.first { $0.id == id } ?? sizes[1]
        }
        set { UserDefaults.standard.set(newValue.id, forKey: "windowSize") }
    }

    static let defaultFolder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Documents/Qorsar", isDirectory: true)

    static var folder: URL {
        get {
            UserDefaults.standard.string(forKey: "notesFolder")
                .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? defaultFolder
        }
        set { UserDefaults.standard.set(newValue.path, forKey: "notesFolder") }
    }

    static var showInMenuBar: Bool {
        get {
            let defaults = UserDefaults.standard
            return defaults.object(forKey: "showInMenuBar") == nil ? true : defaults.bool(forKey: "showInMenuBar")
        }
        set { UserDefaults.standard.set(newValue, forKey: "showInMenuBar") }
    }

    /// Окно заметки поверх всех окон — запоминается между заметками
    static var pinned: Bool {
        get { UserDefaults.standard.bool(forKey: "pinned") }
        set { UserDefaults.standard.set(newValue, forKey: "pinned") }
    }
}
