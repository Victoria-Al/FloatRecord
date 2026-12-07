# FloatRecord

macOS 上的自用轻量速记工具：**零窗口切换**——全局快捷键唤起悬浮窗记 Markdown 笔记，悬浮在其他应用之上且不抢焦点，并附带剪贴板历史（文本 / 图片）。

完全免费、无账号、无云同步，数据全部以本地明文文件存储。

## 功能

- **悬浮笔记窗**：全局快捷键唤起，悬浮于全屏应用之上，唤起时不隐藏、不激活其他窗口；header 可拖动。
- **Markdown 笔记**：一笔记一 `.md` 文件；支持新建、改标题（同步文件名与正文首行）、编辑/预览切换、0.5s 防抖自动保存。重启自动打开上次笔记。
- **剪贴板历史**：监听文本与图片，单击回填、右键删除、可清空；hash 去重、条数上限可配。
- **快捷键**：`⌘⇧B` 唤起/隐藏笔记，`⌘⇧V` 打开/隐藏剪贴板历史（均可在设置里改录）。
- **编辑快捷键**：`⌘A` 全选、`⌘C` 复制、`⌘V` 粘贴、`⌘X` 剪切、`⌘Z` 撤销、`⌘⇧Z` 重做。
- **其他**：Zen 模式（隐藏笔记列表）、登录自启、菜单栏图标与右键菜单。

## 开发进度

当前版本：**v0.1**（2026-12-07 完成首个可用版本并推送 GitHub）。

### 已完成

| 模块 | 功能 | 状态 |
|---|---|---|
| 悬浮面板 | 全局快捷键唤起/隐藏、可拖动、全屏应用之上悬浮、不抢焦点 | ✅ |
| 笔记 | `.md` 文件存储、新建/改标题、编辑/预览、自动保存、打开上次文件 | ✅ |
| 剪贴板 | 文本/图片历史、单击回填、右键删除、清空、去重、上限可配 | ✅ |
| 快捷键 | 全局可录制；`⌘A/C/V/X/Z`、`⌘⇧Z` 编辑快捷键 | ✅ |
| 设置 | 目录选择、快捷键录制、Zen、登录自启 | ✅ |
| 工程 | SwiftPM 构建脚本、README、截图、GitHub 仓库 | ✅ |

### 规划中 / 暂不实现

| 项目 | 说明 |
|---|---|
| 富文本 WYSIWYG 即时渲染 | 当前为纯文本 + 只读预览，保持轻量 |
| 云同步 / 账号 | 明确定位本地自用，靠 `.md` 文件自行用 iCloud/Git 同步 |
| App Store 上架 | 自用分发，不签名公证 |

## 截图

**笔记**（左侧笔记列表 + 右侧 Markdown 编辑区，标题可直接点击修改）

![笔记面板](Screenshots/01-notes.jpg)

**剪贴板历史**（文本 / 图片条目，单击回填、右键删除）

![剪贴板历史](Screenshots/02-clipboard.jpg)

**设置**（笔记目录、快捷键录制、Zen、登录自启、历史上限）

![设置](Screenshots/03-settings.jpg)

## 构建

环境：macOS 13+，Swift 6 / SwiftPM（Command Line Tools 即可，无需完整 Xcode）。

```bash
./Scripts/build-app.sh
```

脚本会以 release 构建并产出 `FloatRecord.app`（含 `LSUIElement` 配置，无 Dock 图标）。

> 若直接运行 `swift build`，需加 `--disable-sandbox`（本机 Command Line Tools 下 SwiftPM manifest 的沙箱会被系统拒绝）。

零第三方依赖：全局快捷键用自写的 Carbon `RegisterEventHotKey` 包装，网络无关。

## 使用

1. 从 Finder 打开 `FloatRecord.app`，菜单栏出现便签图标，无 Dock 图标。
2. 按 `⌘⇧B` 或点菜单栏图标唤起面板；再按一次或按 `Esc` 隐藏。
3. 笔记默认存于 `~/Documents/FloatRecord/`，可在设置里改目录。
4. 剪贴板历史与图片存于 `~/Library/Application Support/FloatRecord/`。

## 项目结构

```
Sources/FloatRecord/
  FloatRecordApp.swift       入口（纯 AppKit 生命周期）
  AppDelegate.swift          组装生命周期、菜单栏、面板、快捷键、隐藏菜单
  Core/                      FloatingPanel、HotkeyManager、状态栏、防抖、文件工具
  Managers/                  NoteManager、ClipboardManager、SettingsStore
  Models/                    Note、ClipboardItem、SettingsKeys
  Views/                     面板、笔记/历史列表、编辑器、预览、设置
Scripts/build-app.sh         构建 .app bundle
```
