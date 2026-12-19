import Foundation
import IOKit.ps

public struct BatteryStatus {
    public let level: Int
    public let isCharging: Bool
    public let isACPowered: Bool
    
    public var displayText: String {
        let powerState = isCharging ? "正在充电" : (isACPowered ? "已接通电源" : "电池供电")
        return "🔋 \(level)% (\(powerState))"
    }
}

public final class BatteryManager {
    public static let shared = BatteryManager()
    
    /// 低电量保护阈值（默认 25%）
    public var lowBatteryThreshold: Int = 25
    
    /// 是否启用低电量休眠保护
    public var isLowBatteryGuardEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(isLowBatteryGuardEnabled, forKey: "isLowBatteryGuardEnabled")
        }
    }
    
    /// 当检测到低电量且未接通电源时的回调
    public var onLowBatteryTriggered: ((Int) -> Void)?
    
    /// 状态变化通知回调（用于刷新 UI）
    public var onBatteryStatusChanged: ((BatteryStatus) -> Void)?
    
    private var runLoopSource: CFRunLoopSource?
    
    private init() {
        if UserDefaults.standard.object(forKey: "isLowBatteryGuardEnabled") != nil {
            isLowBatteryGuardEnabled = UserDefaults.standard.bool(forKey: "isLowBatteryGuardEnabled")
        }
        setupPowerSourceNotification()
    }
    
    deinit {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .defaultMode)
        }
    }
    
    /// 获取当前电池状态
    public func getBatteryStatus() -> BatteryStatus {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            // 台式 Mac 或未检测到电池
            return BatteryStatus(level: 100, isCharging: false, isACPowered: true)
        }
        
        for source in sources {
            if let desc = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] {
                let current = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 100
                let max = desc[kIOPSMaxCapacityKey as String] as? Int ?? 100
                let isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
                let powerSourceState = desc[kIOPSPowerSourceStateKey as String] as? String
                let isAC = (powerSourceState == (kIOPSACPowerValue as String))
                
                let percent = max > 0 ? Int((Double(current) / Double(max)) * 100) : current
                return BatteryStatus(level: percent, isCharging: isCharging, isACPowered: isAC)
            }
        }
        
        return BatteryStatus(level: 100, isCharging: false, isACPowered: true)
    }
    
    /// 检查是否触发低电量保护
    public func checkLowBatteryGuard() -> Bool {
        guard isLowBatteryGuardEnabled else { return false }
        let status = getBatteryStatus()
        
        // 只有在非充电且使用电池供电、且电量低于阈值时触发
        if !status.isCharging && !status.isACPowered && status.level <= lowBatteryThreshold {
            onLowBatteryTriggered?(status.level)
            return true
        }
        return false
    }
    
    private func setupPowerSourceNotification() {
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        runLoopSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context = context else { return }
            let manager = Unmanaged<BatteryManager>.fromOpaque(context).takeUnretainedValue()
            let status = manager.getBatteryStatus()
            manager.onBatteryStatusChanged?(status)
            _ = manager.checkLowBatteryGuard()
        }, context)?.takeRetainedValue()
        
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }
}
