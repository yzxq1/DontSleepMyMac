<div align="center">
  <img src="images/app-icon.png" width="128" height="128" alt="Don't Sleep My Mac 图标" />
  <h1>Don't Sleep My Mac</h1>
  <p>轻量的 macOS 菜单栏防休眠工具。锁屏继续工作，按需保持合盖运行，也可以设置持续时间和低电量停止条件。</p>
</div>

![Don't Sleep My Mac 功能预览](images/overview.png)

本仓库开源提供完整源码，也在这里发布安装包与版本说明。

## 下载与安装

前往 [最新版本](https://github.com/yzxq1/DontSleepMyMac/releases/latest) 下载 Apple Silicon 版 DMG，打开后将 `DontSleepMyMac.app` 拖入「应用程序」。

首次打开如被 macOS 拦截，请确认安装包来自本发布页，再到「系统设置 → 隐私与安全性」中允许打开。

## 功能

| 功能 | 说明 |
| --- | --- |
| 锁屏不休眠 | 开盖锁屏或闲置时保持系统运行，便于后台下载、编译等任务继续进行。 |
| 合盖不休眠 | 在支持的机型与系统环境下，合盖后继续运行后台任务。 |
| 硬件底层锁 | 通过系统电源设置禁用休眠，启用和恢复需要管理员权限。 |
| 定时保持唤醒 | 支持无限期、5／10／15／30 分钟，以及 1／2／5 小时。到期后停止保持唤醒。 |
| 实时状态 | 菜单顶部两行分别显示电量与供电状态、当前模式与剩余时间。 |
| 电量阈值 | 默认电量阈值为 25%，可在偏好设置中调整；电池供电达到停止条件时结束保持唤醒。 |
| 启动设置 | 可设置登录时启动，以及打开软件时是否立即开启防休眠。 |
| 状态查看 | 保留系统防休眠断言查看窗口和关于页面。 |

### 三种防休眠模式

| 模式 | 菜单选项 | 底层机制 | 适用场景 |
| :--- | :--- | :--- | :--- |
| **模式一** | **💡 锁屏不休眠** | 标准 IOKit 电源断言矩阵 (`PreventSystemSleep`) | 开盖锁屏挂机、看长视频、工位离开下载，**合盖仍允许正常休眠**。 |
| **模式二** | **🛡️ 启用合盖不休眠** | IOKit 核心私有 `kIOPMSetClamshellSleepState` (伪装开盖) | 出门赶车、合盖放包里挂机跑脚本、合盖远程 SSH，**穿透合盖传感器不睡死**。 |
| **模式三** | **🔒 强力底层锁** | 内核硬件级 `sudo pmset -a disablesleep 1` | 超长任务、超大文件传输、大模型训练，退出 App 也绝对不休眠。 |

## 使用方式

- **左键点击菜单栏图标**：开启或停止保持唤醒。
- **右键点击菜单栏图标**：打开菜单，选择模式和持续时间。
- **在一段时间内启动**：选择本次保持唤醒的时间。
- **偏好设置**：调整启动行为和电池电量阈值。

停止保持唤醒后，系统恢复原有休眠策略。合盖运行的实际效果取决于机型、macOS 版本及外接设备；运行时请保持通风。

## 界面预览

菜单栏采用简洁的笔记本图标：

![菜单栏笔记本图标](images/menubar-icon.png)

菜单包含模式选择、定时时长、电量停止条件与偏好设置：

<img src="images/menu.png" alt="Don't Sleep My Mac 菜单界面" width="360" />

顶部电量与当前模式、剩余时间分为两行显示，菜单更紧凑。

## 从源码构建

环境要求：macOS 11.0 或更高版本、Apple Silicon、Xcode Command Line Tools（提供 `swiftc`）。

```bash
git clone https://github.com/yzxq1/DontSleepMyMac.git
cd DontSleepMyMac
chmod +x build.sh
./build.sh
```

编译产物位于 `./DontSleepMyMac.app` 与 `./DontSleepMyMac-v1.2.1-macOS-arm64.dmg`。`build.sh` 会完成 Swift 编译、ad-hoc 本地签名、完整性校验与 DMG 打包。

源码结构：

| 文件 | 说明 |
| --- | --- |
| `main.swift` | 程序入口 |
| `AppDelegate.swift` | 菜单栏 App 生命周期与菜单 |
| `ClamshellController.swift` | 防休眠模式与电源断言控制 |
| `StatusWindow.swift` / `StatusIconFactory.swift` | 状态面板与菜单栏图标 |
| `BatteryManager.swift` | 电量读取与低电量保护 |
| `DurationManager.swift` | 定时保持唤醒 |
| `LaunchAtLoginManager.swift` | 登录时启动 |
| `PreferencesWindow.swift` | 偏好设置窗口 |
| `ApplicationIntegrity.swift` | 运行时完整性校验 |

## 许可

本项目采用 MIT License 开源，详见 [LICENSE](LICENSE)。
