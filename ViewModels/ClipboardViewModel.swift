// ClipboardViewModel.swift
// ClipboardManager

import AppKit
import Combine
import Foundation

final class ClipboardViewModel: ObservableObject {

    // MARK: - Published state
    @Published var clips:        [ClipItem] = []
    @Published var searchText:   String     = ""
    @Published var selectedType: ClipType?  = nil

    /// When true the monitor is paused and a banner appears in the UI.
    @Published var isIncognito:  Bool = false {
        didSet { monitor.isPaused = isIncognito }
    }

    // MARK: - Derived list
    var filteredClips: [ClipItem] {
        let base: [ClipItem]
        if searchText.isEmpty && selectedType == nil {
            base = clips
        } else {
            base = clips.filter { item in
                let matchesSearch = searchText.isEmpty
                    || item.content.localizedCaseInsensitiveContains(searchText)
                let matchesType = selectedType == nil || item.type == selectedType
                return matchesSearch && matchesType
            }
        }
        return base.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.timestamp > rhs.timestamp
        }
    }

    // MARK: - Private
    private let monitor:      ClipboardMonitor
    private var cancellables  = Set<AnyCancellable>()
    private var hasStarted    = false

    init(monitor: ClipboardMonitor = ClipboardMonitor()) {
        self.monitor = monitor
    }

    // MARK: - Lifecycle
    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        clips = StorageManager.shared.fetchAll()

        monitor.newItemPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] item in self?.handleNewItem(item) }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: Constants.Notifications.remoteStoreChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.clips = StorageManager.shared.fetchAll()
            }
            .store(in: &cancellables)

        monitor.start()
        enforceRetentionPolicy()
    }

    private func handleNewItem(_ item: ClipItem) {
        guard !clips.contains(where: { $0.contentHash == item.contentHash }) else { return }
        clips.insert(item, at: 0)
        StorageManager.shared.save(item)
    }

    // MARK: - User actions

    func togglePin(_ item: ClipItem) {
        guard let idx = clips.firstIndex(where: { $0.id == item.id }) else { return }
        clips[idx].isPinned.toggle()
        StorageManager.shared.save(clips[idx])
    }

    func toggleSensitive(_ item: ClipItem) {
        guard let idx = clips.firstIndex(where: { $0.id == item.id }) else { return }
        clips[idx].isSensitive.toggle()
        StorageManager.shared.save(clips[idx])
    }

    func toggleIncognito() {
        isIncognito.toggle()
        // isPaused is set via the didSet observer above
    }

    func delete(_ item: ClipItem) {
        clips.removeAll { $0.id == item.id }
        StorageManager.shared.delete(item)
    }

    // MARK: - Pasteboard operations

    /// Writes item to the pasteboard without simulating a keystroke.
    func copy(_ item: ClipItem) {
        monitor.suppressNextChange()
        writeToBoard(item)
    }

    /// Writes item to the pasteboard and simulates ⌘V into the frontmost app.
    func paste(_ item: ClipItem) {
        monitor.suppressNextChange()
        writeToBoard(item)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            let src = CGEventSource(stateID: .hidSystemState)
            let dn  = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true)
            dn?.flags = .maskCommand; dn?.post(tap: .cghidEventTap)
            let up  = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false)
            up?.flags = .maskCommand; up?.post(tap: .cghidEventTap)
        }
    }

    func pasteTopItem() {
        guard let top = filteredClips.first else { return }
        paste(top)
    }

    // MARK: - Private pasteboard writer
    private func writeToBoard(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.type {
        case .image:
            if let data = item.imageData {
                pasteboard.setData(data, forType: .tiff)
            }
        case .file:
            // Restore file URLs so the receiving app can treat them as real files
            let urls = item.fileURLs as [NSURL]
            if !urls.isEmpty {
                pasteboard.writeObjects(urls)
            } else {
                pasteboard.setString(item.content, forType: .string)
            }
        default:
            pasteboard.setString(item.content, forType: .string)
        }
    }

    // MARK: - Retention policy
    func enforceRetentionPolicy() {
        let days     = SyncManager.shared.syncedRetentionDays()
        let maxCount = SyncManager.shared.syncedMaxItems()

        StorageManager.shared.applyRetentionPolicy(days: days, maxItems: maxCount)

        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())
            ?? Date.distantPast
        clips = clips.filter { $0.isPinned || $0.timestamp >= cutoff }

        let unpinned = clips.filter { !$0.isPinned }.sorted { $0.timestamp > $1.timestamp }
        if unpinned.count > maxCount {
            let toRemove = Set(unpinned.suffix(from: maxCount).map(\.id))
            clips.removeAll { !$0.isPinned && toRemove.contains($0.id) }
        }
    }
}
