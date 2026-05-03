// SettingsView.swift
// ClipboardManager
//
// Three-tab settings panel:
//   General  — retention stepper, max-items stepper
//   Shortcuts — hotkey recorder (Carbon APIs, no SPM packages)
//   Privacy   — excluded bundle-ID list with add / browse / delete

import AppKit
import Carbon
import SwiftUI

// MARK: - Root

struct SettingsView: View {

    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        TabView {
            GeneralSettingsTab(vm: viewModel)
                .tabItem { Label("General",   systemImage: "gearshape") }

            ShortcutsSettingsTab(vm: viewModel)
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }

            PrivacySettingsTab(vm: viewModel)
                .tabItem { Label("Privacy",   systemImage: "lock.shield") }
        }
        .frame(width: 480, height: 360)
    }
}

// MARK: - General tab

struct GeneralSettingsTab: View {
    @ObservedObject var vm: SettingsViewModel

    var body: some View {
        if #available(macOS 13.0, *) {
            Form {
                Section {
                    Stepper(
                        "Keep history for \(vm.retentionDays) day\(vm.retentionDays == 1 ? "" : "s")",
                        value: $vm.retentionDays,
                        in:    1...365
                    )
                    Stepper(
                        "Max items: \(vm.maxItems)",
                        value: $vm.maxItems,
                        in:    10...10_000,
                        step:  50
                    )
                } header: { Text("History") }
                
                Section {
                    Text("iCloud Sync is enabled automatically when you are signed in to iCloud.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } header: { Text("iCloud") }
            }
            .formStyle(.grouped)
            .padding()
        } else {
            // Fallback on earlier versions
        };
    }
}

// MARK: - Shortcuts tab

struct ShortcutsSettingsTab: View {
    @ObservedObject var vm: SettingsViewModel
    @State private var isRecording = false

    var body: some View {
        if #available(macOS 13.0, *) {
            Form {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show / hide clipboard panel")
                            Text("Press once to open; press again while open to paste top item.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        HotkeyRecorderControl(
                            keyCode:     $vm.hotkeyKeyCode,
                            modifiers:   $vm.hotkeyModifiers,
                            isRecording: $isRecording
                        )
                    }
                } header: { Text("Global Shortcut") }
            }
            .formStyle(.grouped)
            .padding()
        } else {
            // Fallback on earlier versions
        }
    }
}

// MARK: - Privacy tab

struct PrivacySettingsTab: View {
    @ObservedObject var vm: SettingsViewModel
    @State private var newID = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Clipboard contents from these apps will never be captured.")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal)

