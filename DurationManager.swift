import Foundation

public enum ActivationDuration: Int, CaseIterable {
    case indefinite = 0
    case minutes5   = 300
    case minutes10  = 600
    case minutes15  = 900
    case minutes30  = 1800
    case hours1     = 3600
    case hours2     = 7200
    case hours5     = 18000
    
    public var title: String {
        switch self {
        case .indefinite: return "无限期"
        case .minutes5:   return "5 分钟"
        case .minutes10:  return "10 分钟"
        case .minutes15:  return "15 分钟"
        case .minutes30:  return "30 分钟"
        case .hours1:     return "1 小时 (默认)"
        case .hours2:     return "2 小时"
        case .hours5:     return "5 小时"
        }
    }
}

public final class DurationManager {
    public static let shared = DurationManager()
    
    /// 当前选中的预设时长
    public var selectedDuration: ActivationDuration = .hours1 {
        didSet {
            UserDefaults.standard.set(selectedDuration.rawValue, forKey: "selectedActivationDuration")
        }
    }
    
    /// 激活开始时间
    private(set) var activationDate: Date?
    
    /// 预计结束时间
    private(set) var targetEndDate: Date?
    
    /// 定时器
    private var timer: Timer?
    
    /// 倒计时跳动回调 (剩余秒数)
    public var onTick: ((TimeInterval) -> Void)?
    
    /// 倒计时结束回调
    public var onDurationExpired: (() -> Void)?
    
    private init() {
        let savedRaw = UserDefaults.standard.integer(forKey: "selectedActivationDuration")
        if let saved = ActivationDuration(rawValue: savedRaw) {
            selectedDuration = saved
        }
    }
    
    /// 开始时长倒计时
    public func start(duration: ActivationDuration? = nil) {
        stop()
        
        let dur = duration ?? selectedDuration
        selectedDuration = dur
        
        guard dur != .indefinite else {
            activationDate = Date()
            targetEndDate = nil
            return
        }
        
        let now = Date()
        activationDate = now
        targetEndDate = now.addingTimeInterval(TimeInterval(dur.rawValue))
        
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let remaining = self.getRemainingTime()
            if remaining <= 0 {
                self.stop()
                self.onDurationExpired?()
            } else {
                self.onTick?(remaining)
            }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }
    
    /// 停止倒计时
    public func stop() {
        timer?.invalidate()
        timer = nil
        activationDate = nil
        targetEndDate = nil
    }
    
    /// 获取剩余秒数
    public func getRemainingTime() -> TimeInterval {
        guard let target = targetEndDate else { return 0 }
        let diff = target.timeIntervalSinceNow
        return max(0, diff)
    }
    
    /// 格式化剩余时间为可读字符串
    public func getFormattedRemainingTime() -> String {
        guard selectedDuration != .indefinite else {
            return "无限期"
        }
        
        let remaining = getRemainingTime()
        guard remaining > 0 else { return "已到期" }
        
        let totalSeconds = Int(remaining)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        
        if hours > 0 {
            return "\(hours)小时\(minutes)分"
        } else if minutes > 0 {
            return "\(minutes)分\(seconds)秒"
        } else {
            return "\(seconds)秒"
        }
    }
}
