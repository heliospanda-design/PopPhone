# PopPhone — Zune-Style macOS Remapper for Native Union POP Phone

<p align="center">
  <strong>Turn the retro Native Union POP Phone (USB-C) physical handset button into a customizable AI & media controller on macOS.</strong><br/>
  <em>将 Native Union POP Phone 复古电话听筒上的实体接听键，改造为可自定义单击 / 双击 / 长按的 macOS 轻量效率与 AI 语音控制器。</em>
</p>

<p align="center">
  <img src="Resources/preview.png" width="690" alt="PopPhone Zune Deck UI Preview" />
</p>

---

## ✨ Features / 核心特性

- **Per-Device HID Remapping (Zero Keyboard Interference / 独立设备级驱动重映射)**  
  Targets **only** the Native Union POP Phone (`VendorID: 0x2D1D`, `ProductID: 0x000F`) via macOS native `hidutil`, leaving your MacBook built-in keyboard and external Bluetooth/USB keyboards completely untouched.
- **Independent Single / Double / Long Press Actions (单击 · 双击 · 长按独立定义)**  
  - **Default out-of-the-box**: Classic music playback (`Play/Pause`, `Next Track`, `Apple Siri`) — works immediately as a smarter audio controller.
  - **Launch Any macOS App**: Pick any `.app` from Finder (`/Applications`) for single, double, or long press.
  - **Built-in AI Voice Presets**:
    - **ChatGPT Voice Mode** (`⌃⇧V` main window voice call toggle or `⌥V` floating Notch Voice)
    - **Typeless Hands-Free Dictation** (smart CoreAudio microphone state sync — press to start hands-free dictation, press again to finish & insert text)
    - **Doubao (豆包)**, **Claude Desktop**, **Apple Siri / Apple Intelligence**
  - **Custom Shortcut Recorder**: Record any keyboard shortcut (`⌥Space`, `⌘⇧K`, etc.) directly in the UI.
  - **URL Schemes & Apple Shortcuts**: Trigger `shortcuts://run-shortcut?name=...`, `raycast://...`, or any custom deep link.
- **Microsoft Zune Aesthetic, Compact Non-Fullscreen Deck (微软 Zune 风格紧凑桌面面板)**  
  Inspired by the iconic Microsoft Zune HD / Zune Desktop design language: matte obsidian canvas, Zune Magenta-to-Orange (`#EC008C → #F26522`) twist spine, oversized editorial typography, crisp horizontal pivots, and non-fullscreen `690 × 495` player-deck window.
- **Ultra-Lightweight Native Swift Binary (~300 KB code, Universal `arm64` + `x86_64`)**  
  No Electron, no Karabiner driver extensions required, automatic USB hotplug detection, and quiet Menu Bar (`📞`) residency when you close the window.
- **Bilingual UI (`中文` / `EN`)** switchable in one click.

---

## 🔬 How the Hardware Works / 硬件底层原理

Unlike older 3.5mm analog POP Phone handsets, the **Native Union POP Phone (USB-C)** exposes a composite USB device (`0x2D1D:0x000F`):
- **Interfaces 0–2**: Standard USB Audio Class (handset speaker + microphone)
- **Interface 3**: Independent **USB HID Consumer Control (`UsagePage 0x0C, Usage 0x01`)**

Its HID Report Descriptor emits `0x0C / 0xCD` (`Play/Pause`) on press and `0x0C / 0xCF` (`Voice Command`) on firmware hold. `PopPhone` remaps only this device's Consumer usages to unused function keys (`F18` / `F19`) at the `IOHIDEventService` layer and intercepts them via Carbon `RegisterEventHotKey` — **requiring zero "Input Monitoring" keylogger permissions**!

---

## 🚀 Installation / 安装与使用

### Option 1: Download Prebuilt App (推荐直接下载)
1. Download **`PopPhone-macOS-Universal.zip`** from [**Releases**](../../releases).
2. Unzip and move **`PopPhone.app`** to `/Applications` (or `~/Applications`).
3. If macOS Gatekeeper prompts on first launch (unsigned indie build), run:
   ```zsh
   xattr -cr /Applications/PopPhone.app
   open /Applications/PopPhone.app
   ```
4. When using **AI Presets** or **Custom Keyboard Shortcuts**, click the orange **Grant Accessibility / 开启辅助功能权限** badge in the top-right corner once so macOS allows `PopPhone` to send synthetic shortcuts. *(Media controls, App launching, Siri, and URL schemes work even without Accessibility permission!)*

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

Click the **`📞`** icon in the macOS Menu Bar → **Restore Default Media Keys & Quit / 恢复默认媒体键并退出** (or unplug & replug the USB handset after quitting `PopPhone`).

---

## 📄 License

MIT License.
