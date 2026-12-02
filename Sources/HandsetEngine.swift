import Cocoa
import Carbon
import CoreAudio
import IOKit.hid
import ApplicationServices
import Combine

// MARK: - Carbon HotKey C Callback

private weak var globalEngineInstance: HandsetEngine?

private func popPhoneCarbonHotKeyCallback(
    nextHandler: EventHandlerCallRef?,
    event: EventRef?,
    userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event = event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return status }
    let kind = GetEventKind(event)
    DispatchQueue.main.async {
        globalEngineInstance?.handleCarbonHotKey(id: hotKeyID.id, kind: kind)
    }
    return noErr
}

// MARK: - Handset Engine

final class HandsetEngine: ObservableObject {
    @Published var config: PopPhoneConfig {
        didSet {
            if config != oldValue {
                saveConfig()
                if config.vendorID != oldValue.vendorID || config.productID != oldValue.productID {
                    restartHIDMonitor()
                    applyHidutilRemap()
                }
                if config.launchAtLogin != oldValue.launchAtLogin {
                    syncLaunchAgent(enabled: config.launchAtLogin)
                }
                onStateChanged?()
            }
        }
    }

    @Published var isHandsetConnected: Bool = false
    @Published var detectedProductName: String = "Native Union POP Phone"
    @Published var isAccessibilityGranted: Bool = false
    @Published var activePulseGesture: GestureKind? = nil
    @Published var logs: [HandsetLogEntry] = []
    @Published var selectedTabRaw: String = "controls"
    @Published var recordingGesture: GestureKind? = nil
    @Published var openDropdownID: String? = nil

    private var keyRecordMonitor: Any?

    var onStateChanged: (() -> Void)?

    private let kVK_F18_Code: UInt32 = 0x4F // 79
    private let kVK_F19_Code: UInt32 = 0x50 // 80

    private var hidManager: IOHIDManager?
    private var hotKeyF18Ref: EventHotKeyRef?
    private var hotKeyF19Ref: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var permissionTimer: Timer?

    // Gesture state machine
    private var clickCount: Int = 0
    private var pendingSingleWork: DispatchWorkItem?
    private var pendingLongPressWork: DispatchWorkItem?
    private var isF18Down: Bool = false
    private var longPressConsumedForCurrentHold: Bool = false
    private var lastLongPressFiredAt: Date = .distantPast

    // Smart Typeless state
    private var typelessSessionActive: Bool = false

    let configURL: URL = {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/pop-phone", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("config.json")
    }()

