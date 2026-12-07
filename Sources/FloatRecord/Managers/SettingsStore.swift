import Foundation
import ServiceManagement

final class SettingsStore: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var notesDirectoryURL: URL {
        didSet { Self.saveURL(notesDirectoryURL, forKey: SettingsKeys.notesDirectory) }
    }
    @Published var lastOpenedNoteURL: URL? {
        didSet { Self.saveURL(lastOpenedNoteURL, forKey: SettingsKeys.lastOpenedNote) }
    }
    @Published var historyLimit: Int {
        didSet { defaults.set(historyLimit, forKey: SettingsKeys.historyLimit) }
    }
    @Published var zenModeEnabled: Bool {
        didSet { defaults.set(zenModeEnabled, forKey: SettingsKeys.zenMode) }
    }
    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: SettingsKeys.launchAtLogin)
            applyLoginItem()
        }
    }
    @Published var panelHotkey: HotkeyCombo {
        didSet {
            defaults.set(panelHotkey.keyCode, forKey: SettingsKeys.togglePanelKeyCode)
            defaults.set(panelHotkey.modifiers, forKey: SettingsKeys.togglePanelModifiers)
        }
    }
    @Published var historyHotkey: HotkeyCombo {
        didSet {
            defaults.set(historyHotkey.keyCode, forKey: SettingsKeys.toggleHistoryKeyCode)
            defaults.set(historyHotkey.modifiers, forKey: SettingsKeys.toggleHistoryModifiers)
        }
    }

    init() {
        if let url = Self.loadURL(forKey: SettingsKeys.notesDirectory) {
            notesDirectoryURL = url
        } else {
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("FloatRecord", isDirectory: true)
            notesDirectoryURL = url
            Self.saveURL(url, forKey: SettingsKeys.notesDirectory)
        }
        lastOpenedNoteURL = Self.loadURL(forKey: SettingsKeys.lastOpenedNote)
        historyLimit = defaults.object(forKey: SettingsKeys.historyLimit) as? Int ?? 200
        zenModeEnabled = defaults.bool(forKey: SettingsKeys.zenMode)
        launchAtLogin = defaults.bool(forKey: SettingsKeys.launchAtLogin)

        let panelCode = UInt32(defaults.integer(forKey: SettingsKeys.togglePanelKeyCode))
        let panelMods = UInt32(defaults.integer(forKey: SettingsKeys.togglePanelModifiers))
        panelHotkey = panelCode == 0 ? .defaultPanel : HotkeyCombo(keyCode: panelCode, modifiers: panelMods)

        let historyCode = UInt32(defaults.integer(forKey: SettingsKeys.toggleHistoryKeyCode))
        let historyMods = UInt32(defaults.integer(forKey: SettingsKeys.toggleHistoryModifiers))
        historyHotkey = historyCode == 0 ? .defaultHistory : HotkeyCombo(keyCode: historyCode, modifiers: historyMods)
    }

    /// 以绝对路径字符串存储，避免 UserDefaults 把 URL 写成 "~/..." 导致重启后 fileExists 失败。
    private static func saveURL(_ url: URL?, forKey key: String) {
        guard let url else {
            UserDefaults.standard.removeObject(forKey: key)
            return
        }
        UserDefaults.standard.set(url.path, forKey: key)
    }

    private static func loadURL(forKey key: String) -> URL? {
        guard let path = UserDefaults.standard.string(forKey: key) else { return nil }
        return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
    }

    private func applyLoginItem() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("FloatRecord: 登录自启设置失败: \(error.localizedDescription)")
        }
    }
}
