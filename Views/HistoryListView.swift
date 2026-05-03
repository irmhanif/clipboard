// HistoryListView.swift
// ClipboardManager
//
// The main popover content view.
// Receives `ClipboardViewModel` as an @EnvironmentObject — AppDelegate creates
// the single instance, starts it, and injects it when building the NSPopover.

import SwiftUI

struct HistoryListView: View {

    @EnvironmentObject var viewModel: ClipboardViewModel

    var body: some View {
        VStack(spacing: 0) {

            // ── Search bar ─────────────────────────────────────────────────
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search…", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(8)
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // ── Incognito banner ───────────────────────────────────────────
            if viewModel.isIncognito {
                HStack(spacing: 6) {
                    Image(systemName: "eye.slash.fill")
                        .font(.caption)
                    Text("Incognito — clipboard not being recorded")
                        .font(.caption)
                    Spacer()
                    Button("Resume") { viewModel.toggleIncognito() }
                        .font(.caption)
                        .buttonStyle(.plain)
                        .foregroundColor(.accentColor)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.12))
                .foregroundColor(.orange)
            }

            // ── Type filter chips ──────────────────────────────────────────
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    FilterChip(
                        title: "All",
                        icon: nil,
                        isSelected: viewModel.selectedType == nil
                    ) {
                        viewModel.selectedType = nil
                    }
                    ForEach(ClipType.allCases, id: \.self) { type in
                        FilterChip(
                            title: type.displayName,
                            icon: type.systemImage,
                            isSelected: viewModel.selectedType == type
                        ) {
                            viewModel.selectedType =
                                viewModel.selectedType == type ? nil : type
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
            .padding(.bottom, 6)

            Divider()

            // ── Clip list ──────────────────────────────────────────────────
            if viewModel.filteredClips.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "clipboard")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    Text(
                        viewModel.clips.isEmpty
                            ? "Nothing copied yet"
                            : "No results"
                    )
                    .foregroundColor(.secondary)
                    .font(.callout)
                }
                Spacer()
            } else {
                List(viewModel.filteredClips) { item in
                    ClipItemRow(
                        item:              item,
                        onPin:             { viewModel.togglePin(item)       },
                        onCopy:            { viewModel.copy(item)            },
                        onPaste:           { viewModel.paste(item)           },
                        onDelete:          { viewModel.delete(item)          },
                        onToggleSensitive: { viewModel.toggleSensitive(item) }
                    )
                    .listRowInsets(
                        EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
                    )
                }
                .listStyle(.plain)
            }

            Divider()

            // ── Bottom bar ─────────────────────────────────────────────────
            HStack {
                Text(
                    viewModel.filteredClips.count == 1
                        ? "1 item"
                        : "\(viewModel.filteredClips.count) items"
                )
                .font(.caption)
                .foregroundColor(.secondary)

                Spacer()

                // Incognito toggle
                Button {
                    viewModel.toggleIncognito()
                } label: {
                    Image(systemName: viewModel.isIncognito ? "eye.slash.fill" : "eye.slash")
                        .font(.caption)
                        .foregroundColor(viewModel.isIncognito ? .orange : .secondary)
                }
                .buttonStyle(.plain)
                .help(viewModel.isIncognito ? "Resume recording" : "Pause recording (Incognito)")

                Button("Clear All") {
                    let toDelete = viewModel.filteredClips
                    toDelete.forEach { viewModel.delete($0) }
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.red)
                .disabled(viewModel.filteredClips.isEmpty)

                // Quit button
                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Quit Clipboard Manager")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .frame(width: 320, height: 480)
    }
}

// MARK: - Filter chip

struct FilterChip: View {
    let title:      String
    let icon:       String?
    let isSelected: Bool
    let action:     () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2)
                }
                Text(title)
                    .font(.caption)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                isSelected
                    ? Color.accentColor
                    : Color(NSColor.controlBackgroundColor)
            )
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#if DEBUG
struct HistoryListView_Previews: PreviewProvider {
    static var previews: some View {
        let vm = ClipboardViewModel()
        HistoryListView()
            .environmentObject(vm)
    }
}
#endif