    private var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.heliospanda.PopPhone.plist")
    }

    init() {
        if let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode(PopPhoneConfig.self, from: data) {
            self.config = decoded
        } else {
            self.config = PopPhoneConfig()
            saveConfig()
        }
        globalEngineInstance = self
    }

    func start() {
        refreshAccessibilityStatus(prompt: false)
        registerCarbonHotKeys()
        restartHIDMonitor()
        applyHidutilRemap()

        if config.launchAtLogin {
            syncLaunchAgent(enabled: true)
        }

        // Pre-warm Typeless quietly if user mapped Typeless
        if usesTypelessInAnyBinding() {
            ensureTypelessRunningInBackground()
        }

        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let nowTrusted = self.checkAXTrusted(prompt: false)
            if nowTrusted != self.isAccessibilityGranted {
                self.isAccessibilityGranted = nowTrusted
                self.onStateChanged?()
            }
        }

        appendLog(badge: "BOOT", detail: "PopPhone engine online · HID remap F18/F19 ready")
    }

    func stopAndRestoreDefaultMediaKeys() {
        clearHidutilRemap()
    }

    // MARK: - Persistence & LaunchAgent

    private func saveConfig() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(config) {
            try? data.write(to: configURL)
        }
    }

    func syncLaunchAgent(enabled: Bool) {
        let fm = FileManager.default
        if !enabled {
            try? fm.removeItem(at: launchAgentURL)
            return
        }
        guard let execPath = Bundle.main.executablePath else { return }
        let plistDict: [String: Any] = [
            "Label": "com.heliospanda.PopPhone",
            "ProgramArguments": [execPath, "--background"],
            "RunAtLoad": true,
            "KeepAlive": ["SuccessfulExit": false],
            "ProcessType": "Interactive"
        ]
        try? fm.createDirectory(at: launchAgentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? PropertyListSerialization.data(fromPropertyList: plistDict, format: .xml, options: 0) {
            try? data.write(to: launchAgentURL)
        }
    }

    // MARK: - Presets

    func applyQuickPreset(_ presetID: String) {
        switch presetID {
        case "classic_audio":
            config.singlePress = ButtonActionBinding(category: .media, mediaKind: .playPause)
            config.doublePress = ButtonActionBinding(category: .media, mediaKind: .nextTrack)
            config.longPress   = ButtonActionBinding(category: .aiPreset, aiPreset: .appleSiri)
            appendLog(badge: "PRESET", detail: "Applied CLASSIC AUDIO preset")
        case "chatgpt_typeless":
            config.singlePress = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptVoiceWindow)
            config.doublePress = ButtonActionBinding(category: .aiPreset, aiPreset: .typelessDictation)
            config.longPress   = ButtonActionBinding(category: .media, mediaKind: .playPause)
            ensureTypelessRunningInBackground()
            appendLog(badge: "PRESET", detail: "Applied CHATGPT + TYPELESS preset")
        case "notch_ai":
            config.singlePress = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptVoiceNotch)
            config.doublePress = ButtonActionBinding(category: .aiPreset, aiPreset: .typelessDictation)
            config.longPress   = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptVoiceWindow)
            ensureTypelessRunningInBackground()
            appendLog(badge: "PRESET", detail: "Applied NOTCH AI HOTLINE preset")
        case "doubao_siri":
            config.singlePress = ButtonActionBinding(category: .aiPreset, aiPreset: .doubaoVoice)
            config.doublePress = ButtonActionBinding(category: .aiPreset, aiPreset: .appleSiri)
            config.longPress   = ButtonActionBinding(category: .media, mediaKind: .playPause)
            appendLog(badge: "PRESET", detail: "Applied DOUBAO + SIRI preset")
        default:
            break
        }
    }

    // MARK: - Accessibility

    func refreshAccessibilityStatus(prompt: Bool) {
        isAccessibilityGranted = checkAXTrusted(prompt: prompt)
    }

    func requestAccessibilityPermission() {
        _ = checkAXTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func checkAXTrusted(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let opts = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(opts)
    }

    // MARK: - USB HID Monitor & hidutil Remap

    func restartHIDMonitor() {
        if let old = hidManager {
            IOHIDManagerUnscheduleFromRunLoop(old, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            hidManager = nil
        }

        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        hidManager = manager

        let matching: [String: Any] = [
            kIOHIDVendorIDKey as String: config.vendorID,
            kIOHIDProductIDKey as String: config.productID
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let context = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, _, _, device in
            guard let ctx = ctx else { return }
            let me = Unmanaged<HandsetEngine>.fromOpaque(ctx).takeUnretainedValue()
            let prod = (IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                me.isHandsetConnected = true
                if let prod = prod, !prod.isEmpty {
                    me.detectedProductName = prod
                }
                me.appendLog(badge: "USB IN", detail: "\(me.detectedProductName) connected")
                me.onStateChanged?()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    me.applyHidutilRemap()
                }
            }
        }, context)

        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, _, _, _ in
            guard let ctx = ctx else { return }
            let me = Unmanaged<HandsetEngine>.fromOpaque(ctx).takeUnretainedValue()
            DispatchQueue.main.async {
                me.isHandsetConnected = false
                me.appendLog(badge: "USB OUT", detail: "Handset disconnected")
                me.onStateChanged?()
            }
        }, context)

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

        if let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, let first = devices.first {
            isHandsetConnected = true
            if let prod = (IOHIDDeviceGetProperty(first, kIOHIDProductKey as CFString) as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines), !prod.isEmpty {
                detectedProductName = prod
            }
        } else {
            isHandsetConnected = false
        }
    }

    func applyHidutilRemap() {
        // Consumer Page (0x0C):
        // - 0xCD Play/Pause    (51539607757) -> Keyboard F18 (30064771181)
        // - 0xCF Voice Command (51539607759) -> Keyboard F19 (30064771182)
        let match = "{\"VendorID\":\(config.vendorID),\"ProductID\":\(config.productID)}"
        let map = "{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":51539607757,\"HIDKeyboardModifierMappingDst\":30064771181},{\"HIDKeyboardModifierMappingSrc\":51539607759,\"HIDKeyboardModifierMappingDst\":30064771182}]}"
        runHidutil(["property", "--matching", match, "--set", map])
    }

    func clearHidutilRemap() {
        let match = "{\"VendorID\":\(config.vendorID),\"ProductID\":\(config.productID)}"
        runHidutil(["property", "--matching", match, "--set", "{\"UserKeyMapping\":[]}"])
    }

    private func runHidutil(_ args: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        p.arguments = args
        p.standardOutput = Pipe()
        p.standardError = Pipe()
        try? p.run()
        p.waitUntilExit()
    }

    // MARK: - Carbon Global HotKey Registration

    private func registerCarbonHotKeys() {
        var specs = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        InstallEventHandler(
            GetApplicationEventTarget(),
            popPhoneCarbonHotKeyCallback,
            specs.count,
            &specs,
            nil,
            &eventHandlerRef
        )

        let sig: OSType = 0x5050484E // 'PPHN'
        let id18 = EventHotKeyID(signature: sig, id: 1)
        RegisterEventHotKey(kVK_F18_Code, 0, id18, GetApplicationEventTarget(), 0, &hotKeyF18Ref)

        let id19 = EventHotKeyID(signature: sig, id: 2)
        RegisterEventHotKey(kVK_F19_Code, 0, id19, GetApplicationEventTarget(), 0, &hotKeyF19Ref)
    }

    func handleCarbonHotKey(id: UInt32, kind: UInt32) {
        if id == 1 {
            // F18: Primary POP Phone button
            if kind == UInt32(kEventHotKeyPressed) {
                onButtonDown()
            } else if kind == UInt32(kEventHotKeyReleased) {
                onButtonUp()
            }
        } else if id == 2 {
            // F19: Hardware Voice Command (emitted on long-hold by some headset firmwares)
            guard kind == UInt32(kEventHotKeyPressed) else { return }
            pendingSingleWork?.cancel()
            pendingLongPressWork?.cancel()
            clickCount = 0
            triggerLongPressDeduplicated(source: "HID 0xCF")
        }
    }

    private func onButtonDown() {
        guard !isF18Down else { return }
        isF18Down = true
        longPressConsumedForCurrentHold = false
        pendingSingleWork?.cancel()

        // Schedule hold-threshold check if Long Press is enabled
        if config.longPress.category != .disabled {
            let holdSec = Double(max(280, min(1500, config.longPressMs))) / 1000.0
            let holdWork = DispatchWorkItem { [weak self] in
                guard let self = self, self.isF18Down else { return }
                self.longPressConsumedForCurrentHold = true
                self.clickCount = 0
                self.pendingSingleWork?.cancel()
                self.triggerLongPressDeduplicated(source: "HOLD \(self.config.longPressMs)ms")
            }
            pendingLongPressWork = holdWork
            DispatchQueue.main.asyncAfter(deadline: .now() + holdSec, execute: holdWork)
        }
    }

    private func onButtonUp() {
        isF18Down = false
        pendingLongPressWork?.cancel()

        if longPressConsumedForCurrentHold {
            longPressConsumedForCurrentHold = false
            return
        }

        // Ignore release right after a hardware F19 long-press
        if Date().timeIntervalSince(lastLongPressFiredAt) < 0.45 {
            return
        }

        clickCount += 1

        // Fast path: if Double Press is disabled, fire Single Press with zero waiting!
        if config.doublePress.category == .disabled {
            clickCount = 0
            fireGesture(.singlePress)
            return
        }

        if clickCount >= 2 {
            clickCount = 0
            pendingSingleWork?.cancel()
            fireGesture(.doublePress)
            return
        }

        let waitSec = Double(max(160, min(600, config.doubleClickMs))) / 1000.0
        let singleWork = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.clickCount = 0
            self.fireGesture(.singlePress)
        }
        pendingSingleWork = singleWork
        DispatchQueue.main.asyncAfter(deadline: .now() + waitSec, execute: singleWork)
    }

    private func triggerLongPressDeduplicated(source: String) {
        let now = Date()
        guard now.timeIntervalSince(lastLongPressFiredAt) > 0.55 else { return }
        lastLongPressFiredAt = now
        fireGesture(.longPress)
    }

    // MARK: - Gesture Dispatch & Execution

    func fireGesture(_ gesture: GestureKind) {
        let binding: ButtonActionBinding
        switch gesture {
        case .singlePress: binding = config.singlePress
        case .doublePress: binding = config.doublePress
        case .longPress:   binding = config.longPress
        }

        pulseUI(for: gesture)
        appendLog(badge: gesture.zuneCode(), detail: binding.summaryText(config.language))
        executeBinding(binding)
    }

    private func pulseUI(for gesture: GestureKind) {
        activePulseGesture = gesture
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
            if self?.activePulseGesture == gesture {
                self?.activePulseGesture = nil
            }
        }
    }

    func executeBinding(_ binding: ButtonActionBinding) {
        switch binding.category {
        case .disabled:
            return
        case .media:
            postSystemMediaKey(binding.mediaKind.nxKeyType)
        case .launchApp:
            launchOrToggleApp(path: binding.appPath, toggleHide: binding.toggleHideIfFrontmost)
        case .openURL:
            if let url = URL(string: binding.urlString.trimmingCharacters(in: .whitespacesAndNewlines)) {
                NSWorkspace.shared.open(url)
            }
        case .shortcut:
            guard ensureAccessibilityOrPrompt() else { return }
            postKeyStroke(
                virtualKey: CGKeyCode(binding.shortcut.keyCode),
                flags: CGEventFlags(rawValue: binding.shortcut.modifierFlagsRaw)
            )
        case .aiPreset:
            executeAIPreset(binding.aiPreset)
        }
    }

    private func ensureAccessibilityOrPrompt() -> Bool {
        let ok = checkAXTrusted(prompt: true)
        isAccessibilityGranted = ok
        if !ok {
            appendLog(badge: "PERM", detail: "Accessibility permission required to send shortcut")
        }
        return ok
    }

    // MARK: - Built-in Actions

    private func postSystemMediaKey(_ keyType: Int32) {
        func send(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
            let data1 = Int((keyType << 16) | ((down ? 0xA : 0xB) << 8))
            guard let nsEvent = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            ) else { return }
            nsEvent.cgEvent?.post(tap: .cghidEventTap)
        }
        send(down: true)
        usleep(20_000)
        send(down: false)
    }

    private func launchOrToggleApp(path: String, toggleHide: Bool) {
        let appURL = URL(fileURLWithPath: path)
        if toggleHide,
           let bundle = Bundle(url: appURL),
           let bundleID = bundle.bundleIdentifier,
           let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first,
           running.isActive {
            running.hide()
            return
        }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: cfg, completionHandler: nil)
    }

    private func executeAIPreset(_ preset: AIPresetKind) {
        switch preset {
        case .appleSiri:
            let siriURL = URL(fileURLWithPath: "/System/Applications/Siri.app")
            NSWorkspace.shared.openApplication(at: siriURL, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)

        case .claudeQuick:
            launchOrToggleApp(path: "/Applications/Claude.app", toggleHide: false)

        case .doubaoVoice:
            guard ensureAccessibilityOrPrompt() else { return }
            let doubaoURL = URL(fileURLWithPath: "/Applications/Doubao.app")
            let isRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.bot.neotix.doubao").isEmpty
            if !isRunning && FileManager.default.fileExists(atPath: doubaoURL.path) {
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = true
                NSWorkspace.shared.openApplication(at: doubaoURL, configuration: cfg) { [weak self] _, _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        self?.postKeyStroke(virtualKey: 0x31, flags: .maskAlternate) // Option + Space
                    }
                }
            } else {
                postKeyStroke(virtualKey: 0x31, flags: .maskAlternate) // Option + Space
            }

        case .chatgptVoiceNotch:
            guard ensureAccessibilityOrPrompt() else { return }
            let appURL = URL(fileURLWithPath: "/Applications/ChatGPT.app")
            let isRunning = !findChatGPTRunningApps().isEmpty
            if !isRunning && FileManager.default.fileExists(atPath: appURL.path) {
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = false
                NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { [weak self] _, _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                        self?.postKeyStroke(virtualKey: 0x09, flags: .maskAlternate) // Option + V
                    }
                }
            } else {
                postKeyStroke(virtualKey: 0x09, flags: .maskAlternate) // Option + V
            }

        case .chatgptVoiceWindow:
            guard ensureAccessibilityOrPrompt() else { return }
            let appURL = URL(fileURLWithPath: "/Applications/ChatGPT.app")
            let isRunning = !findChatGPTRunningApps().isEmpty
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { [weak self] app, _ in
                let delay: Double = isRunning ? 0.22 : 1.5
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    app?.activate()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        // Ctrl + Shift + V -> composer.startVoiceMode (Start or stop voice chat)
                        self?.postKeyStroke(virtualKey: 0x09, flags: [.maskControl, .maskShift])
                    }
                }
            }

        case .typelessDictation:
            guard ensureAccessibilityOrPrompt() else { return }
            triggerTypeless(askAnything: false)

        case .typelessAsk:
            guard ensureAccessibilityOrPrompt() else { return }
            triggerTypeless(askAnything: true)
        }
    }

    private func findChatGPTRunningApps() -> [NSRunningApplication] {
        let codex = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
        if !codex.isEmpty { return codex }
        return NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.chat")
    }

    // MARK: - Typeless Integration (Dynamic Modifier Support)

    private func usesTypelessInAnyBinding() -> Bool {
        for b in [config.singlePress, config.doublePress, config.longPress] {
            if b.category == .aiPreset && (b.aiPreset == .typelessDictation || b.aiPreset == .typelessAsk) {
                return true
            }
        }
        return false
    }

    private func ensureTypelessRunningInBackground() {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: "now.typeless.desktop").isEmpty else { return }
        let url = URL(fileURLWithPath: "/Applications/Typeless.app")
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = false
        cfg.hides = true
        NSWorkspace.shared.openApplication(at: url, configuration: cfg, completionHandler: nil)
    }

    private func readTypelessConfiguredModifier() -> (keyCode: CGKeyCode, downFlags: CGEventFlags) {
        let settingsURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Typeless/app-settings.json")
        if let data = try? Data(contentsOf: settingsURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let bindings = json["featureShortcutBindings"] as? [String: Any],
           let dictArr = bindings["dictationMode"] as? [String],
           let keyName = dictArr.first {
            switch keyName {
            case "LeftCtrl":
                return (0x3B, CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x00000001))
            case "RightCtrl":
                return (0x3E, CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x00002000))
            case "LeftAlt":
                return (0x3A, CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x00000020))
            case "RightAlt":
                return (0x3D, CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x00000040))
            case "Fn":
                return (0x3F, .maskSecondaryFn)
            default:
                break
            }
        }
        // Fallback to LeftCtrl
        return (0x3B, CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x00000001))
    }

    private func triggerTypeless(askAnything: Bool) {
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: "now.typeless.desktop")
        if running.isEmpty {
            let url = URL(fileURLWithPath: "/Applications/Typeless.app")
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = false
            cfg.hides = true
            NSWorkspace.shared.openApplication(at: url, configuration: cfg) { [weak self] _, _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    self?.dispatchTypelessKeys(askAnything: askAnything)
                }
            }
            return
        }
        dispatchTypelessKeys(askAnything: askAnything)
    }

    private func dispatchTypelessKeys(askAnything: Bool) {
        let mod = readTypelessConfiguredModifier()
        if askAnything {
            postKeyStroke(virtualKey: 0x31, flags: mod.downFlags) // Modifier + Space
            return
        }

        let micRunning = isDefaultInputMicRunning()
        if typelessSessionActive && micRunning {
            typelessSessionActive = false
            postModifierTap(keyCode: mod.keyCode, downFlags: mod.downFlags)
        } else {
            typelessSessionActive = true
            postModifierTap(keyCode: mod.keyCode, downFlags: mod.downFlags)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.085) { [weak self] in
                self?.postModifierTap(keyCode: mod.keyCode, downFlags: mod.downFlags)
            }
        }
    }

    private func isDefaultInputMicRunning() -> Bool {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID) == noErr,
              deviceID != kAudioObjectUnknown else {
            return false
        }
        var running: UInt32 = 0
        var runSize = UInt32(MemoryLayout<UInt32>.size)
        var runAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        return AudioObjectGetPropertyData(deviceID, &runAddr, 0, nil, &runSize, &running) == noErr && running != 0
    }

    // MARK: - Low-Level Key Synthesis

    private func postKeyStroke(virtualKey: CGKeyCode, flags: CGEventFlags) {
        guard let src = CGEventSource(stateID: .hidSystemState),
              let down = CGEvent(keyboardEventSource: src, virtualKey: virtualKey, keyDown: true),
              let up = CGEvent(keyboardEventSource: src, virtualKey: virtualKey, keyDown: false) else {
            return
        }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        usleep(25_000)
        up.post(tap: .cghidEventTap)
    }

    private func postModifierTap(keyCode: CGKeyCode, downFlags: CGEventFlags) {
        guard let src = CGEventSource(stateID: .hidSystemState) else { return }
        if let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true) {
            down.type = .flagsChanged
            down.flags = downFlags
            down.post(tap: .cghidEventTap)
        }
        usleep(45_000)
        if let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) {
            up.type = .flagsChanged
            up.flags = []
            up.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Interactive Shortcut Recording

    func toggleRecordingShortcut(for gesture: GestureKind) {
        if recordingGesture == gesture {
            stopRecordingShortcut()
            return
        }
        stopRecordingShortcut()
        recordingGesture = gesture
        keyRecordMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if event.keyCode == 0x35 { // Escape cancels
                self.stopRecordingShortcut()
                return nil
            }
            let cleanFlags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let display = KeyCodeFormatter.string(for: event.keyCode, flags: cleanFlags)
            let recorded = RecordedShortcut(
                keyCode: event.keyCode,
                modifierFlagsRaw: KeyCodeFormatter.cgFlags(from: cleanFlags),
                displayString: display
            )
            switch gesture {
            case .singlePress: self.config.singlePress.shortcut = recorded
            case .doublePress: self.config.doublePress.shortcut = recorded
            case .longPress:   self.config.longPress.shortcut = recorded
            }
            self.stopRecordingShortcut()
            return nil
        }
    }

    func stopRecordingShortcut() {
        recordingGesture = nil
        if let monitor = keyRecordMonitor {
            NSEvent.removeMonitor(monitor)
            keyRecordMonitor = nil
        }
    }

    // MARK: - Live Log

    func appendLog(badge: String, detail: String) {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss.SSS"
        let entry = HandsetLogEntry(timestamp: fmt.string(from: Date()), badge: badge, detail: detail)
        logs.insert(entry, at: 0)
        if logs.count > 60 {
            logs.removeLast(logs.count - 60)
        }
    }
}
