import Cocoa

final class StatusWindowController: NSWindowController {
    static let shared = StatusWindowController()

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 320),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Don't Sleep My Mac (电源与防休眠守护)"
        window.center()
        window.isReleasedWhenClosed = false
        self.init(window: window)

        setupUI()
    }

    private var statusLabel: NSTextField!
    private var toggleButton: NSButton!
    private var detailTextView: NSTextView!

    private func setupUI() {
        guard let contentView = window?.contentView else { return }

        // 标题
        let titleLabel = NSTextField(labelWithString: "🛡️ Don't Sleep My Mac (全功能防休眠引擎)")
        titleLabel.font = NSFont.systemFont(ofSize: 16, weight: .bold)
        titleLabel.frame = NSRect(x: 20, y: 270, width: 380, height: 26)
        contentView.addSubview(titleLabel)

        // 状态显示
        statusLabel = NSTextField(labelWithString: "当前状态: 运行中 (合盖不休眠已开启)")
        statusLabel.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        statusLabel.textColor = .systemGreen
        statusLabel.frame = NSRect(x: 20, y: 240, width: 380, height: 20)
        contentView.addSubview(statusLabel)

        // 开关按钮
        toggleButton = NSButton(title: "点击关闭合盖防休眠", target: self, action: #selector(toggleAction))
        toggleButton.bezelStyle = .rounded
        toggleButton.frame = NSRect(x: 18, y: 200, width: 180, height: 32)
        contentView.addSubview(toggleButton)

        // 查看系统断言按钮
        let refreshButton = NSButton(title: "刷新系统电源断言", target: self, action: #selector(refreshAssertions))
        refreshButton.bezelStyle = .rounded
        refreshButton.frame = NSRect(x: 205, y: 200, width: 195, height: 32)
        contentView.addSubview(refreshButton)

        // 日志/说明面板
        let scroll = NSScrollView(frame: NSRect(x: 20, y: 20, width: 380, height: 170))
        scroll.borderType = .bezelBorder
        scroll.hasVerticalScroller = true

        detailTextView = NSTextView(frame: scroll.bounds)
        detailTextView.isEditable = false
        detailTextView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        scroll.documentView = detailTextView
        contentView.addSubview(scroll)

        updateDisplay()
        refreshAssertions()
    }

    @objc private func toggleAction() {
        if ClamshellController.shared.isEnabled {
            ClamshellController.shared.disable()
        } else {
            ClamshellController.shared.enable()
        }
        updateDisplay()
        refreshAssertions()
    }

    func updateDisplay() {
        let isEnabled = ClamshellController.shared.isEnabled
        statusLabel.stringValue = isEnabled ? "当前状态: 🛡️ 已拦截合盖休眠 (合盖绝不睡眠)" : "当前状态: 💤 默认休眠 (合盖将正常休眠)"
        statusLabel.textColor = isEnabled ? .systemGreen : .systemOrange
        toggleButton.title = isEnabled ? "点击关闭防休眠" : "点击开启合盖防休眠"
    }

    @objc func refreshAssertions() {
        let pipe = Pipe()
        let task = Process()
        task.launchPath = "/usr/bin/pmset"
        task.arguments = ["-g", "assertions"]
        task.standardOutput = pipe
        task.launch()
        task.waitUntilExit()

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        detailTextView.string = "--- 系统底层生效状态 ---\n" + output
    }
}
