<div align="center">

<img src="Resources/logo.png" width="128" height="128" alt="PopPhone Logo" />

<h1>pop phone</h1>

<p>
  <strong>Microsoft Zune-Styled Hardware Button Remapper for Native Union POP Phone (USB-C)</strong><br/>
  <em>将 Native Union POP Phone 复古电话听筒的实体按键，改造为可自由定制单击 / 双击 / 长按的 AI 语音与媒体效率控制器</em>
</p>

<p>
  <img src="https://img.shields.io/badge/macOS-13.0%2B%20Universal-EC008C?style=flat-square" alt="macOS 13+ Universal"/>
  <img src="https://img.shields.io/badge/Protocol-MCP%20Ready-F26522?style=flat-square" alt="MCP Ready"/>
  <img src="https://img.shields.io/badge/UI-Microsoft%20Zune%20Dark%20%26%20Light-1B1B1F?style=flat-square" alt="Zune Dark & Light"/>
  <img src="https://img.shields.io/badge/Privacy-Zero%20Mic%20%7C%20Zero%20Voice%20Storage-111113?style=flat-square" alt="Zero Voice Storage"/>
  <img src="https://img.shields.io/badge/License-Non--Commercial%20Only-E31C79?style=flat-square" alt="Non-Commercial Only"/>
</p>

<p>
  <a href="https://github.com/heliospanda-design/PopPhone/releases/latest"><strong>⬇️ Download Latest Release / 下载最新版本</strong></a>
  &nbsp;·&nbsp;
  <a href="#-ui-gallery--界面预览">UI Gallery / 界面预览</a>
  &nbsp;·&nbsp;
  <a href="#-mcp-agent-integration--mcp-协议接入">MCP Protocol / MCP 接入</a>
  &nbsp;·&nbsp;
  <a href="#-platform-support--平台支持矩阵">Platform Matrix / 多平台支持</a>
  &nbsp;·&nbsp;
  <a href="#-license--版权与不可商用声明">Non-Commercial License / 不可商用声明</a>
</p>

</div>

---

## 🎨 UI Gallery / 界面预览

Inspired by the iconic **Microsoft Zune HD / Zune Desktop** industrial language — compact non-fullscreen (`720 × 520`) player deck, sharp geometric cards, Zune Magenta-to-Orange (`#EC008C → #F26522`) twist spine, one-click **Obsidian Dark / Ceramic Light** theme switching, and explicit **Save / Revert** confirmation.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="Resources/preview.png" alt="PopPhone Obsidian Dark Theme" /><br/>
      <sub><strong>Obsidian Dark Theme（深色主题 · 按键映射）</strong></sub>
    </td>
    <td align="center" width="50%">
      <img src="Resources/preview-light.png" alt="PopPhone Ceramic Light Theme" /><br/>
      <sub><strong>Ceramic Light Theme（浅色主题 · 按键映射）</strong></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="Resources/preview-presets.png" alt="PopPhone Quick Presets" /><br/>
      <sub><strong>Quick Presets（一键预设方案 · 含 ChatGPT 三件套）</strong></sub>
    </td>
    <td align="center" width="50%">
      <img src="Resources/preview-privacy.png" alt="PopPhone Settings and Privacy" /><br/>
      <sub><strong>Timing & Privacy（灵敏度参数与零语音隐私声明）</strong></sub>
    </td>
  </tr>
</table>

---

## ⚠️ Platform Support & Testing Disclaimer / 平台支持矩阵与试用声明

> **重要测试声明 / Important Testing Notice**：  
> 本项目**仅在当前版本 macOS（macOS 27.0.1 / Apple Silicon）上完成真机实测与完整验证**。  
> **Windows、Linux 以及移动端（iOS / iPadOS 与 Android）版本均为实验性试用版本（Experimental Preview）**，尚未在对应系统真机上进行完整回归测试，欢迎社区测试并提交 Issue / PR！

