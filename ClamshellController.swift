import Foundation
import IOKit
import IOKit.pwr_mgt

@_silgen_name("IOPMFindPowerManagement")
func IOPMFindPowerManagement(_ masterPort: mach_port_t) -> io_connect_t

public enum KeeperMode: String, CaseIterable {
    case lockScreen = "lockScreen"  // 模式一：锁屏不休眠 (开盖防休眠，合盖允许睡眠)
    case clamshell  = "clamshell"   // 模式二：合盖不休眠 (UU 同款轻量伪装，合盖黑屏运行)
    case pmset      = "pmset"       // 模式三：强力底层锁 (内核级 pmset 硬件锁)
    
    public var title: String {
        switch self {
        case .lockScreen: return "💡 锁屏不休眠 (开盖防休眠)"
        case .clamshell:  return "🛡️ 启用合盖不休眠 (合盖黑屏全速运行)"
        case .pmset:      return "🔒 强力底层锁 (pmset 硬件防休眠)..."
        }
    }
    
    public var shortTitle: String {
        switch self {
        case .lockScreen: return "锁屏不休眠"
        case .clamshell:  return "合盖不休眠"
        case .pmset:      return "强力底层锁"
        }
    }
}

public final class ClamshellController {
    public static let shared = ClamshellController()

    private var activityToken: NSObjectProtocol?
    private var systemSleepAssertionID: IOPMAssertionID = 0
    private var idleSleepAssertionID: IOPMAssertionID = 0
    private var userActiveAssertionID: IOPMAssertionID = 0

    private(set) var isEnabled: Bool = false
    
    /// 当前选中的模式
    public var currentMode: KeeperMode = .clamshell {
        didSet {
            UserDefaults.standard.set(currentMode.rawValue, forKey: "clamshellKeeperMode")
        }
    }
    
    /// 状态变化通知回调（用于刷新 UI）
    public var onStateChanged: (() -> Void)?

    private init() {
        if let savedRaw = UserDefaults.standard.string(forKey: "clamshellKeeperMode"),
           let saved = KeeperMode(rawValue: savedRaw) {
            currentMode = saved
        }
        
        setupManagerHooks()
    }

    /// 关联定时器与电池守护器
    private func setupManagerHooks() {
        // 定时器倒计时结束自动停止
        DurationManager.shared.onDurationExpired = { [weak self] in
            guard let self = self, self.isEnabled else { return }
            self.disable()
            self.sendNotification(title: "Don't Sleep My Mac 定时已结束", message: "设定的防休眠时长已到期，系统已恢复默认休眠策略。")
        }
        
        // 倒计时每秒跳动通知 UI 刷新
        DurationManager.shared.onTick = { [weak self] _ in
            self?.onStateChanged?()
        }
        
        // 电源变化刷新 UI
        BatteryManager.shared.onBatteryStatusChanged = { [weak self] _ in
            self?.onStateChanged?()
        }
        
        // 低电量熔断保护（低于 25% 且使用电池）
        BatteryManager.shared.onLowBatteryTriggered = { [weak self] level in
            guard let self = self, self.isEnabled else { return }
            self.disable()
            self.sendNotification(
                title: "⚠️ Don't Sleep My Mac 低电量保护",
                message: "当前电池电量已降至 \(level)%，已自动停止防休眠，确保电池安全！"
            )
        }
    }

    /// 启用防休眠
    @discardableResult
    public func enable(mode: KeeperMode? = nil, duration: ActivationDuration? = nil) -> Bool {
        if let mode = mode {
            self.currentMode = mode
        }
        
        // 如果已经是开启状态，先刷新断言
        if isEnabled {
            disable(notify: false)
        }

        // 检查低电量保护
        if BatteryManager.shared.checkLowBatteryGuard() {
            sendNotification(title: "无法激活防休眠", message: "当前电池电量过低 (<=25%)，且未连接电源。")
            return false
        }

        // 1. Foundation 层 ProcessInfo Activity
        activityToken = ProcessInfo.processInfo.beginActivity(
            options: [.idleSystemSleepDisabled, .suddenTerminationDisabled],
            reason: "Don't Sleep My Mac: Prevent sleep"
        )

        // 2. IOKit 电源断言
        var sysID: IOPMAssertionID = 0
        let kr1 = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Don't Sleep My Mac: Prevent System Sleep" as CFString,
            &sysID
        )
        if kr1 == kIOReturnSuccess { systemSleepAssertionID = sysID }

