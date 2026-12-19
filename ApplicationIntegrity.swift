import Cocoa
import Security

/// 本地完整性检查。可检测签名后被改动的文件，不能阻止攻击者修改并重新签名。
enum ApplicationIntegrity {
    static func validate(bundleURL: URL = Bundle.main.bundleURL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(bundleURL as CFURL, [], &code) == errSecSuccess,
              let code = code else { return false }
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures)
        return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
    }

    static func requireValidBundle() {
        let valid = validate()
        if CommandLine.arguments.contains("--verify-integrity") {
            print(valid ? "integrity: valid" : "integrity: invalid")
            exit(valid ? 0 : 1)
        }
        guard valid else {
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = "应用文件校验失败"
            alert.informativeText = "应用文件可能已被修改或损坏，请从官方发布页重新下载安装。"
            alert.addButton(withTitle: "退出")
            alert.runModal()
            exit(1)
        }
    }
}
