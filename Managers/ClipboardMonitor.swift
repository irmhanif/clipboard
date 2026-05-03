// ClipboardMonitor.swift
// ClipboardManager

import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers

final class ClipboardMonitor {

    // MARK: - Publisher
    let newItemPublisher = PassthroughSubject<ClipItem, Never>()

    // MARK: - Incognito / pause
    /// Set to true to silently skip all pasteboard events without stopping the timer.
    /// The lastChangeCount is kept in sync so no burst fires on resume.
    var isPaused: Bool = false

    // MARK: - Private state
    private var cancellables    = Set<AnyCancellable>()
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var suppressCount   = 0
    private var recentHashes    = [String]()

    // MARK: - Lifecycle
    func start() {
        Timer.publish(
            every: Constants.Defaults.pollingInterval,
            on:    .main,
            in:    .common
        )
        .autoconnect()
        .sink { [weak self] _ in self?.poll() }
        .store(in: &cancellables)
    }

    func stop() {
        cancellables.removeAll()
    }

    func suppressNextChange(count: Int = 1) {
        suppressCount += max(1, count)
    }

    // MARK: - Polling
    private func poll() {
        let pasteboard   = NSPasteboard.general
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount      // always sync, even when paused

        guard !isPaused else { return }     // incognito: swallow silently

        if suppressCount > 0 {
            suppressCount -= 1
            return
        }

        guard !isFrontmostAppSensitive() else { return }
        guard let item = extractItem(from: pasteboard) else { return }

        if recentHashes.contains(item.contentHash) { return }
        guard StorageManager.shared.isUnique(item.contentHash) else { return }

        pushToRingBuffer(item.contentHash)
        newItemPublisher.send(item)
    }

    // MARK: - Extraction
    // Priority order: Files → Images → Strings
    private func extractItem(from pasteboard: NSPasteboard) -> ClipItem? {

        // ── 1. File URLs (Finder copy, drag-and-drop, etc.) ─────────────────
        // readObjects returns NSURL instances; filter to file URLs only.
        let fileReadOptions: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]
        if let rawURLs = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: fileReadOptions
        ) as? [URL], !rawURLs.isEmpty {
            let paths = rawURLs.map(\.path).joined(separator: "\n")
            return ClipItem(content: paths, type: .file)
        }

        // ── 2. Images ────────────────────────────────────────────────────────
        if let image    = NSImage(pasteboard: pasteboard),
           let tiffData = image.tiffRepresentation,
           !tiffData.isEmpty {
            return ClipItem(content: "[Image]", type: .image, imageData: tiffData)
        }

        // ── 3. String (text / link / code) ───────────────────────────────────
        guard let raw    = pasteboard.string(forType: .string) else { return nil }
        let string = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !string.isEmpty else { return nil }

        let type: ClipType
        if string.isURL            { type = .link }
        else if string.looksLikeCode { type = .code }
        else                       { type = .text }

        return ClipItem(content: raw, type: type)
    }

    // MARK: - Sensitive-app check
    private func isFrontmostAppSensitive() -> Bool {
        guard let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        else { return false }

        let userAdded = Set(
            UserDefaults.standard.typedStringArray(
                forKey: Constants.UserDefaults.excludedBundleIDs
            ) ?? []
        )
        return Constants.SensitiveApps.bundleIDs.union(userAdded).contains(bundleID)
    }

    // MARK: - Ring buffer
    private func pushToRingBuffer(_ hash: String) {
        if recentHashes.count >= Constants.Defaults.ringBufferSize {
            recentHashes.removeFirst()
        }
        recentHashes.append(hash)
    }
}
