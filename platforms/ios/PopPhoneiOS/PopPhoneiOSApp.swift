import SwiftUI
import MediaPlayer

// PRIVACY GUARANTEE:
// PopPhone for iOS / iPadOS (Experimental Preview) is strictly a button-to-URL/Shortcut router.
// Zero microphone permissions (NSMicrophoneUsageDescription omitted), zero audio recording,
// and zero voice/chat content storage.

enum MobileActionKind: String, Codable, CaseIterable, Identifiable {
    case chatgptVoice = "chatgpt_voice"
    case appleShortcut = "apple_shortcut"
    case customURL = "custom_url"
    case mediaDefault = "media_default"
    case disabled = "disabled"

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .chatgptVoice:  return "唤起 ChatGPT (URL / 快捷指令)"
        case .appleShortcut: return "运行 Apple 快捷指令 (Shortcuts)"
        case .customURL:     return "打开自定义 URL Scheme"
        case .mediaDefault:  return "默认音乐播放 / 暂停"
        case .disabled:      return "关闭"
        }
    }
}

struct MobileBinding: Codable, Equatable {
    var kind: MobileActionKind = .chatgptVoice
    var payload: String = "chatgpt://"
}

struct MobileSettings: Codable, Equatable {
    var singlePress: MobileBinding = MobileBinding(kind: .chatgptVoice, payload: "chatgpt://")
    var doublePress: MobileBinding = MobileBinding(kind: .appleShortcut, payload: "Ask AI")
    var tripleOrLong: MobileBinding = MobileBinding(kind: .mediaDefault, payload: "")
}

final class IOSHandsetController: ObservableObject {
    @Published var isDarkTheme: Bool = true
    @Published var saved: MobileSettings
    @Published var draft: MobileSettings
    @Published var lastEvent: String = "等待 USB-C POP Phone 按键..."
    @Published var savedFlash: Bool = false

    private let storageKey = "com.heliospanda.PopPhone.iOS.settings"

    var hasUnsavedChanges: Bool { draft != saved }

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(MobileSettings.self, from: data) {
            self.saved = decoded
            self.draft = decoded
        } else {
            let def = MobileSettings()
            self.saved = def
            self.draft = def
        }
        setupRemoteCommands()
    }

    func saveDraft() {
        saved = draft
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        savedFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.savedFlash = false
        }
    }

    func revertDraft() {
        draft = saved
    }

    private func setupRemoteCommands() {
        // iOS maps USB-C headset center button presses via MPRemoteCommandCenter:
        // 1x press -> togglePlayPauseCommand
        // 2x press -> nextTrackCommand
        // 3x press -> previousTrackCommand
        let center = MPRemoteCommandCenter.shared()
        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.trigger(self?.saved.singlePress, label: "SINGLE PRESS")
            return .success
        }
        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.trigger(self?.saved.doublePress, label: "DOUBLE PRESS")
            return .success
        }
        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.trigger(self?.saved.tripleOrLong, label: "TRIPLE / HOLD")
            return .success
        }
    }

    func trigger(_ binding: MobileBinding?, label: String) {
        guard let b = binding else { return }
        DispatchQueue.main.async {
            self.lastEvent = "⚡ \(label) → \(b.kind.displayTitle)"
            switch b.kind {
            case .disabled, .mediaDefault:
                break
            case .chatgptVoice:
                let urlStr = b.payload.isEmpty ? "chatgpt://" : b.payload
                if let url = URL(string: urlStr) { UIApplication.shared.open(url) }
            case .appleShortcut:
                let encoded = b.payload.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                if let url = URL(string: "shortcuts://run-shortcut?name=\(encoded)") {
                    UIApplication.shared.open(url)
                }
            case .customURL:
                if let url = URL(string: b.payload) { UIApplication.shared.open(url) }
            }
        }
    }
}

struct ZuneMobileView: View {
    @ObservedObject var controller: IOSHandsetController

    private var bg: Color { controller.isDarkTheme ? Color(red: 0.067, green: 0.067, blue: 0.075) : Color(red: 0.957, green: 0.953, blue: 0.965) }
    private var card: Color { controller.isDarkTheme ? Color(red: 0.106, green: 0.106, blue: 0.122) : .white }
    private var fg: Color { controller.isDarkTheme ? .white : Color(red: 0.08, green: 0.08, blue: 0.10) }
    private var magenta: Color { Color(red: 0.925, green: 0.0, blue: 0.549) }
    private var orange: Color { Color(red: 0.949, green: 0.396, blue: 0.133) }

    var body: some View {
        ZStack(alignment: .leading) {
            bg.ignoresSafeArea()
            Rectangle()
                .fill(LinearGradient(colors: [magenta, orange], startPoint: .top, endPoint: .bottom))
                .frame(width: 4)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("pop phone")
                            .font(.system(size: 34, weight: .ultraLight))
                            .foregroundColor(fg)
                        Text("iOS EXPERIMENTAL PREVIEW // USB-C")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(magenta)
                    }
                    Spacer()
                    Button(controller.isDarkTheme ? "☀ 浅色" : "☾ 深色") {
                        controller.isDarkTheme.toggle()
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(magenta)
                }

                ScrollView {
                    VStack(spacing: 12) {
                        gestureCard("01 // SINGLE", title: "单击按键", binding: $controller.draft.singlePress)
                        gestureCard("02 // DOUBLE", title: "双击按键", binding: $controller.draft.doublePress)
                        gestureCard("03 // TRIPLE / HOLD", title: "三击 / 长按", binding: $controller.draft.tripleOrLong)

                        Text("⚠ 仅在当前版本 macOS 实测，iOS 端为实验性试用版本。受 iOS 沙盒机制限制，需前台配合 Apple 快捷指令使用。\n🔒 纯按键映射工具，无麦克风权限，绝不存储任何语音内容。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                HStack {
                    Text(controller.savedFlash ? "✓ 设置已保存" : controller.lastEvent)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    if controller.hasUnsavedChanges {
                        Button("还原") { controller.revertDraft() }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                    }
                    Button("保存设置") { controller.saveDraft() }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(LinearGradient(colors: [magenta, orange], startPoint: .leading, endPoint: .trailing))
                }
            }
            .padding(.leading, 20)
            .padding(.trailing, 16)
            .padding(.vertical, 12)
        }
        .preferredColorScheme(controller.isDarkTheme ? .dark : .light)
    }

    private func gestureCard(_ code: String, title: String, binding: Binding<MobileBinding>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(code).font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(magenta)
            Text(title).font(.headline).foregroundColor(fg)
            Picker("动作", selection: binding.kind) {
                ForEach(MobileActionKind.allCases) { k in
                    Text(k.displayTitle).tag(k)
                }
            }
            .pickerStyle(.menu)
            TextField("快捷指令名称或 URL (如 chatgpt://)", text: binding.payload)
                .textFieldStyle(.roundedBorder)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(card)
    }
}

@main
struct PopPhoneiOSApp: App {
    @StateObject private var controller = IOSHandsetController()
    var body: some Scene {
        WindowGroup {
            ZuneMobileView(controller: controller)
        }
    }
}