        var idleID: IOPMAssertionID = 0
        let kr2 = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Don't Sleep My Mac: Prevent Idle System Sleep" as CFString,
            &idleID
        )
        if kr2 == kIOReturnSuccess { idleSleepAssertionID = idleID }

        var actID: IOPMAssertionID = 0
        let kr3 = IOPMAssertionCreateWithName(
            kIOPMAssertionTypeNoIdleSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Don't Sleep My Mac: No Idle Sleep" as CFString,
            &actID
        )
        if kr3 == kIOReturnSuccess { userActiveAssertionID = actID }

        // 3. 模式特有底层操作
        switch currentMode {
        case .lockScreen:
            // 模式一：锁屏不休眠（开盖防休眠，合盖允许睡眠，不伪装开盖）
            setClamshellSleepState(prevent: false)
            
        case .clamshell:
            // 模式二：合盖不休眠（伪装开盖 selector 12）
            setClamshellSleepState(prevent: true)
            
        case .pmset:
            // 模式三：强力底层锁 (内核级 pmset)
            setClamshellSleepState(prevent: true)
            Self.toggleSystemDisableSleep(disable: true) { _ in }
        }

        isEnabled = true
        
        // 启动时长倒计时
        DurationManager.shared.start(duration: duration)
        
        onStateChanged?()
        return true
    }

    /// 禁用防休眠（恢复系统默认休眠）
    public func disable(notify: Bool = true) {
        guard isEnabled else { return }

        // 1. 恢复 IOKit selector 12
        setClamshellSleepState(prevent: false)

        // 2. 释放 ProcessInfo Activity
        if let token = activityToken {
            ProcessInfo.processInfo.endActivity(token)
            activityToken = nil
        }

        // 3. 释放电源断言
        if systemSleepAssertionID != 0 {
            IOPMAssertionRelease(systemSleepAssertionID)
            systemSleepAssertionID = 0
        }
        if idleSleepAssertionID != 0 {
            IOPMAssertionRelease(idleSleepAssertionID)
            idleSleepAssertionID = 0
        }
        if userActiveAssertionID != 0 {
            IOPMAssertionRelease(userActiveAssertionID)
            userActiveAssertionID = 0
        }

        // 4. 若之前是 pmset 模式，尝试恢复
        if currentMode == .pmset {
            Self.toggleSystemDisableSleep(disable: false) { _ in }
        }

        // 停止倒计时
        DurationManager.shared.stop()

        isEnabled = false
        
        if notify {
            onStateChanged?()
        }
    }

    /// 一键反转当前开关
    public func toggle() {
        if isEnabled {
            disable()
        } else {
            enable()
        }
    }

    /// 调用 IOPMrootDomain selector 12 (kIOPMSetClamshellSleepState)
    private func setClamshellSleepState(prevent: Bool) {
        let connect = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
        if connect != 0 {
            var input: UInt64 = prevent ? 1 : 0
            _ = IOConnectCallScalarMethod(connect, 12, &input, 1, nil, nil)
            IOServiceClose(connect)
        }
    }

    /// 辅助：通过管理员权限切换底层 pmset disablesleep 开关
    public static func toggleSystemDisableSleep(disable: Bool, completion: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let val = disable ? "1" : "0"
            let script = "do shell script \"pmset -a disablesleep \(val)\" with administrator privileges"
            var error: NSDictionary?
            if let appleScript = NSAppleScript(source: script) {
                appleScript.executeAndReturnError(&error)
                DispatchQueue.main.async {
                    completion(error == nil)
                }
            } else {
                DispatchQueue.main.async {
                    completion(false)
                }
            }
        }
    }
    
    /// 发送系统级横幅通知
    private func sendNotification(title: String, message: String) {
        let escapedTitle = title.replacingOccurrences(of: "\"", with: "\\\"")
        let escapedMsg = message.replacingOccurrences(of: "\"", with: "\\\"")
        let script = "display notification \"\(escapedMsg)\" with title \"\(escapedTitle)\""
        if let appleScript = NSAppleScript(source: script) {
            var error: NSDictionary?
            appleScript.executeAndReturnError(&error)
        }
    }
}
