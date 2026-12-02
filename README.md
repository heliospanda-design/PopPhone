# PopPhone — Zune-Style macOS Remapper for Native Union POP Phone

<p align="center">
  <strong>Turn the retro Native Union POP Phone (USB-C) physical handset button into a customizable AI & media controller on macOS.</strong><br/>
  <em>将 Native Union POP Phone 复古电话听筒上的实体接听键，改造为可自定义单击 / 双击 / 长按的 macOS 轻量效率与 AI 语音控制器。</em>
</p>

<p align="center">
  <img src="Resources/preview.png" width="49%" alt="PopPhone Zune Dark Theme" />
  <img src="Resources/preview-light.png" width="49%" alt="PopPhone Zune Light Theme" />
</p>

---

## 🔒 Strict Zero-Voice Privacy Guarantee / 隐私与零语音存储承诺

**PopPhone is strictly a pure hardware HID button-to-shortcut/app configuration utility.**
- **Zero Microphone Access**: Links **no** audio, microphone, or speech frameworks (`CoreAudio`, `AVFoundation`, `AudioToolbox`, `Speech` are completely absent), and requests **no** microphone permissions.
- **Zero Voice / Chat Storage**: Never touches, records, transcribes, reads, or stores any voice streams, clipboard data, or conversation content.
- **100% Offline**: Makes zero network requests. Only your button mapping choices, theme (`dark` / `light`), and timing numbers are stored locally in `~/.config/pop-phone/config.json` **when you click Save Settings**.

---

## ✨ Features / 核心特性

- **Per-Device HID Remapping (设备级精准重映射，不干扰键盘)**  
  Targets **only** the Native Union POP Phone (`VendorID: 0x2D1D`, `ProductID: 0x000F`) via macOS native `hidutil`, leaving your MacBook built-in keyboard and external keyboards completely untouched.
- **Three Distinct ChatGPT Voice Modes + Full Action Suite (细分三种 ChatGPT 交互与丰富动作)**  
  - **ChatGPT — Dictate in Current Chat (`⌘⇧D` 当前对话语音输入)**: Transcribes speech directly into the composer of your currently open chat.
  - **ChatGPT — Voice Chat in Current Chat (`⌃⇧V` 在当前对话唤起语音聊天)**: Starts or hangs up live two-way Realtime Voice inside your active conversation thread.
  - **ChatGPT — Start New Voice Chat (`⌘N + ⌃⇧V` 唤起新的语音聊天)**: Opens a fresh conversation and immediately starts live Voice Chat.
  - **ChatGPT — Notch Overlay Voice (`⌥V` 顶部刘海悬浮语音)**
  - **Typeless Hands-Free Dictation & Ask Anything**, **Doubao (豆包)**, **Claude Desktop**, **Apple Siri**
  - **Media Controls** (default out-of-the-box: `Play/Pause`, `Next Track`, `Apple Siri`), **Launch Any macOS `.app`**, **Custom Shortcut Recorder**, and **URL / Apple Shortcuts**.
- **Explicit Save & Revert Workflow (显式「保存设置」确认机制)**  
  Freely adjust and test draft mappings using each row's **`TEST ▶`** button without overwriting your active configuration until you click **Save Settings / 保存设置** (or click **Revert / 还原** to discard edits).
- **Dual Microsoft Zune Themes: Obsidian Dark & Ceramic Light (深色 / 浅色双 Zune 主题)**  
  Compact non-fullscreen `720 × 520` desktop player deck inspired by both the Matte Black and Pearl White Microsoft Zune, with one-click **`☀ 浅色 / ☾ 深色`** and **`中文 / EN`** toggles.

---

## 🚀 Installation / 安装与使用

### Option 1: Download Prebuilt Universal App (推荐直接下载)
1. Download **`PopPhone-macOS-Universal.zip`** from [**Releases**](../../releases).
2. Unzip and move **`PopPhone.app`** to `/Applications` (or `~/Applications`).
3. If macOS Gatekeeper prompts on first launch, run:
   ```zsh
   xattr -cr /Applications/PopPhone.app
   open /Applications/PopPhone.app
   ```
4. For **AI Presets** or **Custom Keyboard Shortcuts**, click **Grant Accessibility / 开启辅助功能权限** once so macOS permits sending synthetic shortcuts.

### Option 2: Build from Source (源码一键编译)
Requires macOS 13.0+ and Xcode Command Line Tools (`xcode-select --install`):
```zsh
git clone https://github.com/heliospanda-design/PopPhone.git
cd PopPhone
./scripts/build.sh
open build/PopPhone.app
```

---

## 🛠 Restore Default Handset Behavior / 恢复出厂设置

Click the **`📞`** icon in the macOS Menu Bar → **Restore Default Media Keys & Quit / 恢复默认媒体键并退出**.

---

## 📄 License

MIT License.