            List {
                Section("Protected by default") {
                    ForEach(
                        Array(Constants.SensitiveApps.bundleIDs).sorted(),
                        id: \.self
                    ) { id in
                        HStack(spacing: 6) {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(id)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section("Custom exclusions") {
                    if vm.excludedBundleIDs.isEmpty {
                        Text("None added")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(vm.excludedBundleIDs, id: \.self) { id in
                            HStack {
                                Text(id)
                                    .font(.system(size: 11, design: .monospaced))
                                Spacer()
                                Button {
                                    vm.excludedBundleIDs.removeAll { $0 == id }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))

            // ── Add row ────────────────────────────────────────────────────
            HStack {
                TextField("com.example.app", text: $newID)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))

                Button("Add") {
                    addManual()
                }
                .disabled(newID.trimmingCharacters(in: .whitespaces).isEmpty)

                Button("Browse…") {
                    browseForApp()
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func addManual() {
        let trimmed = newID.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              !vm.excludedBundleIDs.contains(trimmed)
        else { return }
        vm.excludedBundleIDs.append(trimmed)
        newID = ""
    }

    private func browseForApp() {
        let panel = NSOpenPanel()
        panel.directoryURL           = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories   = false
        panel.canChooseFiles         = true
        panel.allowedContentTypes    = [.application]
        panel.message                = "Select an application to exclude from clipboard capture"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            if let bundle = Bundle(url: url),
               let bid    = bundle.bundleIdentifier {
                DispatchQueue.main.async {
                    if !vm.excludedBundleIDs.contains(bid) {
                        vm.excludedBundleIDs.append(bid)
                    }
                }
            }
        }
    }
}

// MARK: - HotkeyRecorderControl
//
// A SwiftUI wrapper around an NSView that captures key events when recording.
// Uses Carbon constants (cmdKey, shiftKey, etc.) directly — no SPM packages.

struct HotkeyRecorderControl: View {
    @Binding var keyCode:     Int
    @Binding var modifiers:   Int
    @Binding var isRecording: Bool

    var body: some View {
        Button(action: { isRecording.toggle() }) {
            Text(isRecording ? "Press shortcut…" : displayLabel)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .frame(minWidth: 110, alignment: .center)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    isRecording
                        ? Color.accentColor.opacity(0.15)
                        : Color(NSColor.controlBackgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(
                            isRecording ? Color.accentColor : Color(NSColor.separatorColor),
                            lineWidth: isRecording ? 2 : 1
                        )
                )
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .background(
            // Zero-size NSView that becomes first responder and swallows key events.
            HotkeyCaptureRepresentable(
                isRecording: $isRecording,
                keyCode:     $keyCode,
                modifiers:   $modifiers
            )
            .frame(width: 0, height: 0)
        )
    }

    private var displayLabel: String {
        HotkeyFormatter.string(keyCode: keyCode, modifiers: modifiers)
    }
}

// MARK: - Formatter helper

enum HotkeyFormatter {
    static func string(keyCode: Int, modifiers: Int) -> String {
        var parts = ""
        if modifiers & Int(controlKey) != 0 { parts += "⌃" }
        if modifiers & Int(optionKey)  != 0 { parts += "⌥" }
        if modifiers & Int(shiftKey)   != 0 { parts += "⇧" }
        if modifiers & Int(cmdKey)     != 0 { parts += "⌘" }
        parts += keyCodeName(keyCode)
        return parts
    }

    // swiftlint:disable:next cyclomatic_complexity
    private static func keyCodeName(_ kc: Int) -> String {
        switch kc {
        case 0:  return "A"; case 1: return "S"; case 2:  return "D"
        case 3:  return "F"; case 4: return "H"; case 5:  return "G"
        case 6:  return "Z"; case 7: return "X"; case 8:  return "C"
        case 9:  return "V"; case 11: return "B"; case 12: return "Q"
        case 13: return "W"; case 14: return "E"; case 15: return "R"
        case 16: return "Y"; case 17: return "T"; case 31: return "O"
        case 32: return "U"; case 34: return "I"; case 35: return "P"
        case 37: return "L"; case 38: return "J"; case 40: return "K"
        case 45: return "N"; case 46: return "M"
        case 49: return "Space"
        case 51: return "⌫"
        case 53: return "Esc"
        case 122: return "F1";  case 120: return "F2"
        case 99:  return "F3";  case 118: return "F4"
        case 96:  return "F5";  case 97:  return "F6"
        case 98:  return "F7";  case 100: return "F8"
        default: return "?\(kc)"
        }
    }
}

// MARK: - NSViewRepresentable for key capture

struct HotkeyCaptureRepresentable: NSViewRepresentable {
    @Binding var isRecording: Bool
    @Binding var keyCode:     Int
    @Binding var modifiers:   Int

    func makeNSView(context: Context) -> HotkeyCaptureNSView {
        HotkeyCaptureNSView(
            isRecording: $isRecording,
            keyCode:     $keyCode,
            modifiers:   $modifiers
        )
    }

    func updateNSView(_ nsView: HotkeyCaptureNSView, context: Context) {
        nsView.syncRecordingState(isRecording)
    }
}

final class HotkeyCaptureNSView: NSView {

    private var isRecordingBinding: Binding<Bool>
    private var keyCodeBinding:     Binding<Int>
    private var modifiersBinding:   Binding<Int>

    init(
        isRecording: Binding<Bool>,
        keyCode:     Binding<Int>,
        modifiers:   Binding<Int>
    ) {
        self.isRecordingBinding = isRecording
        self.keyCodeBinding     = keyCode
        self.modifiersBinding   = modifiers
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override var acceptsFirstResponder: Bool { true }

    func syncRecordingState(_ nowRecording: Bool) {
        if nowRecording {
            window?.makeFirstResponder(self)
        } else if window?.firstResponder === self {
            window?.makeFirstResponder(nil)
        }
    }

    override func keyDown(with event: NSEvent) {
        guard isRecordingBinding.wrappedValue else {
            super.keyDown(with: event)
            return
        }
        // Ignore bare modifier-only presses
        guard event.keyCode != 54,  // right Cmd
              event.keyCode != 55,  // left Cmd
              event.keyCode != 56,  // left Shift
              event.keyCode != 57,  // caps lock
              event.keyCode != 58,  // left Option
              event.keyCode != 59,  // left Control
              event.keyCode != 60,  // right Shift
              event.keyCode != 61,  // right Option
              event.keyCode != 62   // right Control
        else { return }

        let newKeyCode  = Int(event.keyCode)
        let newMods     = Int(event.modifierFlags.carbonFlags)

        keyCodeBinding.wrappedValue   = newKeyCode
        modifiersBinding.wrappedValue = newMods
        isRecordingBinding.wrappedValue = false

        // Persist immediately
        UserDefaults.standard.set(newKeyCode, forKey: Constants.UserDefaults.globalHotkeyKeyCode)
        UserDefaults.standard.set(newMods,    forKey: Constants.UserDefaults.globalHotkeyMods)

        // Signal AppDelegate to re-register the hotkey
        NotificationCenter.default.post(
            name:   Constants.Notifications.hotkeyDidChange,
            object: nil
        )
    }
}
