import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = SettingsStore()
    private lazy var noteManager = NoteManager(settings: settings)
    private lazy var clipboardManager = ClipboardManager(settings: settings)
    private let panelController = PanelController()

    private var statusController: StatusItemController?
    private var panel: FloatingPanel?
    private var panelHotkeyID: UInt32 = 0
    private var historyHotkeyID: UInt32 = 0
    private var escapeMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        noteManager.reconcile()
        clipboardManager.start()

        let root = FloatingPanelView()
            .environmentObject(settings)
            .environmentObject(noteManager)
            .environmentObject(clipboardManager)
            .environmentObject(panelController)
        let panel = FloatingPanel(content: root)
        self.panel = panel

        panelController.hideAction = { [weak self] in
            self?.panel?.orderOut(nil)
        }
        panelController.refreshHotkeysAction = { [weak self] in
            self?.registerHotkeys()
        }
        panelController.moveAction = { [weak self] delta in
            self?.panel?.move(by: delta)
        }
        panelController.setFloatingAction = { [weak self] floating in
            self?.panel?.level = floating ? .floating : .normal
        }

        statusController = StatusItemController()
        statusController?.onToggle = { [weak self] in
            self?.toggleNotesPanel()
        }
        statusController?.onOpenSettings = { [weak self] in
            guard let self else { return }
            self.panelController.show(.notes)
            self.showPanel()
        }

        registerHotkeys()
        installEscapeMonitor()
    }

    func applicationWillTerminate(_ notification: Notification) {
        clipboardManager.stop()
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
    }

    /// LSUIElement 应用没有可见菜单栏，SwiftUI 也不会自动建 mainMenu。
    /// 但 TextEditor 的 Cmd+A/C/V/X/Z 等标准编辑命令依赖 Edit 菜单的 key equivalent，
    /// 必须显式提供一个 mainMenu（不会显示，仅用于动作分发）。
    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(NSMenuItem(title: "隐藏 FloatRecord", action: #selector(NSApp.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "退出 FloatRecord", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q"))
        mainMenu.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editItem.submenu = editMenu
        editMenu.addItem(NSMenuItem(title: "撤销", action: Selector("undo:"), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: "重做", action: Selector("redo:"), keyEquivalent: "Z"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        mainMenu.addItem(editItem)

        NSApp.mainMenu = mainMenu
    }

    private func registerHotkeys() {
        let manager = HotkeyManager.shared
        if panelHotkeyID != 0 { manager.unregister(panelHotkeyID) }
        if historyHotkeyID != 0 { manager.unregister(historyHotkeyID) }

        panelHotkeyID = manager.register(settings.panelHotkey) { [weak self] in
            guard let self else { return }
            self.toggleNotesPanel()
        }
        historyHotkeyID = manager.register(settings.historyHotkey) { [weak self] in
            guard let self else { return }
            if self.panel?.isVisible == true && self.panelController.tab == .clipboard {
                self.panel?.orderOut(nil)
            } else {
                self.panelController.show(.clipboard)
                self.showPanel()
            }
        }
    }

    private func toggleNotesPanel() {
        guard let panel else { return }
        if panel.isVisible && panelController.tab == .notes {
            panel.orderOut(nil)
        } else {
            panelController.show(.notes)
            showPanel()
        }
    }

    private func showPanel() {
        guard let panel else { return }
        noteManager.ensureDirectory()
        panel.positionTopCenter()
        panel.orderFrontRegardless()
    }

    /// 面板成为 key 时 Esc 直接隐藏；非 key 的历史视图靠全局快捷键切换。
    private func installEscapeMonitor() {
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self,
                  event.keyCode == 53,
                  self.panel?.isVisible == true else { return event }
            self.panel?.orderOut(nil)
            return nil
        }
    }
}
