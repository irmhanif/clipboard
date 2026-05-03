# ClipboardManager — Setup Guide

## Prerequisites

| Tool | Version |
|------|---------|
| Xcode | 15.0 + |
| macOS SDK | 14 (deployment target 12.0) |
| Swift | 5.9 |
| XcodeGen *(optional but recommended)* | `brew install xcodegen` |

---

## Option A — XcodeGen (recommended, 2 minutes)

```bash
cd /path/to/ClipboardManager      # folder containing project.yml
# Edit project.yml: set bundleIdPrefix and DEVELOPMENT_TEAM
xcodegen generate
open ClipboardManager.xcodeproj
```

Then jump straight to **Step 4 – Capabilities** below.

---

## Option B — Manual Xcode Project

### Step 1 — Create the target

1. Xcode → **File › New › Project…**
2. Choose **macOS › App** (NOT multiplatform).
3. Fill in:
   - Product Name: `ClipboardManager`
   - Bundle Identifier: `com.yourteam.ClipboardManager`
   - Language: **Swift**, Interface: **SwiftUI**
   - Uncheck "Include Tests"
4. Save next to the existing source folders.

### Step 2 — Delete generated boilerplate

Delete the auto-generated `ContentView.swift` and `<AppName>App.swift` that Xcode creates.

### Step 3 — Add source files

Drag all folders into the project navigator, maintaining this group structure:

```
ClipboardManager/
├── App/
│   ├── ClipboardManagerApp.swift
│   └── AppDelegate.swift
├── Models/
│   ├── ClipItem.swift
│   ├── ClipItemMO+CoreDataClass.swift
│   └── ClipItemMO+CoreDataProperties.swift
├── Managers/
│   ├── ClipboardMonitor.swift
│   ├── StorageManager.swift
│   └── SyncManager.swift
├── ViewModels/
│   ├── ClipboardViewModel.swift
│   └── SettingsViewModel.swift
├── Views/
│   ├── HistoryListView.swift
│   ├── ClipItemRow.swift
│   └── SettingsView.swift
└── Utilities/
    ├── Constants.swift
    └── Extensions.swift
```

When prompted "Copy items if needed" — uncheck it (files are already in place).

### Step 3b — Add the Core Data model

1. In Finder, drag the **`Resources/ClipboardManager.xcdatamodeld`** bundle into the project navigator (under a `Resources` group).
2. Select the model in the navigator → open the **Data Model Inspector** (right panel).
3. Confirm: **Codegen = Manual/None**  (not "Class Definition" or "Category/Extension").

### Step 4 — Build settings (CRITICAL)

Select the **ClipboardManager** target → **Build Settings** tab:

| Key | Required value |
|-----|---------------|
| `SDKROOT` | `macosx` |
| `SUPPORTED_PLATFORMS` | `macosx` |
| `MACOSX_DEPLOYMENT_TARGET` | `12.0` |
| `SWIFT_VERSION` | `5.9` |
| `INFOPLIST_KEY_LSUIElement` | `YES` |

**Remove** any `iphoneos`, `iphonesimulator`, or `xros` entries that Xcode may have inserted.

### Step 5 — Entitlements

1. Target → **Signing & Capabilities** → **+ Capability** → add:
   - **iCloud** (check *CloudKit* and *Key-value storage*; add container `iCloud.com.yourteam.ClipboardManager`)
2. In the generated `.entitlements` file, verify/replace its content with `ClipboardManager.entitlements` from this repo.

### Step 6 — Link Carbon

Target → **Build Phases** → **Link Binary With Libraries** → `+` → search for `Carbon.framework` → **Add**.

### Step 7 — Sign & Team

Target → **Signing & Capabilities**:
- Signing: **Automatically manage signing**
- Team: your Apple Developer team

---

## Accessibility permission (required for CGEvent paste)

The app simulates ⌘V via `CGEvent` to paste into other apps.  macOS requires Accessibility access for this.  On first use the system will prompt; alternatively:

**System Settings → Privacy & Security → Accessibility → ClipboardManager ✓**

---

## iCloud / CloudKit (optional)

If you do **not** want CloudKit sync, replace `NSPersistentCloudKitContainer` in `StorageManager.swift` with `NSPersistentContainer`. Remove the iCloud entitlements and the `SyncManager.start()` call in `AppDelegate`.

If you **do** want sync:
1. Create the CloudKit container `iCloud.com.yourteam.ClipboardManager` in the [Apple Developer portal](https://developer.apple.com/account).
2. Ensure your provisioning profile includes CloudKit + iCloud KV Store.
3. Run on a device signed into iCloud.

---

## Architecture notes

```
ClipboardManagerApp (@main)
    └── AppDelegate (NSApplicationDelegateAdaptor)
            ├── NSStatusItem + NSPopover
            │       └── HistoryListView
            │               └── @EnvironmentObject ClipboardViewModel
            │                       ├── ClipboardMonitor  (Combine timer, NSPasteboard poll)
            │                       └── StorageManager.shared  (NSPersistentCloudKitContainer)
            ├── HotkeyManager  (Carbon RegisterEventHotKey)
            └── SyncManager.shared  (NSUbiquitousKeyValueStore)

Settings scene (⌘,)
    └── SettingsView  (TabView: General | Shortcuts | Privacy)
            └── @StateObject SettingsViewModel
```

### Key design decisions

| Rule | Implementation |
|------|---------------|
| Single `@main` | Only `ClipboardManagerApp.swift` uses `@main` |
| `StorageManager` singleton | `static let shared`; `bgContext` is `lazy var` |
| `filteredClips` sort | Explicit `if lhs.isPinned != rhs.isPinned { return lhs.isPinned }` |
| Global hotkey | Carbon `RegisterEventHotKey` + `InstallApplicationEventHandler` |
| iCloud settings | `NSUbiquitousKeyValueStore` → merge into `UserDefaults` → `settingsDidChangeRemotely` notification |
| Duplicate detection | SHA-256 ring buffer (50 entries) + `StorageManager.isUnique()` |
| Sensitive apps | `NSWorkspace.frontmostApplication?.bundleIdentifier` vs. hard-coded + user-set exclusion list |
| Menu-bar only | `NSApp.setActivationPolicy(.accessory)` in `applicationDidFinishLaunching` |