| Platform / 平台 | Status / 测试状态 | Directory / 目录 | Technical Approach / 核心技术 |
| :--- | :--- | :--- | :--- |
| **macOS** (Apple Silicon & Intel) | ✅ **Verified / 已真机实测** | [`Sources/`](Sources/) | Native Swift + SwiftUI + `hidutil` + Carbon HotKey |
| **Windows 10 / 11** | 🧪 **Experimental / 试用版本** | [`platforms/windows/`](platforms/windows/) | .NET 8 WPF + Win32 Raw Input HID (`2D1D:000F`) |
| **Linux** (Ubuntu / Fedora / Arch) | 🧪 **Experimental / 试用版本** | [`platforms/linux/`](platforms/linux/) | Python 3 + `evdev` HID grab + `udev` rule + Zune UI |
| **iOS / iPadOS (Apple Mobile)** | 🧪 **Experimental / 试用版本** | [`platforms/ios/`](platforms/ios/) | SwiftUI + `MPRemoteCommandCenter` + Apple Shortcuts |
| **Android** | 🧪 **Experimental / 试用版本** | [`platforms/android/`](platforms/android/) | Kotlin + `KEYCODE_HEADSETHOOK` / Media Button |

---

## ✨ Core Features / 核心功能

- **Per-Device HID Isolation (设备级精准隔离，不干扰键盘)**  
  Remaps **only** the Native Union POP Phone (`VID 0x2D1D : PID 0x000F`) at the USB HID layer. Your MacBook built-in keyboard and external keyboards remain 100% untouched.
- **Two-Column Agent & Feature Picker (主页面「Agent 应用」与「功能」双选项解耦)**  
  Choose any target in Column 1 (**ChatGPT**, **Typeless**, **Chatterfly**, **Claude**, **Doubao / 豆包**, **Gemini**, **Kimi**, **Antigravity**, **Cursor**, **Apple Siri**, **Media Control**, **Custom `.app`**, or **System Shortcut / URL**), then pick that Agent's dedicated action in Column 2 (e.g., **Chatterfly** auto-synced global voice dictation / AI voice command / translation, ChatGPT's current-chat dictation `⌘⇧D`, new voice chat `⌃⇧V`, notch voice `⌥V`, Cursor `⌘I` / `⌘L`, Claude `⌘N`, etc.).
