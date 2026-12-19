import Foundation
import ServiceManagement

public final class LaunchAtLoginManager {
    public static let shared = LaunchAtLoginManager()
    
    private let launchAgentIdentifier = "com.yuzhi.DontSleepMyMac.launcher"
    
    private var launchAgentPlistURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/LaunchAgents/\(launchAgentIdentifier).plist")
    }
    
    public var isEnabled: Bool {
        get {
            if #available(macOS 13.0, *) {
                return SMAppService.mainApp.status == .enabled
            } else {
                return FileManager.default.fileExists(atPath: launchAgentPlistURL.path)
            }
        }
        set {
            setLaunchAtLogin(enabled: newValue)
        }
    }
    
    private init() {}
    
    public func setLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    if SMAppService.mainApp.status != .enabled {
                        try SMAppService.mainApp.register()
                    }
                } else {
                    if SMAppService.mainApp.status == .enabled {
                        try SMAppService.mainApp.unregister()
                    }
                }
            } catch {
                // 如果系统 SMAppService 出错，回退到 LaunchAgent plist
                setupFallbackLaunchAgent(enabled: enabled)
            }
        } else {
            setupFallbackLaunchAgent(enabled: enabled)
        }
    }
    
    private func setupFallbackLaunchAgent(enabled: Bool) {
        let fileManager = FileManager.default
        let url = launchAgentPlistURL
        
        if enabled {
            let appPath = Bundle.main.bundlePath
            let plistContent: [String: Any] = [
                "Label": launchAgentIdentifier,
                "ProgramArguments": ["/usr/bin/open", "-a", appPath],
                "RunAtLoad": true
            ]
            let dir = url.deletingLastPathComponent()
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            (plistContent as NSDictionary).write(to: url, atomically: true)
        } else {
            try? fileManager.removeItem(at: url)
        }
    }
}
