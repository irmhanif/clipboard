// SettingsViewModel.swift
// ClipboardManager
//
// Rules enforced:
//  • `retentionDays.didSet` is guarded by `isApplyingRemoteChange` so that
//    applying an iCloud-sourced change does NOT re-push the value back to iCloud
//    (infinite loop prevention).
//  • `settingsDidChangeRemotelyNotification` updates @Published properties via
//    `applyRemoteChanges()` which sets the guard before writing.

import Combine
import Foundation

final class SettingsViewModel: ObservableObject {

    // MARK: - @Published settings

    @Published var retentionDays: Int {
        didSet {
            guard !isApplyingRemoteChange else { return }
            SyncManager.shared.push(retentionDays: retentionDays)
        }
    }

    @Published var maxItems: Int {
        didSet {
            guard !isApplyingRemoteChange else { return }
            SyncManager.shared.push(maxItems: maxItems)
        }
    }

    @Published var excludedBundleIDs: [String] {
        didSet {
            guard !isApplyingRemoteChange else { return }
            UserDefaults.standard.set(
                excludedBundleIDs,
                forKey: Constants.UserDefaults.excludedBundleIDs
            )
        }
    }

    @Published var hotkeyKeyCode: Int {
        didSet {
            guard !isApplyingRemoteChange else { return }
            UserDefaults.standard.set(
                hotkeyKeyCode,
                forKey: Constants.UserDefaults.globalHotkeyKeyCode
            )
        }
    }

    @Published var hotkeyModifiers: Int {
        didSet {
            guard !isApplyingRemoteChange else { return }
            UserDefaults.standard.set(
                hotkeyModifiers,
                forKey: Constants.UserDefaults.globalHotkeyMods
            )
        }
    }

    // MARK: - Re-entrance guard
    private var isApplyingRemoteChange = false

    // MARK: - Combine
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    init() {
        // Seed from the merged KV-store / local-defaults value
        retentionDays = SyncManager.shared.syncedRetentionDays()
        maxItems      = SyncManager.shared.syncedMaxItems()

        excludedBundleIDs = UserDefaults.standard
            .typedStringArray(forKey: Constants.UserDefaults.excludedBundleIDs) ?? []

        let storedKeyCode = UserDefaults.standard.integer(
            forKey: Constants.UserDefaults.globalHotkeyKeyCode
        )
        hotkeyKeyCode = storedKeyCode > 0
            ? storedKeyCode
            : Int(Constants.Defaults.hotkeyKeyCode)

        let storedMods = UserDefaults.standard.integer(
            forKey: Constants.UserDefaults.globalHotkeyMods
        )
        hotkeyModifiers = storedMods > 0
            ? storedMods
            : Int(Constants.Defaults.hotkeyModifiers)

        observeRemoteChanges()
    }

    // MARK: - Remote-change observation
    private func observeRemoteChanges() {
        NotificationCenter.default
            .publisher(for: Constants.Notifications.settingsDidChangeRemotely)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyRemoteChanges() }
            .store(in: &cancellables)
    }

    /// Called when the iCloud KV store notifies us of externally-changed values.
    /// Sets `isApplyingRemoteChange = true` so `didSet` observers do NOT
    /// re-push the value back to iCloud.
    private func applyRemoteChanges() {
        isApplyingRemoteChange = true
        defer { isApplyingRemoteChange = false }

        retentionDays = SyncManager.shared.syncedRetentionDays()
        maxItems      = SyncManager.shared.syncedMaxItems()
        // Note: excluded bundle IDs and hotkey prefs are local-only,
        // so they are not updated from iCloud here.
    }
}
