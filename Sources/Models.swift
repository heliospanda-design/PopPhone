import Foundation
import AppKit
import Carbon

// MARK: - UI Language & Theme

enum UILanguage: String, Codable, CaseIterable {
    case zh = "zh"
    case en = "en"
}

enum UIThemeMode: String, Codable, CaseIterable {
    case dark = "dark"
    case light = "light"

    func localizedLabel(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.dark, .zh):  return "☾ 深色"
        case (.dark, .en):  return "☾ DARK"
        case (.light, .zh): return "☀ 浅色"
        case (.light, .en): return "☀ LIGHT"
        }
    }
}

// MARK: - Gesture Types

enum GestureKind: String, Codable, CaseIterable, Identifiable {
    case singlePress = "single"
    case doublePress = "double"
    case longPress = "long"

    var id: String { rawValue }

    func indexTag() -> String {
        switch self {
        case .singlePress: return "01"
        case .doublePress: return "02"
        case .longPress:   return "03"
        }
    }

    func zuneCode() -> String {
        switch self {
        case .singlePress: return "SINGLE PRESS"
        case .doublePress: return "DOUBLE PRESS"
        case .longPress:   return "LONG PRESS"
        }
    }

    func localizedTitle(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.singlePress, .zh): return "单击按键"
        case (.singlePress, .en): return "Single Press"
        case (.doublePress, .zh): return "双击按键"
        case (.doublePress, .en): return "Double Press"
        case (.longPress, .zh):   return "长按按键"
        case (.longPress, .en):   return "Long Press"
        }
    }
}

// MARK: - Dropdown 1: Target Agent / Application

enum TargetAgentApp: String, Codable, CaseIterable, Identifiable {
    case media       = "media"
    case chatgpt     = "chatgpt"
    case typeless    = "typeless"
    case chatterfly  = "chatterfly"
    case claude      = "claude"
    case doubao      = "doubao"
    case gemini      = "gemini"
    case kimi        = "kimi"
    case antigravity = "antigravity"
    case cursor      = "cursor"
    case siri        = "siri"
    case customApp   = "custom_app"
    case system      = "system"
    case disabled    = "disabled"

    var id: String { rawValue }

    func localizedTitle(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.media, .zh):       return "音乐与媒体"
        case (.media, .en):       return "Media Control"
        case (.chatgpt, _):       return "ChatGPT"
        case (.typeless, _):      return "Typeless"
        case (.chatterfly, .zh):  return "Chatterfly 输入法"
        case (.chatterfly, .en):  return "Chatterfly"
        case (.claude, _):        return "Claude"
        case (.doubao, .zh):      return "豆包 (Doubao)"
        case (.doubao, .en):      return "Doubao"
        case (.gemini, _):        return "Gemini"
        case (.kimi, _):          return "Kimi"
        case (.antigravity, _):   return "Antigravity"
        case (.cursor, _):        return "Cursor"
        case (.siri, _):          return "Apple Siri"
        case (.customApp, .zh):   return "自定义应用 (.app)"
        case (.customApp, .en):   return "Custom App (.app)"
        case (.system, .zh):      return "系统快捷键 / URL"
        case (.system, .en):      return "Shortcut / URL"
        case (.disabled, .zh):    return "关闭"
        case (.disabled, .en):    return "Disabled"
        }
    }

    var defaultAppPath: String? {
        switch self {
        case .chatgpt:     return "/Applications/ChatGPT.app"
        case .typeless:    return "/Applications/Typeless.app"
        case .chatterfly:  return "/Library/Input Methods/Chatterfly.app"
        case .claude:      return "/Applications/Claude.app"
        case .doubao:      return "/Applications/Doubao.app"
        case .gemini:      return "/Applications/Gemini.app"
        case .kimi:        return "/Applications/Kimi.app"
        case .antigravity: return "/Applications/Antigravity.app"
        case .cursor:      return "/Applications/Cursor.app"
        case .siri:        return "/System/Applications/Siri.app"
        default:           return nil
        }
    }

    var defaultBundleIDs: [String] {
        switch self {
        case .chatgpt:     return ["com.openai.codex", "com.openai.chat"]
        case .typeless:    return ["now.typeless.desktop"]
        case .chatterfly:  return ["com.tencent.inputmethod.chatterfly"]
        case .claude:      return ["com.anthropic.claudefordesktop"]
        case .doubao:      return ["com.bot.neotix.doubao"]
        case .gemini:      return ["com.google.GeminiMacOS"]
        case .kimi:        return ["com.moonshot.kimi", "ai.kimi.desktop"]
        case .antigravity: return ["com.google.antigravity", "com.google.Antigravity"]
        case .cursor:      return ["com.todesktop.230313mzl4w4u92"]
        default:           return []
        }
    }

    /// Valid feature actions available in Dropdown 2 for this Agent / App
    var availableActions: [TargetFeatureAction] {
        switch self {
        case .media:
            return [.mediaPlayPause, .mediaNext, .mediaPrev, .mediaMute]
        case .chatgpt:
            return [.chatgptDictationCurrent, .chatgptVoiceNew, .chatgptVoiceNotch, .launchFocus, .launchAndShortcut]
        case .typeless:
            return [.typelessDictation, .typelessAsk, .launchFocus]
        case .chatterfly:
            return [.chatterflyVoice, .chatterflyVoiceCommand, .chatterflyTranslate, .chatterflyPreferences]
        case .claude:
            return [.launchFocus, .newChat, .quickBarOptionSpace, .launchAndShortcut]
        case .doubao:
            return [.quickBarOptionSpace, .launchFocus, .newChat, .launchAndShortcut]
        case .gemini, .kimi, .antigravity:
            return [.launchFocus, .newChat, .launchAndShortcut]
        case .cursor:
            return [.launchFocus, .cursorAgentComposer, .cursorChat, .launchAndShortcut]
        case .siri:
            return [.invokeSiri]
        case .customApp:
            return [.launchFocus, .launchToggleHide, .launchAndShortcut]
        case .system:
            return [.globalShortcut, .openURL]
        case .disabled:
            return [.none]
        }
    }

    var defaultAction: TargetFeatureAction {
        availableActions.first ?? .none
    }
}

