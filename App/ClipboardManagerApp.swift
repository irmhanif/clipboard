// ClipboardManagerApp.swift
// ClipboardManager
//
// Rule 1: This is the ONE AND ONLY @main entry point in the module.
// Rule 8: The body contains only a Settings scene — no WindowGroup —
//         because this is a menu-bar-only accessory app.
//         NSApp.setActivationPolicy(.accessory) is called in AppDelegate.

import SwiftUI

@main
struct ClipboardManagerApp: App {

    // Wire up AppDelegate for imperative setup (NSStatusItem, popover, Carbon hotkeys).
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Only the Settings scene: opens when the user chooses
        // ClipboardManager → Settings… (⌘,) from the menu bar.
        Settings {
            SettingsView()
        }
    }
}
