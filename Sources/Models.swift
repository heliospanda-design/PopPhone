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

// MARK: - Action Categories

enum ActionCategory: String, Codable, CaseIterable, Identifiable {
    case media = "media"
    case launchApp = "launch_app"
    case aiPreset = "ai_preset"
    case shortcut = "shortcut"
    case openURL = "open_url"
    case disabled = "disabled"

    var id: String { rawValue }

    func localizedTitle(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.media, .zh):      return "音乐与媒体控制"
        case (.media, .en):      return "Media Control"
        case (.launchApp, .zh):  return "唤起指定程序"
        case (.launchApp, .en):  return "Launch App"
        case (.aiPreset, .zh):   return "AI 快捷预设"
        case (.aiPreset, .en):   return "AI Quick Preset"
        case (.shortcut, .zh):   return "模拟键盘快捷键"
        case (.shortcut, .en):   return "Keyboard Shortcut"
        case (.openURL, .zh):    return "打开链接 / 快捷指令"
        case (.openURL, .en):    return "URL / Apple Shortcut"
        case (.disabled, .zh):   return "不执行操作"
        case (.disabled, .en):   return "Disabled"
        }
    }
}

enum MediaActionKind: String, Codable, CaseIterable, Identifiable {
    case playPause = "play_pause"
    case nextTrack = "next_track"
    case prevTrack = "prev_track"
    case mute = "mute"

    var id: String { rawValue }

    func localizedTitle(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.playPause, .zh): return "播放 / 暂停 (Play / Pause)"
        case (.playPause, .en): return "Play / Pause"
        case (.nextTrack, .zh): return "下一首 (Next Track)"
        case (.nextTrack, .en): return "Next Track"
        case (.prevTrack, .zh): return "上一首 (Previous Track)"
        case (.prevTrack, .en): return "Previous Track"
        case (.mute, .zh):      return "系统静音 (Mute)"
        case (.mute, .en):      return "System Mute"
        }
    }

    var nxKeyType: Int32 {
        switch self {
        case .playPause: return 16 // NX_KEYTYPE_PLAY
        case .nextTrack: return 17 // NX_KEYTYPE_NEXT
        case .prevTrack: return 18 // NX_KEYTYPE_PREVIOUS
        case .mute:      return 7  // NX_KEYTYPE_MUTE
        }
    }
}

enum AIPresetKind: String, Codable, CaseIterable, Identifiable {
    // Three distinct ChatGPT actions requested by user:
    case chatgptDictationCurrent = "chatgpt_dictation_current" // 1. 当前对话的语音输入 (⌘⇧D)
    case chatgptVoiceCurrent     = "chatgpt_voice_current"     // 2. 在当前对话唤起语音聊天 (⌃⇧V)
    case chatgptVoiceNew         = "chatgpt_voice_new"         // 3. 唤起新的语音聊天 (⌘N -> ⌃⇧V)
    case chatgptVoiceNotch       = "chatgpt_voice_notch"       // 刘海悬浮窗语音 (⌥V)
    case typelessDictation       = "typeless_dictation"        // Typeless 免提语音听写
    case typelessAsk             = "typeless_ask"              // Typeless Ask Anything
    case doubaoVoice             = "doubao_voice"              // 豆包快捷唤醒
    case claudeQuick             = "claude_quick"              // Claude 唤起
    case appleSiri               = "apple_siri"                // Apple Siri

    var id: String { rawValue }

