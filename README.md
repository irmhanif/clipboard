# ClipBoardManager — macOS Clipboard History App

A lightweight macOS menu bar app that remembers everything you copy. Text, links, images, code — it's all there when you need it. No more re-copying something you grabbed five minutes ago.

![macOS](https://img.shields.io/badge/macOS-12.0%2B-blue) ![Swift](https://img.shields.io/badge/Swift-5.9-orange) ![License](https://img.shields.io/badge/license-MIT-green)

---

## Why I built this

I kept losing clipboard content while switching between apps and got tired of paid clipboard managers. This does everything I actually need — history, search, pinning, iCloud sync — and nothing I don't.

---

## What you get

**Clipboard history that just works**
Every time you copy something it gets saved. Open the panel and you'll see everything from the last 30 days (configurable), sorted by most recent. Pinned items stay at the top no matter what.

**Search and filter**
Type to search through history. Filter by category — plain text, URLs, code snippets, or images. Useful when you know you copied a link an hour ago but can't remember what it was.

**Global shortcut**
Press `⌘⇧V` from anywhere to open the panel. Press it again while the panel is open to instantly paste the most recent item. You can change the shortcut in Settings.

**iCloud sync**
Copy something on your MacBook, paste it on your Mac mini. Settings like retention period and excluded apps sync too.

**Privacy controls**
Apps like 1Password, Keychain, and Bitwarden are excluded by default — their clipboard writes are never captured. You can add any app in Settings.

**Auto-cleanup**
History older than your configured limit gets deleted automatically. Pinned items are exempt.

---

## Requirements

- macOS 12.0 or later
- Xcode 15 or later

---

## How to build it

**1. Clone the repo**

```bash
git clone https://github.com/irmhanif/clipboard.git
cd clipboard
open ClipBoardManager.xcodeproj
```

**2. Set your signing team**

Go to the project target → Signing & Capabilities → change the Team to yours. Update the bundle identifier to something like `com.yourname.clipboardmanager`.

**3. CoreData model check**

Open `ClipboardManager.xcdatamodeld` in Xcode, select the `ClipItemMO` entity, and in the Data Model Inspector on the right set **Codegen** to `Manual/None`. The subclass files are already written by hand — if you skip this step Xcode will generate a duplicate and the build will fail.


**4. Build and run**

`⌘R` — that's it. The app won't show up in the Dock, it runs as a menu bar app. Look for the clipboard icon in the top-right of your screen.

**First launch**
macOS will ask for Accessibility permission when you first use the global shortcut. Go to System Settings → Privacy & Security → Accessibility and enable it.

---

## How to use it

**Opening the panel**
Click the clipboard icon in the menu bar, or press `⌘⇧V` from any app.

**Pasting an item**
Double-click any item in the list to copy it to your clipboard, then paste normally. Or right-click for a context menu with a Paste option.

**Quick paste**
Open the panel with the shortcut, then press the shortcut again — it pastes the most recent item and closes the panel. Useful for rapid clipboard switching.

**Pinning**
Click the pin icon on any item to keep it at the top of the list permanently. Pinned items are never auto-deleted.

**Search**
Start typing after opening the panel to search through history. Use the filter chips to narrow by type.

**Settings**
`⌘,` or right-click the menu bar icon → Settings. Three tabs: General (retention period), Shortcuts (remap the hotkey), Privacy (excluded apps).

---

## Tech stack

- Swift / SwiftUI — UI and app structure
- Combine — reactive clipboard polling and data flow
- CoreData + CloudKit — persistent storage with optional iCloud sync
- NSPasteboard — clipboard access
- Carbon `RegisterEventHotKey` — global keyboard shortcut (no third-party packages)
- NSUbiquitousKeyValueStore — syncing settings across devices

---

## Project layout

```
ClipBoardManager/
├── App/                 — entry point, AppDelegate, menu bar setup
├── Models/              — ClipItem struct, CoreData managed object
├── Managers/
│   ├── ClipboardMonitor.swift   — polls NSPasteboard every 0.5s
│   ├── StorageManager.swift     — CoreData stack, CloudKit sync
│   └── SyncManager.swift        — iCloud KV store for settings
├── ViewModels/          — ClipboardViewModel, SettingsViewModel
├── Views/               — SwiftUI views
└── Utilities/           — constants, extensions
```

---

## Known limitations

- No iOS version — this uses macOS-only APIs throughout
- Global shortcut needs Accessibility permission — macOS security requirement, nothing unusual

---

## Contributing

PRs welcome. If something is broken or a feature is missing, open an issue.

---

## License

MIT — do whatever you want with it.
