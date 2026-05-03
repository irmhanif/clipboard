// SyncManager.swift
// ClipboardManager
//
// Singleton that bridges NSUbiquitousKeyValueStore ↔ UserDefaults.
//
// Rules:
//  • `kvStoreDidChange` merges only into UserDefaults; it does NOT call
//    SettingsViewModel directly.
//  • Posts `settingsDidChangeRemotelyNotification` on the main queue so
//    SettingsViewModel can apply changes inside its `isApplyingRemoteChange` guard.

import Foundation

final class SyncManager {

    // MARK: - Singleton
    static let shared = SyncManager()

    // MARK: - Private
    private let kvStore = NSUbiquitousKeyValueStore.default

    private init() {}

    // MARK: - Lifecycle
    func start() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(kvStoreDidChange(_:)),
            name:     NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object:   kvStore
        )
        kvStore.synchronize()
    }

    // MARK: - Reads
    /// Returns the retention-days setting, preferring the iCloud KV store value,
    /// falling back to local UserDefaults, then the compiled-in default.
    func syncedRetentionDays() -> Int {
        if let raw = kvStore.object(forKey: Constants.iCloud.retentionDays) as? Int,
           raw > 0 {
            return raw
        }
        let local = Foundation.UserDefaults.standard.integer(
            forKey: Constants.UserDefaults.retentionDays
        )
        return local > 0 ? local : Constants.Defaults.retentionDays
    }

    func syncedMaxItems() -> Int {
        if let raw = kvStore.object(forKey: Constants.iCloud.maxItems) as? Int,
           raw > 0 {
            return raw
        }
        let local = Foundation.UserDefaults.standard.integer(
            forKey: Constants.UserDefaults.maxItems
        )
        return local > 0 ? local : Constants.Defaults.maxItems
    }

    // MARK: - Writes (local + iCloud)
    func push(retentionDays: Int) {
        kvStore.set(retentionDays, forKey: Constants.iCloud.retentionDays)
        Foundation.UserDefaults.standard.set(
            retentionDays,
            forKey: Constants.UserDefaults.retentionDays
        )
        kvStore.synchronize()
    }

    func push(maxItems: Int) {
        kvStore.set(maxItems, forKey: Constants.iCloud.maxItems)
        Foundation.UserDefaults.standard.set(
            maxItems,
            forKey: Constants.UserDefaults.maxItems
        )
        kvStore.synchronize()
    }

    // MARK: - KV store change handler
    @objc private func kvStoreDidChange(_ notification: Notification) {
        guard
            let userInfo    = notification.userInfo,
            let changedKeys = userInfo[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
        else { return }

        // Merge each changed key into local UserDefaults
        for iCloudKey in changedKeys {
            guard let localKey = iCloudKeyToUserDefaultsKey(iCloudKey) else { continue }
            let value = kvStore.object(forKey: iCloudKey)
            Foundation.UserDefaults.standard.set(value, forKey: localKey)
        }

        // Notify SettingsViewModel (and any other observers) on the main queue.
        // They must NOT re-persist values in response to this notification.
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name:   Constants.Notifications.settingsDidChangeRemotely,
                object: nil
            )
        }
    }

    // MARK: - Key mapping
    private func iCloudKeyToUserDefaultsKey(_ iCloudKey: String) -> String? {
        switch iCloudKey {
        case Constants.iCloud.retentionDays: return Constants.UserDefaults.retentionDays
        case Constants.iCloud.maxItems:      return Constants.UserDefaults.maxItems
        default:                             return nil
        }
    }
}
