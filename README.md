# ADB 快捷输入 (macOS Desktop App)

基于原 `adb_tool` 工具打造的原生 macOS SwiftUI 桌面客户端，用于向已连接的 Android 设备快速输入文本并自动发送回车。

## 核心功能

- **实时设备管理**：后台自动轮询 `adb devices -l`（默认 2 秒），展示设备型号、序列号、连接方式（USB / Wi-Fi / 模拟器）与在线状态，刷新时保持当前选中设备；支持一键连接/断开无线 ADB (`ip:port`)。
- **快捷文本输入 + 自动回车**：输入文字按回车即可执行 `adb -s <id> shell input text` 并自动发送 `keyevent 66`（回车键），内置 Shell 特殊字符与空格转义，支持多设备广播模式。
- **实用增强**：
  - 常用快捷按键（回车、退格、返回、主页、切换任务、息屏）
  - 一键发送 Mac 剪贴板内容（`⌘⇧V`）
  - 最近发送历史与常用文本收藏（点击一键重发）
  - 窗口置顶（`⌘T`），方便对照手机或模拟器操作
  - 自动发现本机 `adb`（支持 `~/Library/Android/sdk/platform-tools/adb`、Homebrew 及自定义路径）

## 运行与打包

需要 macOS 13.0+ 与 Xcode / Swift 5.9+。

```bash
# 运行单元测试
swift test

# 开发运行
swift run

# 编译并打包为 macOS .app 应用（输出至 build/ADBToolApp.app）
chmod +x scripts/build_app.sh
./scripts/build_app.sh
open build/ADBToolApp.app
```

## 快捷键

| 快捷键 | 功能 |
| --- | --- |
| `Return` | 发送当前输入框文本 |
| `⌘R` | 手动刷新设备列表 |
| `⌘L` | 聚焦文本输入框 |
| `⌘⇧V` | 直接发送剪贴板内容 |
| `⌘T` | 切换窗口置顶 |
| `⌘⇧Return` | 切换「发送后自动回车」 |
