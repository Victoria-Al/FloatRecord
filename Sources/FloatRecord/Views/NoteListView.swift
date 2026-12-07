import SwiftUI

struct NoteListView: View {
    @EnvironmentObject private var notes: NoteManager

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("笔记")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    notes.createNote()
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.plain)
                .help("新建笔记")
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 4)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(notes.notes) { note in
                        Button {
                            notes.currentNote = note
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.text").font(.caption)
                                Text(note.title).font(.system(size: 12)).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(notes.currentNote?.id == note.id ? Color.accentColor.opacity(0.18) : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                notes.deleteNote(note)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }
}
