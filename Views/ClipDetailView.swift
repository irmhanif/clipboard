// ClipDetailView.swift
// ClipboardManager

import AppKit
import SwiftUI

struct ClipDetailView: View {

    let item:              ClipItem
    let onCopy:            () -> Void
    let onPaste:           () -> Void
    let onToggleSensitive: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var copied   = false
    @State private var revealed = false

    var body: some View {
        VStack(spacing: 0) {

            // ── Header ────────────────────────────────────────────────────
            HStack(spacing: 8) {
                Label(item.type.displayName, systemImage: item.type.systemImage)
                    .font(.caption)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(typeColor.opacity(0.15))
                    .foregroundColor(typeColor)
                    .cornerRadius(6)

                if item.isSensitive {
                    Label("Sensitive", systemImage: "lock.fill")
                        .font(.caption)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.orange.opacity(0.15))
                        .foregroundColor(.orange)
                        .cornerRadius(6)
                }

                Spacer()

                Text(item.timestamp.timeAgoDisplay())
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary).font(.title3)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)

            Divider()

            // ── Content area ──────────────────────────────────────────────
            ScrollView {
                Group {
                    // Sensitive items blurred until the user explicitly reveals
                    if item.isSensitive && !revealed {
                        ZStack {
                            contentBody
                                .blur(radius: 10)
                                .allowsHitTesting(false)
                            Button {
                                withAnimation(.easeIn(duration: 0.15)) { revealed = true }
                            } label: {
                                Label("Reveal content", systemImage: "eye")
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(.thinMaterial)
                                    .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        contentBody
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }

            // ── Tags ──────────────────────────────────────────────────────
            if !item.tags.isEmpty {
                Divider()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(item.tags, id: \.self) { tag in
                            Text(tag).font(.caption2)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.15))
                                .cornerRadius(4)
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 6)
                }
            }

            Divider()

            // ── Action bar ────────────────────────────────────────────────
            HStack(spacing: 8) {

                // Open in browser (links only)
                if item.type == .link, let url = URL(string: item.content) {
                    Button {
                        NSWorkspace.shared.open(url)
                    } label: {
                        Label("Open", systemImage: "safari").font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                }

                // Reveal in Finder (files only)
                if item.type == .file, let first = item.fileURLs.first {
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting(item.fileURLs)
                    } label: {
                        Label("Show in Finder", systemImage: "folder").font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                // Sensitivity toggle
                Button {
                    onToggleSensitive()
                } label: {
                    Label(
                        item.isSensitive ? "Unmark" : "Mark Sensitive",
                        systemImage: item.isSensitive ? "lock.open" : "lock"
                    )
                    .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.bordered)
                .tint(item.isSensitive ? .orange : nil)

                // Copy
                Button {
                    onCopy()
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                } label: {
                    Label(copied ? "Copied!" : "Copy",
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12, weight: .medium))
                        .frame(minWidth: 68)
                }
                .buttonStyle(.bordered)
                .tint(copied ? .green : nil)

                // Paste
                Button {
                    onPaste(); dismiss()
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                        .font(.system(size: 12, weight: .medium))
                        .frame(minWidth: 68)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
        }
        .frame(width: 480, height: 380)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Content renderers

    @ViewBuilder
    private var contentBody: some View {
        switch item.type {
        case .text:   textContent
        case .code:   codeContent
        case .link:   linkContent
        case .image:  imageContent
        case .file:   fileContent
        }
    }

    private var textContent: some View {
        Text(item.content)
            .font(.system(size: 13))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var codeContent: some View {
        Text(item.content)
            .font(.system(size: 12, design: .monospaced))
            .textSelection(.enabled)
            .padding(12)
            .background(Color(NSColor.textBackgroundColor))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6)
                .stroke(Color(NSColor.separatorColor), lineWidth: 1))
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var linkContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(item.content)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.accentColor)
                .textSelection(.enabled)
                .padding(10)
                .background(Color.accentColor.opacity(0.06))
                .cornerRadius(6)

            if let url = URL(string: item.content), let host = url.host {
                HStack(spacing: 5) {
                    Image(systemName: "globe").font(.caption).foregroundColor(.secondary)
                    Text(host).font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var imageContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let data = item.imageData, let nsImg = NSImage(data: data) {
                Image(nsImage: nsImg)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .cornerRadius(6)
                    .frame(maxWidth: .infinity)

                Text("\(Int(nsImg.size.width)) × \(Int(nsImg.size.height)) px")
                    .font(.caption2).foregroundColor(.secondary)
            } else {
                Text("Image data unavailable").foregroundColor(.secondary)
            }
        }
    }

    private var fileContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(item.fileURLs, id: \.path) { url in
                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                        .resizable().frame(width: 24, height: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(url.lastPathComponent)
                            .font(.system(size: 13, weight: .medium))
                        Text(url.path)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        // File size if accessible
                        if let size = fileSize(at: url) {
                            Text(size)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Helpers

    private func fileSize(at url: URL) -> String? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let bytes = attrs[.size] as? Int64 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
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
