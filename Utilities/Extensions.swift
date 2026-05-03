// Extensions.swift
// ClipboardManager

import Foundation
import AppKit
import Carbon

// MARK: - Date
extension Date {
    /// Human-readable relative string, e.g. "2 min. ago".
    func timeAgoDisplay() -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}

// MARK: - String
extension String {
    /// Returns `true` when the string looks like an http/https/ftp URL.
    var isURL: Bool {
        guard let url = URL(string: self),
              let scheme = url.scheme,
              url.host != nil else { return false }
        return ["http", "https", "ftp"].contains(scheme.lowercased())
    }

    /// Heuristic: at least 3 common code tokens present.
    var looksLikeCode: Bool {
        let signals = [
            "func ", "var ", "let ", "class ", "struct ", "import ", "enum ",
            "def ", "return ", "if ", "else ", "for ", "while ", "switch ",
            "{", "}", "=>", "->", "//", "/*", "*/",
            "const ", "public ", "private ", "override ", "self.", "this.",
        ]
        return signals.filter { self.contains($0) }.count >= 3
    }

    /// Convert a 4-character string to a FourCharCode (used for Carbon signatures).
    var fourCharCode: FourCharCode {
        var result: FourCharCode = 0
        for byte in utf8.prefix(4) {
            result = (result << 8) | FourCharCode(byte)
        }
        return result
    }
}

// MARK: - NSEvent.ModifierFlags  →  Carbon modifier mask
extension NSEvent.ModifierFlags {
    /// Convert Cocoa modifier flags to the bit mask expected by Carbon's RegisterEventHotKey.
    var carbonFlags: UInt32 {
        var carbon: UInt32 = 0
        if contains(.command) { carbon |= UInt32(cmdKey)     }
        if contains(.option)  { carbon |= UInt32(optionKey)  }
        if contains(.shift)   { carbon |= UInt32(shiftKey)   }
        if contains(.control) { carbon |= UInt32(controlKey) }
        return carbon
    }
}

// MARK: - UserDefaults convenience
extension UserDefaults {
    /// Returns a `[String]` typed array for a key, or `nil`.
    func typedStringArray(forKey key: String) -> [String]? {
        array(forKey: key) as? [String]
    }
}
