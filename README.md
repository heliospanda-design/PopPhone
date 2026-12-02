# PopPhone — Zune-Style Remapper for Native Union POP Phone

<p align="center">
  <strong>Turn the retro Native Union POP Phone (USB-C) physical handset button into a customizable AI & media controller.</strong><br/>
  <em>将 Native Union POP Phone 复古电话听筒上的实体接听键，改造为可自定义单击 / 双击 / 长按的轻量效率与 AI 语音控制器。</em>
</p>

<p align="center">
  <img src="Resources/preview.png" width="49%" alt="PopPhone Zune Dark Theme" />
  <img src="Resources/preview-light.png" width="49%" alt="PopPhone Zune Light Theme" />
</p>

---

## ⚠️ Platform Support & Testing Disclaimer / 系统兼容性与试用声明

> **重要声明 / Important Notice**：  
> 本项目**仅在当前版本 macOS（macOS 27.0.1 / Apple Silicon）上完成真机实测与完整验证**。  
> **Windows、Linux 以及移动端（iOS / iPadOS 与 Android）版本均为实验性试用版本（Experimental Preview）**，尚未在对应系统真机上进行完整回归测试，欢迎持有同款设备的开发者试用、反馈或提交 PR！

| Platform / 平台 | Status / 状态 | Location / 目录 | Tech Stack / 实现方式 |
| :--- | :--- | :--- | :--- |
| **macOS** (Apple Silicon & Intel) | ✅ **Verified / 已真机实测** | [`Sources/`](Sources/) | Native Swift + SwiftUI + `hidutil` + Carbon HotKey |
| **Windows 10 / 11** | 🧪 **Experimental / 试用版本** | [`platforms/windows/`](platforms/windows/) | .NET 8 WPF + Win32 Raw Input HID (`2D1D:000F`) |
| **Linux** (Ubuntu / Fedora / Arch) | 🧪 **Experimental / 试用版本** | [`platforms/linux/`](platforms/linux/) | Python 3 + `evdev` HID grab + `udev` rule + Zune UI |
| **iOS / iPadOS (Apple Mobile)** | 🧪 **Experimental / 试用版本** | [`platforms/ios/`](platforms/ios/) | SwiftUI + `MPRemoteCommandCenter` + Apple Shortcuts |
| **Android** | 🧪 **Experimental / 试用版本** | [`platforms/android/`](platforms/android/) | Kotlin + `KEYCODE_HEADSETHOOK` / Media Button |

---

## 🔒 Strict Zero-Voice Privacy Guarantee / 隐私与零语音存储承诺

**PopPhone is strictly a pure hardware HID button-to-shortcut/app configuration utility across all platforms.**
- **Zero Microphone Access**: Links **no** audio, microphone, or speech frameworks (`CoreAudio`, `AVFoundation`, `AudioToolbox`, `Speech`, `RECORD_AUDIO` are completely absent), and requests **no** microphone permissions.
- **Zero Voice / Chat Storage**: Never touches, records, transcribes, reads, or stores any voice streams, clipboard data, or conversation content.
- **100% Offline**: Makes zero network requests. Only your button mapping choices, theme (`dark` / `light`), and timing numbers are stored locally **when you explicitly click Save Settings**.

---

## ✨ Features / 核心特性

- **Per-Device HID Remapping (设备级精准重映射，不干扰键盘)**  
  Targets **only** the Native Union POP Phone (`VendorID: 0x2D1D`, `ProductID: 0x000F`), leaving your built-in and external keyboards completely untouched.
- **Three Distinct ChatGPT Voice Modes + Full Action Suite (细分三种 ChatGPT 交互与丰富动作)**  
  - **ChatGPT — Dictate in Current Chat (`⌘⇧D` 当前对话语音输入)**: Transcribes speech directly into the composer of your currently open chat.
  - **ChatGPT — Voice Chat in Current Chat (`⌃⇧V` 在当前对话唤起语音聊天)**: Starts or hangs up live two-way Realtime Voice inside your active conversation thread.
  - **ChatGPT — Start New Voice Chat (`⌘N + ⌃⇧V` 唤起新的语音聊天)**: Opens a fresh conversation and immediately starts live Voice Chat.
  - **ChatGPT — Notch Overlay Voice (`⌥V` 顶部刘海悬浮语音)**
  - **Typeless Hands-Free Dictation & Ask Anything**, **Doubao (豆包)**, **Claude Desktop**, **Apple Siri**
  - **Media Controls** (default out-of-the-box: `Play/Pause`, `Next Track`, `Apple Siri`), **Launch Any App**, **Custom Shortcut Recorder**, and **URL / Apple Shortcuts**.
- **Explicit Save & Revert Workflow (显式「保存设置」确认机制)**  
  Preview draft mappings with **`TEST ▶`** before clicking **Save Settings / 保存设置** (or **Revert / 还原** to discard edits).
- **Dual Microsoft Zune Themes: Obsidian Dark & Ceramic Light (深色 / 浅色双 Zune 主题)**  
  Compact non-fullscreen `720 × 520` desktop deck with one-click **`☀ 浅色 / ☾ 深色`** and **`中文 / EN`** toggles.

---

## 🚀 Installation / 安装与使用

### macOS (Verified / 已实测)
1. Download **`PopPhone-macOS-Universal.zip`** from [**Releases**](../../releases), unzip, and move `PopPhone.app` to `/Applications`.
2. If macOS Gatekeeper prompts on first launch:
   ```zsh
   xattr -cr /Applications/PopPhone.app
   open /Applications/PopPhone.app
   ```
3. Or build from source (macOS 13.0+ & Xcode Command Line Tools):
   ```zsh
   git clone https://github.com/heliospanda-design/PopPhone.git
   cd PopPhone
   ./scripts/build.sh
   open build/PopPhone.app
   ```

### Windows / Linux / iOS / Android (Experimental Preview / 试用版本)
- **Windows**: See [`platforms/windows/README.md`](platforms/windows/README.md) (or download the CI build from GitHub Actions).
- **Linux**: See [`platforms/linux/README.md`](platforms/linux/README.md).
- **iOS / iPadOS**: See [`platforms/ios/README.md`](platforms/ios/README.md).
- **Android**: See [`platforms/android/README.md`](platforms/android/README.md).

---

## 📄 License

MIT License.
