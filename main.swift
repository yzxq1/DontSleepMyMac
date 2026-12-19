import Cocoa

ApplicationIntegrity.requireValidBundle()

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // 菜单栏常驻 App，不占用 Dock 图标
app.run()
