import AppKit
import SwiftUI

struct ClipboardRowView: View {
    @EnvironmentObject private var clipboard: ClipboardManager
    let item: ClipboardItem

    var body: some View {
        // 用 Button 而非 onTapGesture：在非激活面板里 Button 的单击更可靠。
        Button {
            clipboard.copy(item)
        } label: {
            HStack(spacing: 10) {
                thumbnail
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.preview)
                        .font(.system(size: 12))
                        .lineLimit(2)
                    Text(item.createdAt, style: .time)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                clipboard.copy(item)
            } label: {
                Label("复制", systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                clipboard.delete(item)
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if item.kind == .image,
           let path = item.thumbnailPath,
           let image = NSImage(contentsOfFile: path) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 42, height: 42)
                .cornerRadius(4)
        } else {
            Image(systemName: "doc.text")
                .font(.system(size: 18))
                .foregroundColor(.secondary)
                .frame(width: 42, height: 42)
        }
    }
}
