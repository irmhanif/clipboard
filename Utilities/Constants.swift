// Constants.swift
// ClipboardManager
// Centralised app-wide constants. No business logic lives here.

import Foundation
import Carbon   // for cmdKey / shiftKey etc.

enum Constants {

    // MARK: - CoreData / CloudKit
    enum CoreData {
        static let modelName      = "ClipboardManager"
        static let containerName  = "ClipboardManager"
    }

    // MARK: - UserDefaults keys
    enum UserDefaults {
        static let retentionDays       = "retentionDays"
        static let maxItems            = "maxItems"
        static let globalHotkeyKeyCode = "globalHotkeyKeyCode"
        static let globalHotkeyMods    = "globalHotkeyModifiers"
        static let excludedBundleIDs   = "excludedBundleIDs"
    }

    // MARK: - NSUbiquitousKeyValueStore keys
    enum iCloud {
        static let retentionDays = "icloud_retentionDays"
        static let maxItems      = "icloud_maxItems"
    }

    // MARK: - Notification names
    enum Notifications {
        /// Posted on main queue when iCloud KV store changes propagate locally.
        static let settingsDidChangeRemotely = Notification.Name("settingsDidChangeRemotelyNotification")
        /// Posted when NSPersistentStore receives remote CloudKit changes.
        static let remoteStoreChanged = Notification.Name("remoteStoreChangedNotification")
        /// Posted by SettingsView when the user records a new hotkey.
        static let hotkeyDidChange = Notification.Name("hotkeyDidChangeNotification")
    }

    // MARK: - Behavioural defaults
    enum Defaults {
        static let retentionDays:    Int          = 30
        static let maxItems:         Int          = 500
        static let pollingInterval:  TimeInterval = 0.5
        static let ringBufferSize:   Int          = 50

        // Default global shortcut: ⌘⇧V  (Carbon key-code 9 = V)
        static let hotkeyKeyCode:  UInt32 = 9
        static let hotkeyModifiers: UInt32 = UInt32(cmdKey | shiftKey)
    }

    // MARK: - Sensitive-app exclusion list (hard-coded)
    enum SensitiveApps {
        static let bundleIDs: Set<String> = [
            "com.agilebits.onepassword7",
            "com.agilebits.onepassword-osx",
            "com.1password.1password",
            "com.bitwarden.desktop",
            "com.apple.keychainaccess",
            "com.lastpass.lastpassmacdesktop",
            "com.dashlane.dashlanephonefinal",
            "org.keepassxc.keepassxc",
            "com.apple.systempreferences",
            "com.apple.loginwindow",
        ]
    }
}