    // Backward-compatible decoding for v1.0.0 "chatgpt_voice_window"
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "chatgpt_voice_window" {
            self = .chatgptVoiceCurrent
        } else if let valid = AIPresetKind(rawValue: raw) {
            self = valid
        } else {
            self = .chatgptVoiceCurrent
        }
    }

    func localizedTitle(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.chatgptDictationCurrent, .zh): return "ChatGPT：当前对话语音输入 (⌘⇧D)"
        case (.chatgptDictationCurrent, .en): return "ChatGPT: Dictate in Current Chat (⌘⇧D)"
        case (.chatgptVoiceCurrent, .zh):     return "ChatGPT：在当前对话唤起语音聊天 (⌃⇧V)"
        case (.chatgptVoiceCurrent, .en):     return "ChatGPT: Voice Chat in Current Chat (⌃⇧V)"
        case (.chatgptVoiceNew, .zh):         return "ChatGPT：唤起新的语音聊天 (⌘N + ⌃⇧V)"
        case (.chatgptVoiceNew, .en):         return "ChatGPT: Start New Voice Chat (⌘N + ⌃⇧V)"
        case (.chatgptVoiceNotch, .zh):       return "ChatGPT：顶部刘海悬浮语音 (⌥V)"
        case (.chatgptVoiceNotch, .en):       return "ChatGPT: Notch Overlay Voice (⌥V)"
        case (.typelessDictation, .zh):       return "Typeless：免提语音输入 (开始/完成)"
        case (.typelessDictation, .en):       return "Typeless: Hands-Free Dictation"
        case (.typelessAsk, .zh):             return "Typeless：随便问 (Ask Anything)"
        case (.typelessAsk, .en):             return "Typeless: Ask Anything"
        case (.doubaoVoice, .zh):             return "豆包桌面端唤醒 (⌥Space)"
        case (.doubaoVoice, .en):             return "Doubao Desktop Quick Bar (⌥Space)"
        case (.claudeQuick, .zh):             return "Claude 桌面端唤起"
        case (.claudeQuick, .en):             return "Claude Desktop Launch"
        case (.appleSiri, .zh):               return "Apple Siri / Apple Intelligence"
        case (.appleSiri, .en):               return "Apple Siri / Apple Intelligence"
        }
    }
}

struct RecordedShortcut: Codable, Equatable {
    var keyCode: UInt16 = 0x31
    var modifierFlagsRaw: UInt64 = CGEventFlags.maskAlternate.rawValue
    var displayString: String = "⌥Space"
}

struct ButtonActionBinding: Codable, Equatable {
    var category: ActionCategory = .media
    var mediaKind: MediaActionKind = .playPause
    var aiPreset: AIPresetKind = .chatgptVoiceCurrent
    var appPath: String = "/System/Applications/Music.app"
    var appName: String = "Music"
    var toggleHideIfFrontmost: Bool = false
    var shortcut: RecordedShortcut = RecordedShortcut()
    var urlString: String = "shortcuts://run-shortcut?name="

    func summaryText(_ lang: UILanguage) -> String {
        switch category {
        case .media:
            return mediaKind.localizedTitle(lang)
        case .launchApp:
            let prefix = lang == .zh ? "唤起应用：" : "App: "
            return prefix + (appName.isEmpty ? URL(fileURLWithPath: appPath).deletingPathExtension().lastPathComponent : appName)
        case .aiPreset:
            return aiPreset.localizedTitle(lang)
        case .shortcut:
            let prefix = lang == .zh ? "快捷键：" : "Shortcut: "
            return prefix + shortcut.displayString
        case .openURL:
            return urlString.isEmpty ? "URL" : urlString
        case .disabled:
            return lang == .zh ? "已关闭" : "Disabled"
        }
    }
}

// MARK: - Functional Mapping Settings (Explicitly Saved via Save Button)

struct MappingSettings: Codable, Equatable {
    var vendorID: Int = 0x2D1D     // 11549 (Native Union)
    var productID: Int = 0x000F    // 15 (POP Phone USB)
    var doubleClickMs: Int = 300
    var longPressMs: Int = 480
    var launchAtLogin: Bool = true
    var startMinimized: Bool = false

    // Out-of-the-box default: classic music playback + Siri
    var singlePress: ButtonActionBinding = ButtonActionBinding(
        category: .media,
        mediaKind: .playPause
    )
    var doublePress: ButtonActionBinding = ButtonActionBinding(
        category: .media,
        mediaKind: .nextTrack
    )
    var longPress: ButtonActionBinding = ButtonActionBinding(
        category: .aiPreset,
        aiPreset: .appleSiri
    )
}

// MARK: - Persisted File Wrapper (Only Key Mappings & UI Preferences, NEVER Audio/Text)

struct PersistedAppState: Codable, Equatable {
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
