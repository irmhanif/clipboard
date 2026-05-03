// ClipDetailView.swift
// ClipboardManager

import AppKit
import SwiftUI

struct ClipDetailView: View {
    
    let item:    ClipItem
    let onCopy:  () -> Void
    let onPaste: () -> Void
    let onToggleSensitive: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var flashCopied = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Image(systemName: item.type.systemImage)
                    .font(.system(size: 16))
                    .foregroundColor(typeColor)
                
                Text(item.type.displayName)
                    .font(.headline)
                
                Spacer()
                
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            
            Divider()
            
            // Content area
            ScrollView {
                if item.type == .image,
                   let data  = item.imageData,
                   let nsImg = NSImage(data: data) {
                    Image(nsImage: nsImg)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .cornerRadius(8)
                } else {
                    Text(item.content)
                        .font(.system(size: 13, design: item.type == .code ? .monospaced : .default))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(8)
                }
            }
            .frame(maxHeight: 400)
            
            // Metadata
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("Created:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(item.timestamp, style: .date)
                        .font(.caption)
                    Text(item.timestamp, style: .time)
                        .font(.caption)
                }
                
                if !item.tags.isEmpty {
                    HStack(spacing: 5) {
                        Text("Tags:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        ForEach(item.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.15))
                                .cornerRadius(4)
                        }
                    }
                }
            }
            .padding(.vertical, 8)
            
            Divider()
            
            // Action buttons
            HStack(spacing: 12) {
                Button {
                    onCopy()
                    flashCopied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        flashCopied = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: flashCopied ? "checkmark" : "doc.on.doc")
                        Text(flashCopied ? "Copied!" : "Copy")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(flashCopied)
                
                Button {
                    onPaste()
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.doc")
                        Text("Paste")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 500)
    }
    
    private var typeColor: Color {
        switch item.type {
        case .text:  return .blue
        case .image: return .green
        case .link:  return .orange
        case .code:  return .purple
        case .file: return .brown
        }
    }
}

// MARK: - Preview
#if DEBUG
struct ClipDetailView_Previews: PreviewProvider {
    static var previews: some View {
        ClipDetailView(
            item: ClipItem(
                content: """
                func calculateSum(a: Int, b: Int) -> Int {
                    return a + b
                }
                
                let result = calculateSum(a: 5, b: 3)
                print("The result is \\(result)")
                """,
                type: .code,
                tags: ["swift", "example"]
            ),
            onCopy: { print("Copy") },
            onPaste: { print("Paste") },
            onToggleSensitive: { print("Toggle Sensitive")}
        )
    }
}
#endif
