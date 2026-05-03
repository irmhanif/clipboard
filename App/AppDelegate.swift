// AppDelegate.swift
// ClipboardManager
//
// Responsibilities:
//  • Menu-bar status item + NSPopover containing HistoryListView
//  • HotkeyManager (Carbon RegisterEventHotKey — no SPM packages)
//  • First hotkey press → show popover; second press while open → paste top + close

import AppKit
import Carbon
import Combine
import SwiftUI

// MARK: - AppDelegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: UI
    private var statusItem: NSStatusItem!
    private var popover:    NSPopover!

    // MARK: Clipboard
    private var clipViewModel: ClipboardViewModel!

    // MARK: Hotkey
    private var hotkeyManager:    HotkeyManager!
    private var hotkeyCancellable: AnyCancellable?

    // MARK: Combine
    private var cancellables = Set<AnyCancellable>()

    // MARK: - applicationDidFinishLaunching
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Rule 8: menu-bar only app — no Dock icon, no default window
        NSApp.setActivationPolicy(.accessory)

        // Boot iCloud KV sync
        SyncManager.shared.start()

        // Create and start the shared clipboard view model
        clipViewModel = ClipboardViewModel()
        clipViewModel.start()

        setupStatusItem()
        setupPopover()
        setupHotkey()

        // Re-register whenever the user records a new shortcut
        NotificationCenter.default
            .publisher(for: Constants.Notifications.hotkeyDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.setupHotkey() }
            .store(in: &cancellables)

        // Reflect incognito state in the menu-bar icon
        clipViewModel.$isIncognito
            .receive(on: DispatchQueue.main)
            .sink { [weak self] incognito in self?.updateStatusIcon(incognito: incognito) }
            .store(in: &cancellables)
    }

    // MARK: - Status item
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "doc.on.clipboard",
                accessibilityDescription: "Clipboard Manager"
            )
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.target = self
        }
    }

    @objc private func handleStatusItemClick(_ sender: Any?) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender); return
        }
        if event.type == .rightMouseUp {
            showStatusMenu()
        } else {
            togglePopover(sender)
        }
    }

    private func showStatusMenu() {
        let menu = NSMenu()
        menu.addItem(
            withTitle: clipViewModel.isIncognito ? "Resume Recording" : "Pause (Incognito)",
            action: #selector(toggleIncognitoFromMenu),
            keyEquivalent: ""
        ).target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        ).target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Clipboard Manager",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        // Remove menu after dismissal so left-click keeps opening the popover
        DispatchQueue.main.async { self.statusItem.menu = nil }
    }

    @objc private func toggleIncognitoFromMenu() {
        clipViewModel.toggleIncognito()
    }

    @objc private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func updateStatusIcon(incognito: Bool) {
        guard let button = statusItem?.button else { return }
        if incognito {
            // Orange tinted clipboard to signal paused state
            let cfg = NSImage.SymbolConfiguration(paletteColors: [.systemOrange])
            button.image = NSImage(
                systemSymbolName: "doc.on.clipboard.fill",
                accessibilityDescription: "Clipboard Manager — Paused"
            )?.withSymbolConfiguration(cfg)
        } else {
            button.image = NSImage(
                systemSymbolName: "doc.on.clipboard",
                accessibilityDescription: "Clipboard Manager"
            )
        }
    }

    // MARK: - Popover
    private func setupPopover() {
        popover                  = NSPopover()
        popover.contentSize      = NSSize(width: 320, height: 480)
        popover.behavior         = .transient  // closes on outside click
        popover.animates         = true

        // Inject the view model so HistoryListView can use @EnvironmentObject
        let content = HistoryListView()
            .environmentObject(clipViewModel)
        popover.contentViewController = NSHostingController(rootView: content)
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(
            relativeTo:    button.bounds,
            of:            button,
            preferredEdge: .minY
        )
    }

    private func closePopover() {
        popover.performClose(nil)
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown { closePopover() } else { showPopover() }
    }

    // MARK: - Global hotkey
    private func setupHotkey() {
        // Tear down any previous registration
        hotkeyCancellable?.cancel()
        hotkeyCancellable = nil
        hotkeyManager?.unregister()

        let storedKeyCode = UserDefaults.standard.integer(
            forKey: Constants.UserDefaults.globalHotkeyKeyCode
        )
        let storedMods = UserDefaults.standard.integer(
            forKey: Constants.UserDefaults.globalHotkeyMods
        )
        let keyCode   = storedKeyCode > 0
            ? UInt32(storedKeyCode)
            : Constants.Defaults.hotkeyKeyCode
        let modifiers = storedMods > 0
            ? UInt32(storedMods)
            : Constants.Defaults.hotkeyModifiers

        hotkeyManager = HotkeyManager()
        hotkeyManager.register(keyCode: keyCode, modifiers: modifiers)

        hotkeyCancellable = hotkeyManager.activationPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.handleHotkey() }
    }

    private func handleHotkey() {
        if popover.isShown {
            // Second press while open → paste top item then close
            clipViewModel.pasteTopItem()
            closePopover()
        } else {
            showPopover()
        }
    }
}

// MARK: - HotkeyManager
//
// Registers a global shortcut with Carbon's RegisterEventHotKey /
// InstallApplicationEventHandler — zero third-party dependencies.

final class HotkeyManager {

    // MARK: Publisher
    let activationPublisher = PassthroughSubject<Void, Never>()

    // MARK: Carbon handles
    private var hotKeyRef:        EventHotKeyRef?
    private var eventHandlerRef:  EventHandlerRef?

    // MARK: - Register
    func register(keyCode: UInt32, modifiers: UInt32) {
        installHandlerIfNeeded()

        let hotkeyID = EventHotKeyID(
            signature: "clpm".fourCharCode,
            id:        UInt32(1)
        )

        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status != noErr {
            print("HotkeyManager: RegisterEventHotKey failed (status \(status))")
        }
    }

    // MARK: - Unregister
    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    // MARK: - Teardown
    deinit {
        unregister()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    // MARK: - Private: install Carbon event handler (once per instance)
    private func installHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind:  UInt32(kEventHotKeyPressed)
        )

        // The closure captures nothing from the outer scope, so Swift can
        // bridge it to the C @convention(c) function pointer required by Carbon.
        let callback: EventHandlerUPP = { _, event, userData -> OSStatus in
            guard let userData = userData else {
                return OSStatus(eventNotHandledErr)
            }
            // userData is an unretained pointer to `self` (HotkeyManager instance)
            let manager = Unmanaged<HotkeyManager>
                .fromOpaque(userData)
                .takeUnretainedValue()
            manager.activationPublisher.send()
            return noErr
        }

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        
        if status != noErr {
            print("HotkeyManager: InstallEventHandler failed (status \(status))")
        }
    }
}
