// ClipItemRow.swift
// ClipboardManager

import AppKit
import SwiftUI

struct ClipItemRow: View {

    let item:            ClipItem
    let onPin:           () -> Void
    let onCopy:          () -> Void
    let onPaste:         () -> Void
    let onDelete:        () -> Void
    let onToggleSensitive: () -> Void

    @State private var showDetail   = false
    @State private var flashCopied  = false
    @State private var revealed     = false   // tap-to-reveal for sensitive items

    var body: some View {
        HStack(alignment: .center, spacing: 10) {

            // ── Type icon ──────────────────────────────────────────────────
            Image(systemName: item.type.systemImage)
                .font(.system(size: 13))
                .foregroundColor(typeColor)
                .frame(width: 18, alignment: .center)

            // ── Content preview ────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 3) {
                contentPreview
                metaRow
            }

            Spacer(minLength: 4)

            // ── Action buttons ─────────────────────────────────────────────
            HStack(spacing: 2) {
                iconButton("eye",          help: "View full content") { showDetail = true }
                iconButton(
                    flashCopied ? "checkmark" : "doc.on.doc",
                    help: "Copy to clipboard",
                    tint: flashCopied ? .green : nil
                ) {
                    onCopy()
                    flashCopied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { flashCopied = false }
                }
                iconButton(item.isPinned ? "pin.fill" : "pin",
                           help: item.isPinned ? "Unpin" : "Pin",
                           tint: item.isPinned ? .yellow : nil,
                           action: onPin)
                iconButton("trash", help: "Delete", action: onDelete)
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 2)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onPaste() }
        .contextMenu {
            Button("View")  { showDetail = true }
            Button("Copy")  { onCopy() }
            Button("Paste") { onPaste() }
            Divider()
            Button(item.isPinned    ? "Unpin"          : "Pin")            { onPin() }
            Button(item.isSensitive ? "Unmark Sensitive" : "Mark Sensitive") { onToggleSensitive() }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
        .sheet(isPresented: $showDetail) {
            ClipDetailView(
                item:              item,
                onCopy:            onCopy,
                onPaste:           onPaste,
                onToggleSensitive: onToggleSensitive
            )
        }
        // Reset revealed state whenever the row is re-used for a different item
        .onChange(of: item.id) { _ in revealed = false }
    }

    // MARK: - Content preview

    @ViewBuilder
    private var contentPreview: some View {
        if item.isSensitive && !revealed {
            // Blur + tap-to-reveal
            ZStack {
                Text(item.previewText)
                    .font(.system(size: 12))
                    .lineLimit(2)
                    .blur(radius: 6)
                    .allowsHitTesting(false)

                HStack(spacing: 4) {
                    Image(systemName: "eye.slash")
                        .font(.caption2)
                    Text("Tap to reveal")
                        .font(.caption2)
                }
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.thinMaterial)
                .cornerRadius(6)
            }
            .onTapGesture { revealed = true }

        } else if item.type == .image,
                  let data  = item.imageData,
                  let nsImg = NSImage(data: data) {
            Image(nsImage: nsImg)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 72, alignment: .leading)
                .cornerRadius(4)

        } else if item.type == .file {
            filePreview

        } else {
            Text(item.previewText)
                .font(.system(size: 12))
                .lineLimit(2)
                .foregroundColor(.primary)
        }
    }

    @ViewBuilder
    private var filePreview: some View {
        let urls = item.fileURLs
        if urls.isEmpty {
            Text(item.content)
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(2)
                .foregroundColor(.primary)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(urls.prefix(3), id: \.path) { url in
                    HStack(spacing: 4) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .frame(width: 14, height: 14)
                        Text(url.lastPathComponent)
                            .font(.system(size: 12))
                            .lineLimit(1)
                    }
                }
                if urls.count > 3 {
                    Text("+ \(urls.count - 3) more…")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private var metaRow: some View {
        HStack(spacing: 5) {
            if item.isSensitive {
                Image(systemName: "lock.fill")
                    .font(.caption2)
                    .foregroundColor(.orange)
            }
            Text(item.timestamp.timeAgoDisplay())
                .font(.caption2)
                .foregroundColor(.secondary)
            ForEach(item.tags, id: \.self) { tag in
                Text(tag)
                    .font(.caption2)
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(Color.accentColor.opacity(0.12))
                    .cornerRadius(3)
            }
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func iconButton(
        _ symbol: String,
        help: String,
        tint: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundColor(tint ?? .secondary)
                .frame(width: 22, height: 22)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var typeColor: Color {
        switch item.type {
        case .text:  return .blue
        case .image: return .green
        case .link:  return .orange
        case .code:  return .purple
        case .file:  return .teal
        }
    }
}