// MARK: - Dropdown 2: Feature Action for the Selected Agent / App

enum TargetFeatureAction: String, Codable, CaseIterable, Identifiable {
    // Media
    case mediaPlayPause          = "media_play_pause"
    case mediaNext               = "media_next"
    case mediaPrev               = "media_prev"
    case mediaMute               = "media_mute"

    // ChatGPT (reliable built-in shortcuts only)
    case chatgptDictationCurrent = "chatgpt_dictation_current" // ⌘⇧D
    case chatgptVoiceNew         = "chatgpt_voice_new"         // ⌃⇧V (starts new / overlay voice chat)
    case chatgptVoiceNotch       = "chatgpt_voice_notch"       // ⌥V

    // Typeless
    case typelessDictation       = "typeless_dictation"
    case typelessAsk             = "typeless_ask"

    // Chatterfly (https://chatterfly.com/)
    case chatterflyVoice         = "chatterfly_voice"
    case chatterflyVoiceCommand  = "chatterfly_voice_command"
    case chatterflyTranslate     = "chatterfly_translate"
    case chatterflyPreferences   = "chatterfly_preferences"

    // Generic Agent / App Actions
    case launchFocus             = "launch_focus"
    case launchToggleHide        = "launch_toggle_hide"
    case newChat                 = "new_chat"                  // Activate + ⌘N
    case quickBarOptionSpace     = "quick_bar_option_space"    // ⌥Space
    case cursorAgentComposer     = "cursor_agent_composer"     // Activate Cursor + ⌘I
    case cursorChat              = "cursor_chat"               // Activate Cursor + ⌘L
    case launchAndShortcut       = "launch_and_shortcut"       // Activate App + Custom Shortcut

    // Siri & System
    case invokeSiri              = "invoke_siri"
    case globalShortcut          = "global_shortcut"
    case openURL                 = "open_url"
    case none                    = "none"

    var id: String { rawValue }

