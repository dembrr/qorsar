# Qorsar — быстрые заметки в строке меню macOS

Swift + AppKit, SwiftPM, без зависимостей. macOS 14+. Заметки это `.md` файлы (по умолчанию `~/Documents/Qorsar`).

## Команды
- `tools/bundle.sh`: собрать, установить в /Applications и запустить (`--no-run` без запуска)
- `tools/bundle.sh --release`: универсальный бинарь + zip в `build/`, только для GitHub-релиза

## Устройство (`Sources/Qorsar/`)
- `AppDelegate`/`main`: приложение без Dock. `HotKey`: глобальный ⌥⌘N. `NoteController`/`NoteWindow`: окно заметки.
- `Markdown`: рендер режима чтения (кликабельные чекбоксы пишут в файл). `Theme`: терминальный стиль (серый, blur, JetBrains Mono). `Settings`: настройки.
- `legacy/`: старый бинарь 0.1.0, из которого восстанавливали проект; только справка, не трогать.

## Процесс
- UI-правки проверять скриншотом. Коммиты на русском.
