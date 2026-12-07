import AppKit

/// 入口：菜单栏应用（无 Dock 图标、无主窗口）。
/// 使用纯 AppKit 生命周期，SwiftUI 视图由 NSPanel 中的 NSHostingView 承载。
@main
enum FloatRecordMain {
    /// NSApplication.delegate 是 weak，必须持有强引用。
    private static var strongDelegate: AppDelegate?

    static func main() {
        let app = NSApplication.shared
        // 同时适配「直接运行可执行文件」与「.app bundle（Info.plist LSUIElement）」。
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        strongDelegate = delegate
        app.delegate = delegate
        app.run()
    }
}
