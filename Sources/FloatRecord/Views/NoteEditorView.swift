import SwiftUI

struct NoteEditorView: View {
    @EnvironmentObject private var notes: NoteManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var panel: PanelController

    @State private var content = ""
    @State private var showPreview = false
    @State private var isEditingTitle = false
    @State private var draftTitle = ""
    @FocusState private var titleFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            if !settings.zenModeEnabled {
                NoteListView()
                    .frame(width: 132)
                Divider()
            }

            VStack(spacing: 0) {
                titleBar
                Divider()

                if showPreview {
                    MarkdownPreviewView(text: content)
                } else {
                    TextEditor(text: $content)
                        .font(.system(size: 13))
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .onChange(of: content) { newValue in
                            notes.updateContent(newValue)
                        }
                        .onExitCommand {
                            panel.hide()
                        }
                }

                HStack {
                    Spacer()
                    Button {
                        showPreview.toggle()
                    } label: {
                        Text(showPreview ? "编辑" : "预览")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 12)
                    .padding(.bottom, 6)
                }
            }
        }
        .onAppear(perform: syncFromNote)
        .onChange(of: notes.currentNote?.id) { _ in syncFromNote() }
    }

    private func syncFromNote() {
        content = notes.currentNote?.content ?? ""
        draftTitle = notes.currentNote?.title ?? ""
        isEditingTitle = false
    }

    private var titleBar: some View {
        HStack {
            if isEditingTitle {
                TextField("标题", text: $draftTitle, onCommit: {
                    if let note = notes.currentNote {
                        notes.setTitle(draftTitle, for: note)
                    }
                    isEditingTitle = false
                })
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13, weight: .semibold))
                .focused($titleFocused)
                .onAppear { titleFocused = true }
            } else {
                Button {
                    isEditingTitle = true
                } label: {
                    Text(notes.currentNote?.title ?? "未命名")
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
