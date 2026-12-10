import AppKit
import SwiftUI

/// 点击后进入录制状态；按键捕获由 Coordinator 的局部监听完成，不依赖 firstResponder。
private final class HotkeyCaptureView: NSView {
    var onClick: (() -> Void)?

    override func mouseDown(with event: NSEvent) {
        layer?.borderColor = NSColor.controlAccentColor.cgColor
        onClick?()
        super.mouseDown(with: event)
    }
}

private struct HotkeyRecorder: NSViewRepresentable {
    let onCapture: (HotkeyCombo) -> Void

    final class Coordinator {
        private var monitor: Any?
        private let onCapture: (HotkeyCombo) -> Void

        init(_ onCapture: @escaping (HotkeyCombo) -> Void) {
            self.onCapture = onCapture
        }

        /// 点击录制框后开始监听按键；Esc 取消，组合键录制完成后自动停止。
        func start() {
            stop()
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                guard let self else { return event }
                if event.keyCode == 53 { // Esc 取消
                    self.stop()
                    return nil
                }
                let combo = HotkeyCombo.from(event: event)
                guard combo.modifiers != 0 else { return nil }
                let callback = self.onCapture
                self.stop()
                callback(combo)
                return nil
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }

        deinit { stop() }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture)
    }

    func makeNSView(context: Context) -> HotkeyCaptureView {
        let view = HotkeyCaptureView()
        view.wantsLayer = true
        view.layer?.cornerRadius = 4
        view.layer?.borderWidth = 1
        view.layer?.borderColor = NSColor.separatorColor.cgColor
        view.toolTip = "点击后按下组合键，Esc 取消"
        view.onClick = { [weak coordinator = context.coordinator] in
            coordinator?.start()
        }
        return view
    }

    func updateNSView(_ nsView: HotkeyCaptureView, context: Context) {}
}

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var notes: NoteManager
    @EnvironmentObject private var panel: PanelController
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("设置").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }

            Group {
                Text("笔记目录").font(.caption).foregroundColor(.secondary)
                HStack {
                    Text(settings.notesDirectoryURL.path)
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("选择…") { chooseDirectory() }
                        .buttonStyle(.plain)
                        .font(.caption)
                }

                Divider()

                settingRow("唤起笔记") {
                    Text(settings.panelHotkey.display).font(.caption)
                    HotkeyRecorder { combo in
                        settings.panelHotkey = combo
                        panel.refreshHotkeys()
                    }
                    .frame(width: 96, height: 24)
                }

                settingRow("剪贴板历史") {
                    Text(settings.historyHotkey.display).font(.caption)
                    HotkeyRecorder { combo in
                        settings.historyHotkey = combo
                        panel.refreshHotkeys()
                    }
                    .frame(width: 96, height: 24)
                }

                Divider()

                Toggle("Zen 模式（隐藏笔记列表）", isOn: $settings.zenModeEnabled)
                    .font(.system(size: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Toggle("登录时自动启动", isOn: $settings.launchAtLogin)
                        .font(.system(size: 12))
                    if let error = settings.loginItemError {
                        Text(error)
                            .font(.caption2)
                            .foregroundColor(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack {
                    Text("历史上限").font(.system(size: 12))
                    Spacer()
                    Stepper("\(settings.historyLimit)", value: $settings.historyLimit, in: 10...1000, step: 10)
                        .font(.caption)
                }
            }

            Spacer()
            Text("快捷键需在面板内点击录制框后按键；Esc 在编辑时可直接隐藏面板。")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(14)
    }

    private func settingRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title).font(.system(size: 12))
            Spacer()
            content()
        }
    }

    private func chooseDirectory() {
        // 悬浮面板 level=.floating 会盖住 NSOpenPanel；临时降级并激活 App。
        panel.setFloating(false)
        NSApp.activate(ignoringOtherApps: true)
        let openPanel = NSOpenPanel()
        openPanel.canChooseDirectories = true
        openPanel.canChooseFiles = false
        openPanel.allowsMultipleSelection = false
        openPanel.begin { response in
            panel.setFloating(true)
            guard response == .OK, let url = openPanel.url else { return }
            DispatchQueue.main.async {
                settings.notesDirectoryURL = url
                notes.reconcile()
            }
        }
    }
}