- **Native Chatterfly Voice IME Support ([chatterfly.com](https://chatterfly.com/))**  
  Automatically reads your local Chatterfly `UserPreferences.plist` (`YBSpeechShortcut_voice` / `YBSpeechShortcut_voiceCommand` / `YBSpeechShortcut_translate`) and mirrors your exact configured hotkey (including Left/Right modifiers & tap type, falling back to `Fn` default) — no duplicate hotkey setup needed!
- **Built-in In-App Auto-Updater (内置自动检查更新与一键升级)**  
  Automatically checks GitHub Releases for newer versions (can be toggled off anytime in Settings) and lets you download, install, and relaunch in one click right inside `PopPhone` or the Menu Bar — no need to manually revisit GitHub.
- **Built-in MCP Server (`mcp/popphone_mcp.py`)**  
  Let Claude Desktop, Cursor, Antigravity, Codex/ChatGPT, or any MCP-compatible Agent read and update your POP Phone mappings via natural language with instant hot-reload in `PopPhone.app`.

### 📌 Known Limitation / 已知限制说明（ChatGPT 当前会话语音聊天）
> **为什么暂不支持「在 ChatGPT 当前本地/工作区会话里直接唤起实时语音聊天（不弹桌面宠物浮窗）」？**  
> 新版 macOS `ChatGPT.app` (`com.openai.codex`) 仅给**当前对话输入框的语音输入（转文字）**暴露了原生快捷键 `⌘⇧D`（`composer.toggleDictation`），而**未给本地工作区会话内的实时语音按钮（`composer_button_existing_thread`）暴露任何快捷键或 Deep Link**；在本地会话中按下 `⌃⇧V` 会触发 `ChatGPT.app` 内部的 `fallback` 兜底逻辑，强制拉起 `global-overlay`（桌面宠物/新建语音浮窗）。同时 Electron WebView 内部按钮树随版本动态变化，无法稳定通过外部辅助功能模拟点击。因此本版本暂移除该不稳定选项，保留 100% 稳定可用的 **`当前对话语音输入 (⌘⇧D)`**、**`唤起新的语音聊天 (⌃⇧V)`** 与 **`顶部刘海悬浮语音 (⌥V)`**。  
> *(Note: On current macOS `ChatGPT.app`, `⌃⇧V` falls back to the pet/global overlay in local workspace threads because OpenAI does not expose a shortcut or deep link for `composer_button_existing_thread`. Use `Dictate in Current Chat (⌘⇧D)` for reliable in-thread voice input, or `Start New Voice Chat (⌃⇧V)` / `Notch Voice (⌥V)` for live voice chat.)*

---

## 🔌 MCP Agent Integration / MCP 协议接入

`PopPhone` ships with a zero-dependency **Model Context Protocol (MCP)** server ([`mcp/popphone_mcp.py`](mcp/popphone_mcp.py), pure Python 3 stdlib, `stdio` JSON-RPC 2.0). Add it to **Claude Desktop**, **Cursor**, **Antigravity**, or **Codex/ChatGPT**:

```json
{
  "mcpServers": {
    "popphone": {
      "command": "python3",
      "args": ["/path/to/PopPhone/mcp/popphone_mcp.py"]
    }
  }
}
```

Available MCP tools: **`popphone_quick_configure`** (one-sentence natural-language & batch setup!), `popphone_get_config`, `popphone_list_targets_and_actions`, `popphone_set_gesture`, `popphone_apply_preset`, `popphone_set_preferences`, `popphone_trigger_test`. See [`mcp/README.md`](mcp/README.md) for details.
- **Explicit Save & Revert (显式「保存设置」确认机制)**  
  All edits stay in draft mode so you can preview each row with **`TEST ▶`** before committing with **保存设置 / SAVE SETTINGS** (or click **还原 / REVERT** to cancel).
- **Out-of-the-Box Music Defaults (开箱即用默认配置)**  
  New installs default to **Single: Play/Pause**, **Double: Next Track**, **Long: Apple Siri** — ready for any POP Phone owner on day one.

---

## 🔒 Strict Zero-Voice Privacy Guarantee / 零语音隐私承诺

**PopPhone is strictly a pure hardware HID button-mapping utility:**
- **Zero Microphone Access**: Links **no** audio, microphone, or speech frameworks (`CoreAudio`, `AVFoundation`, `AudioToolbox`, `Speech`, `RECORD_AUDIO` are completely absent) and requests **no** microphone permissions.
- **Zero Voice / Text Storage**: Never touches, records, transcribes, reads, or stores any voice audio, clipboard content, or chat messages.
- **Zero Tracking / Transparent Networking**: Makes zero telemetry or analytics calls. Only checks the public GitHub Releases API when the optional **Auto-Check Updates** toggle is enabled (can be disabled for 100% offline use). Local config stores only button mapping enums, theme (`dark`/`light`), language (`zh`/`en`), and ms thresholds.

---

## 🚀 Quick Start (macOS) / 快速安装

### Option 1: Prebuilt Universal App (推荐直接下载)
1. Download **`PopPhone-macOS-Universal.zip`** from [**Releases**](https://github.com/heliospanda-design/PopPhone/releases/latest), unzip, and drag `PopPhone.app` to `/Applications`.
2. If macOS Gatekeeper prompts on first launch:
   ```zsh
   xattr -cr /Applications/PopPhone.app
   open /Applications/PopPhone.app
   ```
3. When using **AI Presets** or **Custom Keyboard Shortcuts**, grant **Accessibility / 辅助功能** permission once so `PopPhone` can send keyboard shortcuts to target apps.

### Option 2: Build from Source (源码一键编译)
```zsh
git clone https://github.com/heliospanda-design/PopPhone.git
cd PopPhone
./scripts/build.sh
open build/PopPhone.app
```

---

## 🚫 License / 版权与不可商用声明

> **本项目采用 [PopPhone Non-Commercial Source-Available License](LICENSE)（不可商用许可协议）。**  
> **仅限个人学习、研究与非商业用途免费使用与分享，严禁任何形式的商业用途**（包括但不限于商业售卖、付费分发、捆绑硬件/软件商品销售或提供收费服务）。
>
> *This project is licensed strictly for **personal, educational, and non-commercial use only**. Any commercial use, paid distribution, or commercial bundling is strictly prohibited without prior written consent from the author. See [LICENSE](LICENSE) for full terms.*