    // Backward-compatible decoding if older config referenced removed "chatgpt_voice_current"
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "chatgpt_voice_current" {
            self = .chatgptDictationCurrent
        } else if let valid = TargetFeatureAction(rawValue: raw) {
            self = valid
        } else {
            self = .none
        }
    }

    func localizedTitle(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.mediaPlayPause, .zh):          return "播放 / 暂停 (Play / Pause)"
        case (.mediaPlayPause, .en):          return "Play / Pause"
        case (.mediaNext, .zh):               return "下一首 (Next Track)"
        case (.mediaNext, .en):               return "Next Track"
        case (.mediaPrev, .zh):               return "上一首 (Previous Track)"
        case (.mediaPrev, .en):               return "Previous Track"
        case (.mediaMute, .zh):               return "系统静音 (Mute)"
        case (.mediaMute, .en):               return "System Mute"

        case (.chatgptDictationCurrent, .zh): return "当前对话语音输入 (⌘⇧D)"
        case (.chatgptDictationCurrent, .en): return "Dictate in Current Chat (⌘⇧D)"
        case (.chatgptVoiceNew, .zh):         return "唤起新的语音聊天 (⌃⇧V)"
        case (.chatgptVoiceNew, .en):         return "Start New Voice Chat (⌃⇧V)"
        case (.chatgptVoiceNotch, .zh):       return "顶部刘海悬浮语音 (⌥V)"
        case (.chatgptVoiceNotch, .en):       return "Notch Overlay Voice (⌥V)"

        case (.typelessDictation, .zh):       return "免提语音听写 (开始 / 完成)"
        case (.typelessDictation, .en):       return "Hands-Free Dictation (Toggle)"
        case (.typelessAsk, .zh):             return "随便问 Ask Anything"
        case (.typelessAsk, .en):             return "Ask Anything"

        case (.chatterflyVoice, .zh):         return "全局语音输入 (自动同步快捷键)"
        case (.chatterflyVoice, .en):         return "Global Voice Dictation (Auto-Sync)"
        case (.chatterflyVoiceCommand, .zh):  return "AI 语音指令 (自动同步快捷键)"
        case (.chatterflyVoiceCommand, .en):  return "AI Voice Command (Auto-Sync)"
        case (.chatterflyTranslate, .zh):     return "语音翻译 (自动同步快捷键)"
        case (.chatterflyTranslate, .en):     return "Voice Translation (Auto-Sync)"
        case (.chatterflyPreferences, .zh):   return "打开 Chatterfly 偏好设置"
        case (.chatterflyPreferences, .en):   return "Open Chatterfly Preferences"

        case (.launchFocus, .zh):             return "打开 / 聚焦应用窗口"
        case (.launchFocus, .en):             return "Launch / Focus Window"
        case (.launchToggleHide, .zh):        return "唤起 / 再次按下隐藏"
        case (.launchToggleHide, .en):        return "Launch / Toggle Hide"
        case (.newChat, .zh):                 return "聚焦并新建对话 (⌘N)"
        case (.newChat, .en):                 return "Focus & New Chat (⌘N)"
        case (.quickBarOptionSpace, .zh):     return "全局快捷唤起 (⌥Space)"
        case (.quickBarOptionSpace, .en):     return "Quick Floating Bar (⌥Space)"
        case (.cursorAgentComposer, .zh):     return "打开 Agent 面板 (⌘I)"
        case (.cursorAgentComposer, .en):     return "Open Agent Panel (⌘I)"
        case (.cursorChat, .zh):              return "打开 AI 对话栏 (⌘L)"
        case (.cursorChat, .en):              return "Open AI Chat (⌘L)"
        case (.launchAndShortcut, .zh):       return "聚焦并发送自定义快捷键..."
        case (.launchAndShortcut, .en):       return "Focus & Send Custom Shortcut..."

        case (.invokeSiri, .zh):              return "唤醒 Siri / Apple Intelligence"
        case (.invokeSiri, .en):              return "Wake Siri / Apple Intelligence"
        case (.globalShortcut, .zh):          return "模拟全局快捷键..."
        case (.globalShortcut, .en):          return "Send Global Shortcut..."
        case (.openURL, .zh):                 return "打开 URL / Apple 快捷指令..."
        case (.openURL, .en):                 return "Open URL / Apple Shortcut..."
        case (.none, .zh):                    return "不执行操作"
        case (.none, .en):                    return "No Action"
        }
    }

    var nxKeyType: Int32? {
        switch self {
        case .mediaPlayPause: return 16
        case .mediaNext:      return 17
        case .mediaPrev:      return 18
        case .mediaMute:      return 7
        default:              return nil
        }
    }

    var needsShortcutRecorder: Bool {
        self == .globalShortcut || self == .launchAndShortcut
    }

    var needsURLField: Bool {
        self == .openURL
    }
}

struct RecordedShortcut: Codable, Equatable {
    var keyCode: UInt16 = 0x31
    var modifierFlagsRaw: UInt64 = CGEventFlags.maskAlternate.rawValue
    var displayString: String = "⌥Space"
}

struct ButtonActionBinding: Codable, Equatable {
    var target: TargetAgentApp = .media
    var action: TargetFeatureAction = .mediaPlayPause
    var customAppPath: String = "/System/Applications/Music.app"
    var customAppName: String = "Music"
    var shortcut: RecordedShortcut = RecordedShortcut()
    var urlString: String = "shortcuts://run-shortcut?name="

    func summaryText(_ lang: UILanguage) -> String {
        if target == .disabled || action == .none {
            return lang == .zh ? "已关闭" : "Disabled"
        }
        let targetName = target == .customApp
            ? (customAppName.isEmpty ? URL(fileURLWithPath: customAppPath).deletingPathExtension().lastPathComponent : customAppName)
            : target.localizedTitle(lang)
        if action.needsShortcutRecorder {
            return "\(targetName) · \(shortcut.displayString)"
        }
        if action.needsURLField {
            return urlString.isEmpty ? "URL" : urlString
        }
        return "\(targetName) · \(action.localizedTitle(lang))"
    }
}

// MARK: - Functional Mapping Settings (Explicitly Saved via Save Button or MCP)

