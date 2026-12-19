import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var contextMenu: NSMenu!
    
    // 顶部两行：电量与防休眠状态
    private var batteryMenuItem: NSMenuItem!
    private var statusMenuItem: NSMenuItem!
    
    // 二级菜单：在一段时间内启动
    private var durationMenu: NSMenu!
    private var durationParentMenuItem: NSMenuItem!
    private var durationMenuItems: [ActivationDuration: NSMenuItem] = [:]
    
    // 三种工作模式
    private var clamshellModeItem: NSMenuItem!
    private var lockScreenModeItem: NSMenuItem!
    private var pmsetModeItem: NSMenuItem!
    
    // 电池低于阈值停止唤醒开关
    private var lowBatteryGuardItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 创建菜单栏按钮
        statusItem = NSStatusBar.system.statusItem(withLength: 28)
        statusItem.autosaveName = "DontSleepMyMac.StatusItem"
        statusItem.isVisible = true
        
        if let button = statusItem.button {
            button.imagePosition = .imageOnly
            button.setAccessibilityLabel("Don't Sleep My Mac")
            button.target = self
            button.action = #selector(onStatusBarButtonClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        
        // 构建完整控制菜单
        buildContextMenu()
        
        // 绑定控制器状态变化回调
        ClamshellController.shared.onStateChanged = { [weak self] in
            DispatchQueue.main.async {
                self?.updateUI()
            }
        }
        
        // 检查启动设置：如果开启了启动自启防休眠，则自动开启
        let isAutoEnable = UserDefaults.standard.object(forKey: "autoEnableOnLaunch") as? Bool ?? true
        if isAutoEnable {
            ClamshellController.shared.enable(mode: .clamshell, duration: .hours1)
        }
        updateUI()
    }

    /// 当用户再次打开/点击应用程序时，自动弹出偏好设置窗口
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        PreferencesWindowController.shared.showWindow(nil)
        return true
    }

    // MARK: - 构建极简轻量菜单
    private func buildContextMenu() {
        contextMenu = NSMenu()
        contextMenu.autoenablesItems = false
        
        // 1. 顶部状态摘要
        batteryMenuItem = NSMenuItem(title: "🔋 读取电量中...", action: nil, keyEquivalent: "")
        batteryMenuItem.isEnabled = false
        contextMenu.addItem(batteryMenuItem)

        statusMenuItem = NSMenuItem(title: "允许休眠", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        contextMenu.addItem(statusMenuItem)
        
        contextMenu.addItem(NSMenuItem.separator())
        
        // 2. 复刻 KeepingYouAwake：在一段时间内启动 >
        durationParentMenuItem = NSMenuItem(title: "在一段时间内启动", action: nil, keyEquivalent: "")
        durationParentMenuItem.toolTip = "设置保持防休眠的时长，时间到达后自动恢复休眠"
        durationMenu = NSMenu()
        
        for duration in ActivationDuration.allCases {
            let item = NSMenuItem(title: duration.title, action: #selector(onSelectDuration(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = duration
            durationMenuItems[duration] = item
            durationMenu.addItem(item)
        }
        durationParentMenuItem.submenu = durationMenu
        contextMenu.addItem(durationParentMenuItem)
        
        contextMenu.addItem(NSMenuItem.separator())
        
        // 3. 三大防休眠模式 (简短字样 + 鼠标悬停详细 Tooltip)
        clamshellModeItem = NSMenuItem(
            title: "🛡️ 合盖不休眠",
            action: #selector(onSelectMode(_:)),
            keyEquivalent: "k"
        )
        clamshellModeItem.toolTip = "合盖黑屏全速运行"
        clamshellModeItem.target = self
        clamshellModeItem.representedObject = KeeperMode.clamshell
        contextMenu.addItem(clamshellModeItem)

        lockScreenModeItem = NSMenuItem(
            title: "💡 锁屏不休眠",
            action: #selector(onSelectMode(_:)),
            keyEquivalent: "1"
        )
        lockScreenModeItem.toolTip = "开盖防休眠"
        lockScreenModeItem.target = self
        lockScreenModeItem.representedObject = KeeperMode.lockScreen
        contextMenu.addItem(lockScreenModeItem)
        
        pmsetModeItem = NSMenuItem(
            title: "🔒 硬件底层锁...",
            action: #selector(onSelectMode(_:)),
            keyEquivalent: "3"
        )
        pmsetModeItem.toolTip = "pmset 硬件防休眠"
        pmsetModeItem.target = self
        pmsetModeItem.representedObject = KeeperMode.pmset
        contextMenu.addItem(pmsetModeItem)
        
        contextMenu.addItem(NSMenuItem.separator())
        
        // 4. 用户精准文案：电池低于 25% 时停止唤醒 (随偏好设置阈值动态显示百分比)
        lowBatteryGuardItem = NSMenuItem(
            title: "⚠️ 电池低于 25% 时停止唤醒",
            action: #selector(toggleLowBatteryGuard),
            keyEquivalent: ""
        )
        lowBatteryGuardItem.toolTip = "在电池供电时，若电量降至设定阈值以下，自动关闭防休眠恢复正常休眠"
        lowBatteryGuardItem.target = self
        contextMenu.addItem(lowBatteryGuardItem)
        
        contextMenu.addItem(NSMenuItem.separator())
        
        // 5. 偏好设置窗口 (开机自启、阈值滑块、关于)
        let prefItem = NSMenuItem(title: "偏好设置...", action: #selector(openPreferences), keyEquivalent: ",")
        prefItem.target = self
        contextMenu.addItem(prefItem)
        
        // 6. 用户保留的辅助项
        let checkAssertionsItem = NSMenuItem(title: "查看当前系统防休眠断言", action: #selector(checkAssertions), keyEquivalent: "")
        checkAssertionsItem.target = self
        contextMenu.addItem(checkAssertionsItem)
        
        let aboutItem = NSMenuItem(title: "关于 Don't Sleep My Mac", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        contextMenu.addItem(aboutItem)
        
        contextMenu.addItem(NSMenuItem.separator())
        
        // 7. 退出
        let quitItem = NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        contextMenu.addItem(quitItem)
    }

    // MARK: - 交互事件：左键一键切换，右键呼出菜单
    @objc private func onStatusBarButtonClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            statusItem.menu = contextMenu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            ClamshellController.shared.toggle()
        }
    }

    // MARK: - UI 状态刷新
    private func updateUI() {
        let isEnabled = ClamshellController.shared.isEnabled
        let mode = ClamshellController.shared.currentMode
        let battery = BatteryManager.shared.getBatteryStatus()
        let selectedDuration = DurationManager.shared.selectedDuration
        let remainingText = DurationManager.shared.getFormattedRemainingTime()
        let powerState = battery.isCharging ? "充电中" : (battery.isACPowered ? "已接电源" : "电池")
        let threshold = BatteryManager.shared.lowBatteryThreshold
        
        // 1. 菜单栏图标
        if let button = statusItem.button {
            button.image = isEnabled ? StatusIconFactory.createAwakeIcon() : StatusIconFactory.createSleepIcon()
            
            if isEnabled {
                let durationDesc = (selectedDuration == .indefinite) ? "无限期" : "剩 \(remainingText)"
                button.toolTip = "Don't Sleep My Mac: \(mode.shortTitle) (\(durationDesc)) · 左键点击关闭"
            } else {
                button.toolTip = "Don't Sleep My Mac: 允许休眠 · 左键点击激活"
            }
        }
        
        // 2. 电量单独一行，模式与剩余时间显示在下一行
        batteryMenuItem?.title = "🔋 \(battery.level)% (\(powerState))"
        if isEnabled {
            let timeStr = (selectedDuration == .indefinite) ? "无限期" : "剩 \(remainingText)"
            statusMenuItem?.title = "\(mode.shortTitle) · \(timeStr)"
        } else {
            statusMenuItem?.title = "💤 允许休眠"
        }
        
        // 3. 动态更新低电量菜单项标题 (带上当前设置的阈值)
        lowBatteryGuardItem?.title = "⚠️ 电池低于 \(threshold)% 时停止唤醒"
        lowBatteryGuardItem?.state = BatteryManager.shared.isLowBatteryGuardEnabled ? .on : .off
        
        // 4. 更新一段时间内启动勾选
        for (dur, item) in durationMenuItems {
            item.state = (dur == selectedDuration) ? .on : .off
        }
        
        // 5. 更新模式单选
        clamshellModeItem?.state = (mode == .clamshell && isEnabled) ? .on : .off
        lockScreenModeItem?.state = (mode == .lockScreen && isEnabled) ? .on : .off
        pmsetModeItem?.state = (mode == .pmset && isEnabled) ? .on : .off
    }

    // MARK: - 菜单动作
    @objc private func onSelectDuration(_ sender: NSMenuItem) {
        guard let duration = sender.representedObject as? ActivationDuration else { return }
        DurationManager.shared.selectedDuration = duration
        ClamshellController.shared.enable(duration: duration)
    }

    @objc private func onSelectMode(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? KeeperMode else { return }
        if mode == .pmset {
            let alert = NSAlert()
            alert.messageText = "启用硬件底层锁 (pmset)"
            alert.informativeText = "将从系统底层彻底禁用休眠。即使退出软件，整台 Mac 也不会休眠。"
            alert.addButton(withTitle: "开启")
            alert.addButton(withTitle: "取消")
            if alert.runModal() == .alertFirstButtonReturn {
                ClamshellController.shared.enable(mode: .pmset)
            }
        } else {
            ClamshellController.shared.enable(mode: mode)
        }
    }

    @objc private func toggleLowBatteryGuard() {
        BatteryManager.shared.isLowBatteryGuardEnabled.toggle()
        updateUI()
    }

    @objc private func openPreferences() {
        PreferencesWindowController.shared.showWindow(nil)
    }

    @objc private func checkAssertions() {
        StatusWindowController.shared.showWindow(nil)
    }

    @objc private func showAbout() {
        PreferencesWindowController.shared.showWindow(nil)
    }

    @objc private func quitApp() {
        ClamshellController.shared.disable()
        NSApplication.shared.terminate(nil)
    }
}
