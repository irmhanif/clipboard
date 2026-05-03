// ClipItem.swift
// ClipboardManager

import Foundation
import CryptoKit

// MARK: - ClipType

enum ClipType: String, Codable, CaseIterable {
    case text
    case image
    case link
    case code
    case file           // one or more file-system paths (newline-separated)

    var systemImage: String {
        switch self {
        case .text:  return "doc.text"
        case .image: return "photo"
        case .link:  return "link"
        case .code:  return "chevron.left.forwardslash.chevron.right"
        case .file:  return "doc.fill"
        }
    }

    var displayName: String {
        switch self {
        case .text:  return "Text"
        case .image: return "Image"
        case .link:  return "Link"
        case .code:  return "Code"
        case .file:  return "File"
        }
    }
}

// MARK: - ClipItem

struct ClipItem: Identifiable, Codable, Equatable {

    let id:           UUID
    let content:      String     // "[Image]" for images; newline-separated paths for files
    let type:         ClipType
    let timestamp:    Date
    var isPinned:     Bool
    var isSensitive:  Bool       // blurs the row; excluded from iCloud sync (future: local store)
    var tags:         [String]
    let contentHash:  String
    let imageData:    Data?

    static func == (lhs: ClipItem, rhs: ClipItem) -> Bool {
        lhs.contentHash == rhs.contentHash
    }

    init(
        id:           UUID     = UUID(),
        content:      String,
        type:         ClipType,
        timestamp:    Date     = Date(),
        isPinned:     Bool     = false,
        isSensitive:  Bool     = false,
        tags:         [String] = [],
        imageData:    Data?    = nil
    ) {
        self.id          = id
        self.content     = content
        self.type        = type
        self.timestamp   = timestamp
        self.isPinned    = isPinned
        self.isSensitive = isSensitive
        self.tags        = tags
        self.imageData   = imageData
        self.contentHash = ClipItem.hash(content: content, imageData: imageData)
    }

    // MARK: - SHA-256
    static func hash(content: String, imageData: Data?) -> String {
        var hasher = SHA256()
        if let data = imageData {
            hasher.update(data: data)
        } else {
            hasher.update(data: Data(content.utf8))
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Display helpers
    var previewText: String {
        switch type {
        case .image:
            return "[Image]"
        case .file:
            // Show filename(s) rather than raw paths
            let names = content
                .components(separatedBy: "\n")
                .filter { !$0.isEmpty }
                .map { URL(fileURLWithPath: $0).lastPathComponent }
            let joined = names.joined(separator: ", ")
            return joined.isEmpty ? content : joined
        default:
            let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count > 120 else { return trimmed }
            return String(trimmed.prefix(120)) + "…"
        }
    }

    /// File URLs extracted when type == .file
    var fileURLs: [URL] {
        guard type == .file else { return [] }
        return content
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .map { URL(fileURLWithPath: $0) }
    }
}