struct MappingSettings: Codable, Equatable {
    var vendorID: Int = 0x2D1D     // 11549 (Native Union)
    var productID: Int = 0x000F    // 15 (POP Phone USB)
    var doubleClickMs: Int = 300
    var longPressMs: Int = 480
    var launchAtLogin: Bool = true
    var startMinimized: Bool = false
    var autoCheckUpdates: Bool = true

    // Out-of-the-box default: classic music playback + Siri
    var singlePress: ButtonActionBinding = ButtonActionBinding(
        target: .media,
        action: .mediaPlayPause
    )
    var doublePress: ButtonActionBinding = ButtonActionBinding(
        target: .media,
        action: .mediaNext
    )
    var longPress: ButtonActionBinding = ButtonActionBinding(
        target: .siri,
        action: .invokeSiri
    )

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        vendorID = try c.decodeIfPresent(Int.self, forKey: .vendorID) ?? 0x2D1D
        productID = try c.decodeIfPresent(Int.self, forKey: .productID) ?? 0x000F
        doubleClickMs = try c.decodeIfPresent(Int.self, forKey: .doubleClickMs) ?? 300
        longPressMs = try c.decodeIfPresent(Int.self, forKey: .longPressMs) ?? 480
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? true
        startMinimized = try c.decodeIfPresent(Bool.self, forKey: .startMinimized) ?? false
        autoCheckUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckUpdates) ?? true
        singlePress = try c.decodeIfPresent(ButtonActionBinding.self, forKey: .singlePress)
            ?? ButtonActionBinding(target: .media, action: .mediaPlayPause)
        doublePress = try c.decodeIfPresent(ButtonActionBinding.self, forKey: .doublePress)
            ?? ButtonActionBinding(target: .media, action: .mediaNext)
        longPress = try c.decodeIfPresent(ButtonActionBinding.self, forKey: .longPress)
            ?? ButtonActionBinding(target: .siri, action: .invokeSiri)
    }
}

// MARK: - Persisted File Wrapper (Only Key Mappings & UI Preferences, NEVER Audio/Text)

struct PersistedAppState: Codable, Equatable {
    var schemaVersion: Int = 2
    var language: UILanguage = .zh
    var theme: UIThemeMode = .dark
    var settings: MappingSettings = MappingSettings()
}

// MARK: - KeyCode Formatter Helper

enum KeyCodeFormatter {
    static func string(for keyCode: UInt16, flags: NSEvent.ModifierFlags) -> String {
        var out = ""
        if flags.contains(.control) { out += "⌃" }
        if flags.contains(.option)  { out += "⌥" }
        if flags.contains(.shift)   { out += "⇧" }
        if flags.contains(.command) { out += "⌘" }
        out += keyName(for: keyCode)
        return out
    }

    static func cgFlags(from nsFlags: NSEvent.ModifierFlags) -> UInt64 {
        var cg = CGEventFlags()
        if nsFlags.contains(.control) { cg.insert(.maskControl) }
        if nsFlags.contains(.option)  { cg.insert(.maskAlternate) }
        if nsFlags.contains(.shift)   { cg.insert(.maskShift) }
        if nsFlags.contains(.command) { cg.insert(.maskCommand) }
        return cg.rawValue
    }

    static func keyName(for keyCode: UInt16) -> String {
        let map: [UInt16: String] = [
            0x00: "A", 0x01: "S", 0x02: "D", 0x03: "F", 0x04: "H", 0x05: "G", 0x06: "Z", 0x07: "X",
            0x08: "C", 0x09: "V", 0x0B: "B", 0x0C: "Q", 0x0D: "W", 0x0E: "E", 0x0F: "R",
            0x10: "Y", 0x11: "T", 0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4", 0x16: "6", 0x17: "5",
            0x18: "=", 0x19: "9", 0x1A: "7", 0x1B: "-", 0x1C: "8", 0x1D: "0", 0x1E: "]", 0x1F: "O",
            0x20: "U", 0x21: "[", 0x22: "I", 0x23: "P", 0x24: "↩", 0x25: "L", 0x26: "J", 0x27: "'",
            0x28: "K", 0x29: ";", 0x2A: "\\", 0x2B: ",", 0x2C: "/", 0x2D: "N", 0x2E: "M", 0x2F: ".",
            0x30: "⇥", 0x31: "Space", 0x32: "`", 0x33: "⌫", 0x35: "Esc",
            0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4", 0x60: "F5", 0x61: "F6",
            0x62: "F7", 0x64: "F8", 0x65: "F9", 0x6D: "F10", 0x67: "F11", 0x6F: "F12",
            0x69: "F13", 0x6B: "F14", 0x71: "F15", 0x6A: "F16", 0x40: "F17",
            0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑"
        ]
        return map[keyCode] ?? String(format: "Key(0x%02X)", keyCode)
    }
}
