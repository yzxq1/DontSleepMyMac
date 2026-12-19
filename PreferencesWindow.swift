import Cocoa

public final class PreferencesWindowController: NSWindowController {
    public static let shared = PreferencesWindowController()
    
    private var tabView: NSTabView!
    
    // 通用设置控件
    private var launchAtLoginCheckbox: NSButton!
    private var autoEnableCheckbox: NSButton!
    private var lowBatteryCheckbox: NSButton!
    private var batterySlider: NSSlider!
    private var batteryPercentLabel: NSTextField!
    
    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 320),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Don't Sleep My Mac 偏好设置"
        window.center()
        window.isReleasedWhenClosed = false
        self.init(window: window)
        setupUI()
    }
    
    private func setupUI() {
        guard let contentView = window?.contentView else { return }
        
        tabView = NSTabView(frame: NSRect(x: 10, y: 10, width: 460, height: 295))
        
        // Tab 1: 通用与电池设置
        let settingsTab = NSTabViewItem(identifier: "settings")
        settingsTab.label = "通用设置"
        settingsTab.view = createSettingsView()
        tabView.addTabViewItem(settingsTab)
        
        // Tab 2: 关于
        let aboutTab = NSTabViewItem(identifier: "about")
        aboutTab.label = "关于"
        aboutTab.view = createAboutView()
        tabView.addTabViewItem(aboutTab)
        
        contentView.addSubview(tabView)
    }
    
    // MARK: - 通用设置视图
    private func createSettingsView() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 440, height: 260))
        
        // 分组一：启动行为
        let generalBox = NSBox(frame: NSRect(x: 10, y: 135, width: 420, height: 115))
        generalBox.title = "启动行为"
        generalBox.titleFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
        
        launchAtLoginCheckbox = NSButton(checkboxWithTitle: "在登录时开启 (开机自启)", target: self, action: #selector(onToggleLaunchAtLogin(_:)))
        launchAtLoginCheckbox.frame = NSRect(x: 15, y: 56, width: 380, height: 22)
        launchAtLoginCheckbox.state = LaunchAtLoginManager.shared.isEnabled ? .on : .off
        generalBox.contentView?.addSubview(launchAtLoginCheckbox)
        
        let launchDesc = NSTextField(labelWithString: "在你的 Mac 开启登录时自动打开此软件")
        launchDesc.frame = NSRect(x: 35, y: 38, width: 360, height: 16)
        launchDesc.font = NSFont.systemFont(ofSize: 11)
        launchDesc.textColor = .secondaryLabelColor
        generalBox.contentView?.addSubview(launchDesc)
        
        autoEnableCheckbox = NSButton(checkboxWithTitle: "打开软件时立即开启防休眠", target: self, action: #selector(onToggleAutoEnable(_:)))
        autoEnableCheckbox.frame = NSRect(x: 15, y: 12, width: 380, height: 22)
        let isAuto = UserDefaults.standard.object(forKey: "autoEnableOnLaunch") as? Bool ?? true
        autoEnableCheckbox.state = isAuto ? .on : .off
        generalBox.contentView?.addSubview(autoEnableCheckbox)
        
        view.addSubview(generalBox)
        
        // 分组二：电池保护阈值
        let batteryBox = NSBox(frame: NSRect(x: 10, y: 10, width: 420, height: 115))
        batteryBox.title = "电池保护"
        batteryBox.titleFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
        
        lowBatteryCheckbox = NSButton(checkboxWithTitle: "在电池容量过低时停止唤醒", target: self, action: #selector(onToggleLowBattery(_:)))
        lowBatteryCheckbox.frame = NSRect(x: 15, y: 60, width: 300, height: 22)
        lowBatteryCheckbox.state = BatteryManager.shared.isLowBatteryGuardEnabled ? .on : .off
        batteryBox.contentView?.addSubview(lowBatteryCheckbox)
        
        // 滑块设置阈值 (10% ~ 50%)
        batterySlider = NSSlider(value: Double(BatteryManager.shared.lowBatteryThreshold), minValue: 10, maxValue: 50, target: self, action: #selector(onSliderChanged(_:)))
        batterySlider.frame = NSRect(x: 15, y: 30, width: 320, height: 22)
        batterySlider.numberOfTickMarks = 9 // 10, 15, 20, 25, 30, 35, 40, 45, 50
        batterySlider.allowsTickMarkValuesOnly = true
        batteryBox.contentView?.addSubview(batterySlider)
        
        batteryPercentLabel = NSTextField(labelWithString: "\(BatteryManager.shared.lowBatteryThreshold)%")
        batteryPercentLabel.frame = NSRect(x: 345, y: 32, width: 50, height: 20)
        batteryPercentLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold)
        batteryPercentLabel.textColor = .systemOrange
        batteryBox.contentView?.addSubview(batteryPercentLabel)
        
        let batteryDesc = NSTextField(labelWithString: "当使用电池供电且低于此阈值时，自动恢复休眠以防耗尽电量。")
        batteryDesc.frame = NSRect(x: 15, y: 8, width: 390, height: 16)
        batteryDesc.font = NSFont.systemFont(ofSize: 11)
        batteryDesc.textColor = .secondaryLabelColor
        batteryBox.contentView?.addSubview(batteryDesc)
        
        view.addSubview(batteryBox)
        return view
    }
    
    // MARK: - 关于信息视图
    private func createAboutView() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 440, height: 260))
        
        // 1. 图标展示 (居中显示高反差纯白矢量图标)
        let iconImageView = NSImageView(frame: NSRect(x: 195, y: 175, width: 50, height: 50))
        iconImageView.image = StatusIconFactory.createAwakeIcon()
        view.addSubview(iconImageView)
        
        // 2. 软件名称与版本
        let titleLabel = NSTextField(labelWithString: "Don't Sleep My Mac")
        titleLabel.frame = NSRect(x: 20, y: 140, width: 400, height: 24)
        titleLabel.alignment = .center
        titleLabel.font = NSFont.systemFont(ofSize: 17, weight: .bold)
        view.addSubview(titleLabel)
        
        let versionLabel = NSTextField(labelWithString: "版本 1.2.0 (Apple Silicon arm64)")
        versionLabel.frame = NSRect(x: 20, y: 120, width: 400, height: 18)
        versionLabel.alignment = .center
        versionLabel.font = NSFont.systemFont(ofSize: 12)
        versionLabel.textColor = .secondaryLabelColor
        view.addSubview(versionLabel)
        
        // 3. 特性说明卡片
        let infoBox = NSBox(frame: NSRect(x: 20, y: 45, width: 400, height: 70))
        infoBox.titlePosition = .noTitle
        
        let desc = """
        • 融合 KeepingYouAwake 优雅交互与多档时长倒计时
        • 具备穿透合盖硬件传感器的黑科技守护 (合盖黑屏全速运行)
        • 内置低电量自动安全熔断，防止电池在背包中耗尽
        """
        let descLabel = NSTextField(labelWithString: desc)
        descLabel.frame = NSRect(x: 12, y: 8, width: 376, height: 50)
        descLabel.font = NSFont.systemFont(ofSize: 11)
        descLabel.textColor = .labelColor
        infoBox.contentView?.addSubview(descLabel)
        view.addSubview(infoBox)
        
        // 4. GitHub 链接按钮
        let repoButton = NSButton(title: "访问官方下载页面", target: self, action: #selector(openRepo))
        repoButton.frame = NSRect(x: 145, y: 12, width: 150, height: 26)
        repoButton.bezelStyle = .rounded
        view.addSubview(repoButton)
        
        return view
    }
    
    @objc private func onToggleLaunchAtLogin(_ sender: NSButton) {
        LaunchAtLoginManager.shared.isEnabled = (sender.state == .on)
    }
    
    @objc private func onToggleAutoEnable(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: "autoEnableOnLaunch")
    }
    
    @objc private func onToggleLowBattery(_ sender: NSButton) {
        BatteryManager.shared.isLowBatteryGuardEnabled = (sender.state == .on)
        batterySlider.isEnabled = (sender.state == .on)
        ClamshellController.shared.onStateChanged?()
    }
    
    @objc private func onSliderChanged(_ sender: NSSlider) {
        let val = Int(sender.doubleValue)
        BatteryManager.shared.lowBatteryThreshold = val
        batteryPercentLabel.stringValue = "\(val)%"
        ClamshellController.shared.onStateChanged?()
    }
    
    @objc private func openRepo() {
        if let url = URL(string: "https://github.com/yzxq1/DontSleepMyMac") {
            NSWorkspace.shared.open(url)
        }
    }
    
    public override func showWindow(_ sender: Any?) {
        launchAtLoginCheckbox.state = LaunchAtLoginManager.shared.isEnabled ? .on : .off
        lowBatteryCheckbox.state = BatteryManager.shared.isLowBatteryGuardEnabled ? .on : .off
        batterySlider.doubleValue = Double(BatteryManager.shared.lowBatteryThreshold)
        batterySlider.isEnabled = BatteryManager.shared.isLowBatteryGuardEnabled
        batteryPercentLabel.stringValue = "\(BatteryManager.shared.lowBatteryThreshold)%"
        
        super.showWindow(sender)
        NSApp.activate(ignoringOtherApps: true)
    }
}
