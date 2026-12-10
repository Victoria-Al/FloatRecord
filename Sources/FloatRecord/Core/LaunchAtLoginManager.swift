import Foundation

enum LaunchAtLoginError: LocalizedError {
    case appBundleMissing
    case plistWriteFailed(String)

    var errorDescription: String? {
        switch self {
        case .appBundleMissing:
            return "找不到应用 bundle，无法设置自启"
        case .plistWriteFailed(let reason):
            return "写入 LaunchAgent 失败：\(reason)"
        }
    }
}

/// 用 LaunchAgent plist 实现登录自启。
/// 相比 SMAppService.mainApp.register()，不要求 app 位于 /Applications，适合仓库直出的自用工具。
///
/// 启用只需把 plist 写入 ~/Library/LaunchAgents/：macOS 在用户登录时会自动加载该目录下的
/// plist，RunAtLoad=true 即实现自启。不主动调 launchctl bootstrap——受管/沙盒环境里从命令行
/// 进程 bootstrap 到 GUI domain 会失败（status 5），而 plist 本身在下次登录时照样生效。
final class LaunchAtLoginManager {
    static let shared = LaunchAtLoginManager()

    private let label = "com.local.FloatRecord"

    private var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist")
    }

    private init() {}

    /// 回读真实状态：plist 存在、内容指向当前 app bundle。
    /// 不依赖 launchctl 运行时查询——那是登录时才建立的，运行中查不到属正常。
    var isEnabled: Bool {
        guard FileManager.default.fileExists(atPath: plistURL.path),
              let contents = try? String(contentsOf: plistURL, encoding: .utf8) else { return false }
        return contents.contains(Bundle.main.bundleURL.path)
    }

    func enable() throws {
        guard Bundle.main.bundleURL.path.hasSuffix(".app") else {
            throw LaunchAtLoginError.appBundleMissing
        }
        let dir = plistURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>\(label)</string>
            <key>ProgramArguments</key>
            <array>
                <string>/usr/bin/open</string>
                <string>-a</string>
                <string>\(Bundle.main.bundleURL.path)</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
        </dict>
        </plist>
        """
        do {
            try plist.write(to: plistURL, atomically: true, encoding: .utf8)
        } catch {
            throw LaunchAtLoginError.plistWriteFailed(error.localizedDescription)
        }
        // 尽力立即生效：某些环境允许 load。失败仅 NSLog，不影响 plist 写入与下次登录自启。
        let result = runLaunchCTL(["load", plistURL.path])
        if !result.output.contains("Load failed") && !result.output.contains("already loaded") {
            NSLog("FloatRecord: launchctl load 输出 \(result.output.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
    }

    func disable() throws {
        _ = runLaunchCTL(["unload", plistURL.path])
        do {
            try FileManager.default.removeItem(at: plistURL)
        } catch {
            // 文件本就不存在视为成功
            if FileManager.default.fileExists(atPath: plistURL.path) {
                throw LaunchAtLoginError.plistWriteFailed(error.localizedDescription)
            }
        }
    }

    @discardableResult
    private func runLaunchCTL(_ arguments: [String]) -> (status: Int32, output: String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        task.arguments = arguments
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            return (task.terminationStatus, String(data: data, encoding: .utf8) ?? "")
        } catch {
            return (-1, error.localizedDescription)
        }
    }
}
