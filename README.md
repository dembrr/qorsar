# Qorsar
**English** · [Русский](README.ru.md)

Quick notes in the macOS menu bar. Press **⌥⌘N** to open a window, write your note, and close it. Your notes are saved as plain `.md` files.

The window looks like a terminal, with a dark gray, translucent, blurred background and the JetBrains Mono monospaced font.

## Features

- **⌥⌘N** from any app opens a new note
- Two modes: **edit** (plain text) and **read** (Markdown with headings, lists, checkboxes, code, quotes, and links). Press **⌘E** to switch
- Click a `- [ ]` checkbox in read mode and the change is saved to the file right away
- 📌 **Keep the note above all windows** with the pin in the title bar or **⌘P**
- **⌘S** to save, **⌘↩** to save and close, **esc** to close (unsaved changes are saved automatically)
- You can choose your notes folder. It defaults to `~/Documents/Qorsar`. Files are named by date: `2026-11-29 22-45-10.md`
- Five window sizes. You can hide the menu bar icon and still use the shortcut

## Install

1. Download `Qorsar-x.y.z.zip` from [Releases](../../releases), unzip it, and drag `Qorsar.app` into the Applications folder.
2. The app isn't notarized by Apple, so macOS will block it the first time you open it. You can allow it in either of these ways:
   - System Settings → Privacy & Security → "Open Anyway"
   - Or in Terminal: `xattr -dr com.apple.quarantine /Applications/Qorsar.app`
3. For a nicer font, install [JetBrains Mono Nerd Font](https://www.nerdfonts.com/font-downloads). Otherwise, the app uses the system monospaced font.

Requires macOS 14+, Apple Silicon or Intel.

## Build from source

```sh
tools/bundle.sh            # build, install in /Applications, and launch
tools/bundle.sh --release  # universal build and zip in build/
```

You'll need Swift 5.10+ (Xcode or Command Line Tools). No dependencies: Swift + AppKit.
