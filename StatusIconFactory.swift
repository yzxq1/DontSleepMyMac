import Cocoa

/// 极简纯白矢量菜单栏图标工厂
public final class StatusIconFactory {
    private static let iconSize = NSSize(width: 22, height: 22)
    
    /// 创建“允许休眠 / 睡眠”图标 (💻 屏幕中央刻画极简纯白 z)
    public static func createSleepIcon() -> NSImage {
        let image = NSImage(size: iconSize)
        image.lockFocus()
        
        let strokeColor = NSColor.white
        strokeColor.setStroke()
        
        // 1. 底座 (Base)
        let basePath = NSBezierPath(roundedRect: NSRect(x: 2, y: 4, width: 18, height: 2.2), xRadius: 1.1, yRadius: 1.1)
        basePath.lineWidth = 1.3
        basePath.stroke()
        
        // 2. 屏幕外框 (Screen Lid)
        let screenRect = NSRect(x: 4, y: 6.2, width: 14, height: 10)
        let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 1.8, yRadius: 1.8)
        screenPath.lineWidth = 1.3
        screenPath.stroke()
        
        // 3. 屏幕中央刻画极简纯白 "z"
        let font = NSFont.systemFont(ofSize: 6.5, weight: .bold)
        let zAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white.withAlphaComponent(0.9)
        ]
        let str = "z" as NSString
        str.draw(at: NSPoint(x: 8.8, y: 7.6), withAttributes: zAttrs)
        
        image.unlockFocus()
        image.isTemplate = true // 支持系统明暗主题自适应
        return image
    }
    
    /// 创建“拦截休眠 / 激活中”图标 (💻 屏幕点亮，中央呈现极简咖啡杯 ☕️)
    public static func createAwakeIcon() -> NSImage {
        let image = NSImage(size: iconSize)
        image.lockFocus()
        
        let strokeColor = NSColor.white
        strokeColor.setStroke()
        
        // 1. 底座 (Base)
        let basePath = NSBezierPath(roundedRect: NSRect(x: 2, y: 4, width: 18, height: 2.2), xRadius: 1.1, yRadius: 1.1)
        basePath.lineWidth = 1.3
        basePath.stroke()
        
        // 2. 屏幕外框 (Screen Lid)
        let screenRect = NSRect(x: 4, y: 6.2, width: 14, height: 10)
        let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 1.8, yRadius: 1.8)
        screenPath.lineWidth = 1.3
        screenPath.stroke()
        
        // 3. 屏幕内胆填充亮屏（实心纯白）
        let innerRect = screenRect.insetBy(dx: 1.2, dy: 1.2)
        let innerPath = NSBezierPath(roundedRect: innerRect, xRadius: 1.0, yRadius: 1.0)
        NSColor.white.setFill()
        innerPath.fill()
        
        // 4. 中央镂空/反向呈现黑色极简咖啡杯
        if let cupImage = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: nil) {
            let cupRect = NSRect(x: 7.2, y: 8.0, width: 7.6, height: 6.2)
            if let tintedCup = tintImage(cupImage, color: NSColor.black) {
                // Template 图标只读取 alpha；透明镂空才能保留咖啡杯形状。
                tintedCup.draw(in: cupRect, from: .zero, operation: .destinationOut, fraction: 1.0)
            }
        }
        
        image.unlockFocus()
        image.isTemplate = true
        return image
    }
    
    private static func tintImage(_ image: NSImage, color: NSColor) -> NSImage? {
        guard let tinted = image.copy() as? NSImage else { return nil }
        tinted.lockFocus()
        color.set()
        let rect = NSRect(origin: .zero, size: tinted.size)
        rect.fill(using: .sourceIn)
        tinted.unlockFocus()
        tinted.isTemplate = false
        return tinted
    }
}
