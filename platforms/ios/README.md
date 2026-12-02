# PopPhone for iOS / iPadOS (Apple Mobile — Experimental Preview / 试用版本)

> **⚠️ 测试声明 / Disclaimer**: 本项目仅在当前版本 macOS 上完成了真机实测。iOS / iPadOS 版本为**实验性试用版本**，尚未在实体 iPhone / iPad 上进行完整真机回归测试。

## 📱 关于 iOS 系统限制与两种用法

由于 iOS / iPadOS 沙盒机制，第三方 App 无法在后台全局拦截 USB-C 线控的 `Play/Pause` 按键，因此提供两种方案：

1. **PopPhone iOS App（本目录 SwiftUI 源码）**：
   - 使用 Xcode 新建 iOS App 工程（iOS 16+），导入 `PopPhoneiOS/PopPhoneiOSApp.swift`。
   - 保持 Zune 风格深/浅双主题与显式「保存设置」按钮，支持通过 `MPRemoteCommandCenter` 响应 USB-C 话筒的单击 / 双击 / 三击并跳转 `chatgpt://` 或 Apple 快捷指令。
2. **配合 iPhone 15/16/17 原生快捷指令（Apple Shortcuts）**：
   - **长按 Native Union POP Phone 按键**：iOS 原生会直接触发 **Siri**（USB HID `0x0C / 0xCF` Voice Command）。
   - 在 iOS「快捷指令」App 中创建名为「ChatGPT 语音」的指令（动作：`Start Voice Conversation with ChatGPT`），即可通过 POP Phone 配合 Siri 或 PopPhone iOS 面板一键拉起 ChatGPT 语音对话。

## 🔒 Privacy / 隐私保证
无麦克风权限（不包含 `NSMicrophoneUsageDescription`），不采集或存储任何语音与文本内容。
