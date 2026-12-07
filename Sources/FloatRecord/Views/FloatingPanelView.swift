import AppKit
import SwiftUI

/// 无标题栏面板的原生拖动区：把 mouseDown 交给 Window Server，支持空间切换等系统行为。
private final class WindowDragArea: NSView {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

private struct WindowDragBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragArea { WindowDragArea() }
    func updateNSView(_ nsView: WindowDragArea, context: Context) {}
}

struct FloatingPanelView: View {
    @EnvironmentObject private var panel: PanelController
    @EnvironmentObject private var settings: SettingsStore
    @State private var showSettings = false

    var body: some View {
        ZStack {
            VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(spacing: 0) {
                header
                Divider()
                if showSettings {
                    SettingsView(onClose: { showSettings = false })
                } else {
                    switch panel.tab {
                    case .notes:
                        NoteEditorView()
                    case .clipboard:
                        ClipboardHistoryView()
                    }
                }
            }
            .padding(.bottom, 6)
        }
        .frame(width: 420, height: 540)
        .onChange(of: panel.tab) { _ in showSettings = false }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                showSettings = false
                panel.show(.notes)
            } label: {
                Text("笔记")
                    .font(.system(size: 12, weight: panel.tab == .notes && !showSettings ? .semibold : .regular))
                    .foregroundColor(panel.tab == .notes && !showSettings ? .primary : .secondary)
            }
            .buttonStyle(.plain)

            Button {
                showSettings = false
                panel.show(.clipboard)
            } label: {
                Text("剪贴板")
                    .font(.system(size: 12, weight: panel.tab == .clipboard && !showSettings ? .semibold : .regular))
                    .foregroundColor(panel.tab == .clipboard && !showSettings ? .primary : .secondary)
            }
            .buttonStyle(.plain)

            Spacer()

            if panel.tab == .notes && !showSettings {
                Button {
                    settings.zenModeEnabled.toggle()
                } label: {
                    Image(systemName: settings.zenModeEnabled ? "sidebar.left" : "rectangle.center.inset.filled")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Zen 模式（隐藏笔记列表）")
            }

            Button {
                showSettings.toggle()
            } label: {
                Image(systemName: "gearshape").foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help("设置")

            Button {
                panel.hide()
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help("隐藏（Esc 或再按一次快捷键）")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        // 空白处可拖动窗口；按钮位于其上层，点击不受影响。
        .background(WindowDragBackground())
    }
}
