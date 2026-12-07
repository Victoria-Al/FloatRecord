import SwiftUI

struct ClipboardHistoryView: View {
    @EnvironmentObject private var clipboard: ClipboardManager
    @EnvironmentObject private var panel: PanelController

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("剪贴板历史")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    clipboard.clearAll()
                } label: {
                    Text("清空").font(.caption).foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(clipboard.items) { item in
                        ClipboardRowView(item: item)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
        .onExitCommand {
            panel.hide()
        }
    }
}
