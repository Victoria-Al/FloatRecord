import AppKit
import SwiftUI

enum PanelTab: String {
    case notes
    case clipboard
}

/// 供 SwiftUI 视图调用，控制面板隐藏、分区切换、拖动与焦点。
final class PanelController: ObservableObject {
    @Published var tab: PanelTab = .notes
    var hideAction: (() -> Void)?
    var refreshHotkeysAction: (() -> Void)?
    var moveAction: ((CGSize) -> Void)?
    var setFloatingAction: ((Bool) -> Void)?

    func hide() {
        hideAction?()
    }

    func show(_ tab: PanelTab) {
        self.tab = tab
    }

    func refreshHotkeys() {
        refreshHotkeysAction?()
    }

    /// SwiftUI 坐标 y 向下，AppKit 窗口 y 向上，由 moveAction 负责转换。
    func move(by delta: CGSize) {
        moveAction?(delta)
    }

    /// 弹窗时临时降级为普通层级，避免被悬浮面板盖住。
    func setFloating(_ floating: Bool) {
        setFloatingAction?(floating)
    }
}

/// 非激活面板会吞掉第一次点击；重写 acceptsFirstMouse 让 SwiftUI 控件收到首击。
final class AcceptsFirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

/// 悬浮、不抢占焦点的面板。
final class FloatingPanel: NSPanel {
    /// 关键：NSPanel 对 borderless/nonactivating 面板默认返回 false，
    /// 导致 makeKey() 被忽略、TextEditor/TextField 永远无法输入。
    override var canBecomeKey: Bool { true }

    init<Content: View>(content: Content) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 540),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        // 只在确实需要键盘的控件被点击时成为 key，避免点空白处抢焦点。
        becomesKeyOnlyIfNeeded = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        ignoresMouseEvents = false
        contentView = AcceptsFirstMouseHostingView(rootView: content)
    }

    /// 点击面板时提升为 key window 并激活 App。
    /// 窗口的 sendEvent 一定先于视图分发被调用，比局部事件监听更可靠。
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown || event.type == .leftMouseDragged {
            if !isKeyWindow {
                makeKey()
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        super.sendEvent(event)
    }

    /// 显示在屏幕上方、菜单栏之下。
    func positionTopCenter() {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let panelSize = frame.size
        let origin = NSPoint(
            x: visible.midX - panelSize.width / 2,
            y: visible.maxY - panelSize.height - 28
        )
        setFrame(NSRect(origin: origin, size: panelSize), display: true)
    }

    /// 供 header 拖动使用；SwiftUI 的 y 与窗口坐标相反。
    func move(by delta: CGSize) {
        var origin = frame.origin
        origin.x += delta.width
        origin.y -= delta.height
        setFrameOrigin(origin)
    }
}
