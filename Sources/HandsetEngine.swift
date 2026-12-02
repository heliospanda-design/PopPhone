import Cocoa
import Carbon
import IOKit.hid
import ApplicationServices
import Combine

// PRIVACY GUARANTEE:
// PopPhone is strictly a USB HID button-to-shortcut/app mapper.
// It links ZERO audio/microphone/speech/network frameworks, requests ZERO microphone permissions,
// and NEVER captures, processes, logs, or stores any voice, audio, clipboard, or conversation content.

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
    // UI appearance preferences (applied immediately for visual comfort)
    @Published var language: UILanguage {
        didSet {
            if language != oldValue {
                persistToDisk()
                onStateChanged?()
            }
        }
    }

    @Published var theme: UIThemeMode {
        didSet {
            if theme != oldValue {
                persistToDisk()
                onThemeChanged?(theme)
                onStateChanged?()
            }
        }
    }

    // Active saved configuration (used when physical handset button is pressed)
    @Published private(set) var savedSettings: MappingSettings
    // Editable draft configuration in UI (only committed when user clicks Save)
    @Published var draftSettings: MappingSettings

    @Published var isHandsetConnected: Bool = false
    @Published var detectedProductName: String = "Native Union POP Phone"
    @Published var isAccessibilityGranted: Bool = false
    @Published var activePulseGesture: GestureKind? = nil
    @Published var lastTriggeredLabel: String = ""
    @Published var saveConfirmationFlash: Bool = false

    // Pure SwiftUI UI navigation state (avoids @State macro dependency for CLI builds)
    @Published var selectedTabRaw: String = "controls"
    @Published var recordingGesture: GestureKind? = nil
    @Published var openDropdownID: String? = nil

    var hasUnsavedChanges: Bool {
        draftSettings != savedSettings
    }

    var onStateChanged: (() -> Void)?
    var onThemeChanged: ((UIThemeMode) -> Void)?

    private let kVK_F18_Code: UInt32 = 0x4F // 79
    private let kVK_F19_Code: UInt32 = 0x50 // 80

    private var hidManager: IOHIDManager?
    private var hotKeyF18Ref: EventHotKeyRef?
    private var hotKeyF19Ref: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var permissionTimer: Timer?
    private var keyRecordMonitor: Any?

    // Gesture state machine
    private var clickCount: Int = 0
    private var pendingSingleWork: DispatchWorkItem?
    private var pendingLongPressWork: DispatchWorkItem?
    private var isF18Down: Bool = false
    private var longPressConsumedForCurrentHold: Bool = false
    private var lastLongPressFiredAt: Date = .distantPast

    // Ephemeral in-memory toggle for Typeless hands-free keystrokes (no audio access)
    private var typelessToggleState: Bool = false
    private var typelessToggleTimestamp: Date = .distantPast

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
        let loaded = Self.loadPersistedState(from: {
            let dir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".config/pop-phone", isDirectory: true)
            return dir.appendingPathComponent("config.json")
        }())
        self.language = loaded.language
        self.theme = loaded.theme
        self.savedSettings = loaded.settings
        self.draftSettings = loaded.settings
        globalEngineInstance = self
    }

    private static func loadPersistedState(from url: URL) -> PersistedAppState {
        guard let data = try? Data(contentsOf: url) else {
            return PersistedAppState()
        }
        if let modern = try? JSONDecoder().decode(PersistedAppState.self, from: data) {
            return modern
        }
        // Migrate v1.0.0 flat config if present
        struct LegacyConfig: Decodable {
            var vendorID: Int?
            var productID: Int?
            var language: UILanguage?
            var doubleClickMs: Int?
            var longPressMs: Int?
            var launchAtLogin: Bool?
            var startMinimized: Bool?
            var singlePress: ButtonActionBinding?
            var doublePress: ButtonActionBinding?
            var longPress: ButtonActionBinding?
        }
        if let legacy = try? JSONDecoder().decode(LegacyConfig.self, from: data) {
            var s = MappingSettings()
            if let v = legacy.vendorID { s.vendorID = v }
            if let p = legacy.productID { s.productID = p }
            if let d = legacy.doubleClickMs { s.doubleClickMs = d }
            if let l = legacy.longPressMs { s.longPressMs = l }
            if let la = legacy.launchAtLogin { s.launchAtLogin = la }
            if let sm = legacy.startMinimized { s.startMinimized = sm }
            if let b1 = legacy.singlePress { s.singlePress = b1 }
            if let b2 = legacy.doublePress { s.doublePress = b2 }
            if let b3 = legacy.longPress { s.longPress = b3 }
            return PersistedAppState(
                language: legacy.language ?? .zh,
                theme: .dark,
                settings: s
            )
        }
        return PersistedAppState()
    }

    func start() {
        refreshAccessibilityStatus(prompt: false)
        registerCarbonHotKeys()
        restartHIDMonitor()
        applyHidutilRemap()

        if savedSettings.launchAtLogin {
            syncLaunchAgent(enabled: true)
        }

        if usesTypeless(in: savedSettings) {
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
    }

    func stopAndRestoreDefaultMediaKeys() {
        clearHidutilRemap()
    }

    // MARK: - Explicit Save & Revert Flow

    func saveDraftSettings() {
        let oldSettings = savedSettings
        savedSettings = draftSettings
        persistToDisk()

        if savedSettings.vendorID != oldSettings.vendorID || savedSettings.productID != oldSettings.productID {
            restartHIDMonitor()
            applyHidutilRemap()
        }
        if savedSettings.launchAtLogin != oldSettings.launchAtLogin {
            syncLaunchAgent(enabled: savedSettings.launchAtLogin)
        }
        if usesTypeless(in: savedSettings) {
            ensureTypelessRunningInBackground()
        }

        onStateChanged?()
        saveConfirmationFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.saveConfirmationFlash = false
        }
    }

    func revertDraftSettings() {
        stopRecordingShortcut()
        openDropdownID = nil
        draftSettings = savedSettings
    }

    private func persistToDisk() {
        let state = PersistedAppState(
            language: language,
            theme: theme,
            settings: savedSettings
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(state) {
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

    // MARK: - Quick Presets (Loads into Draft; User Clicks Save to Confirm)

    func applyPresetToDraft(_ presetID: String) {
        switch presetID {
        case "classic_audio":
            draftSettings.singlePress = ButtonActionBinding(category: .media, mediaKind: .playPause)
            draftSettings.doublePress = ButtonActionBinding(category: .media, mediaKind: .nextTrack)
            draftSettings.longPress   = ButtonActionBinding(category: .aiPreset, aiPreset: .appleSiri)
        case "chatgpt_typeless":
            draftSettings.singlePress = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptVoiceCurrent)
            draftSettings.doublePress = ButtonActionBinding(category: .aiPreset, aiPreset: .typelessDictation)
            draftSettings.longPress   = ButtonActionBinding(category: .media, mediaKind: .playPause)
        case "chatgpt_all_three":
            draftSettings.singlePress = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptDictationCurrent)
            draftSettings.doublePress = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptVoiceCurrent)
            draftSettings.longPress   = ButtonActionBinding(category: .aiPreset, aiPreset: .chatgptVoiceNew)
        case "doubao_siri":
            draftSettings.singlePress = ButtonActionBinding(category: .aiPreset, aiPreset: .doubaoVoice)
            draftSettings.doublePress = ButtonActionBinding(category: .aiPreset, aiPreset: .appleSiri)
            draftSettings.longPress   = ButtonActionBinding(category: .media, mediaKind: .playPause)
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
            kIOHIDVendorIDKey as String: savedSettings.vendorID,
            kIOHIDProductIDKey as String: savedSettings.productID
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
        let match = "{\"VendorID\":\(savedSettings.vendorID),\"ProductID\":\(savedSettings.productID)}"
        let map = "{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":51539607757,\"HIDKeyboardModifierMappingDst\":30064771181},{\"HIDKeyboardModifierMappingSrc\":51539607759,\"HIDKeyboardModifierMappingDst\":30064771182}]}"
        runHidutil(["property", "--matching", match, "--set", map])
    }

    func clearHidutilRemap() {
        let match = "{\"VendorID\":\(savedSettings.vendorID),\"ProductID\":\(savedSettings.productID)}"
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
            if kind == UInt32(kEventHotKeyPressed) {
                onButtonDown()
            } else if kind == UInt32(kEventHotKeyReleased) {
                onButtonUp()
            }
        } else if id == 2 {
            guard kind == UInt32(kEventHotKeyPressed) else { return }
            pendingSingleWork?.cancel()
            pendingLongPressWork?.cancel()
            clickCount = 0
            triggerLongPressDeduplicated()
        }
    }

    private func onButtonDown() {
        guard !isF18Down else { return }
        isF18Down = true
        longPressConsumedForCurrentHold = false
        pendingSingleWork?.cancel()

        if savedSettings.longPress.category != .disabled {
            let holdSec = Double(max(280, min(1500, savedSettings.longPressMs))) / 1000.0
            let holdWork = DispatchWorkItem { [weak self] in
                guard let self = self, self.isF18Down else { return }
                self.longPressConsumedForCurrentHold = true
                self.clickCount = 0
                self.pendingSingleWork?.cancel()
                self.triggerLongPressDeduplicated()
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

        if Date().timeIntervalSince(lastLongPressFiredAt) < 0.45 {
            return
        }

        clickCount += 1

        if savedSettings.doublePress.category == .disabled {
            clickCount = 0
            fireSavedGesture(.singlePress)
            return
        }

        if clickCount >= 2 {
            clickCount = 0
            pendingSingleWork?.cancel()
            fireSavedGesture(.doublePress)
            return
        }

        let waitSec = Double(max(160, min(600, savedSettings.doubleClickMs))) / 1000.0
        let singleWork = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.clickCount = 0
            self.fireSavedGesture(.singlePress)
        }
        pendingSingleWork = singleWork
        DispatchQueue.main.asyncAfter(deadline: .now() + waitSec, execute: singleWork)
    }

    private func triggerLongPressDeduplicated() {
        let now = Date()
        guard now.timeIntervalSince(lastLongPressFiredAt) > 0.55 else { return }
        lastLongPressFiredAt = now
        fireSavedGesture(.longPress)
    }

    // MARK: - Gesture Dispatch

    func fireSavedGesture(_ gesture: GestureKind) {
        let binding: ButtonActionBinding
        switch gesture {
        case .singlePress: binding = savedSettings.singlePress
        case .doublePress: binding = savedSettings.doublePress
        case .longPress:   binding = savedSettings.longPress
        }
        pulseUI(for: gesture)
        lastTriggeredLabel = gesture.zuneCode()
        executeBinding(binding)
    }

    func testDraftGesture(_ gesture: GestureKind) {
        let binding: ButtonActionBinding
        switch gesture {
        case .singlePress: binding = draftSettings.singlePress
        case .doublePress: binding = draftSettings.doublePress
        case .longPress:   binding = draftSettings.longPress
        }
        pulseUI(for: gesture)
        lastTriggeredLabel = "TEST " + gesture.zuneCode()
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
        return ok
    }

    // MARK: - Built-in Actions (Pure Shortcut / App Launch Dispatch)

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
                postKeyStroke(virtualKey: 0x31, flags: .maskAlternate)
            }

        case .chatgptDictationCurrent:
            // Option 1: 当前对话的语音输入 -> Activate ChatGPT.app + Cmd+Shift+D (composer.toggleDictation)
            guard ensureAccessibilityOrPrompt() else { return }
            activateChatGPTAndRun { [weak self] in
                // kVK_ANSI_D = 0x02
                self?.postKeyStroke(virtualKey: 0x02, flags: [.maskCommand, .maskShift])
            }

        case .chatgptVoiceCurrent:
            // Option 2: 在当前对话唤起语音聊天 -> Activate ChatGPT.app + Ctrl+Shift+V (composer.startVoiceMode)
            guard ensureAccessibilityOrPrompt() else { return }
            activateChatGPTAndRun { [weak self] in
                // kVK_ANSI_V = 0x09
                self?.postKeyStroke(virtualKey: 0x09, flags: [.maskControl, .maskShift])
            }

        case .chatgptVoiceNew:
            // Option 3: 唤起新的语音聊天 -> Activate ChatGPT.app + Cmd+N (New Chat) + Ctrl+Shift+V (Voice Mode)
            guard ensureAccessibilityOrPrompt() else { return }
            activateChatGPTAndRun { [weak self] in
                // kVK_ANSI_N = 0x2D (New Chat)
                self?.postKeyStroke(virtualKey: 0x2D, flags: .maskCommand)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    // kVK_ANSI_V = 0x09 (Start Voice Chat)
                    self?.postKeyStroke(virtualKey: 0x09, flags: [.maskControl, .maskShift])
                }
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
                postKeyStroke(virtualKey: 0x09, flags: .maskAlternate)
            }

        case .typelessDictation:
            guard ensureAccessibilityOrPrompt() else { return }
            triggerTypeless(askAnything: false)

        case .typelessAsk:
            guard ensureAccessibilityOrPrompt() else { return }
            triggerTypeless(askAnything: true)
        }
    }

    private func activateChatGPTAndRun(_ action: @escaping () -> Void) {
        let appURL = URL(fileURLWithPath: "/Applications/ChatGPT.app")
        let existing = findChatGPTRunningApps().first

        if let running = existing {
            // Un-hide and forcefully bring ChatGPT to front across Spaces / displays
            running.unhide()
            running.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
            // Also ask NSWorkspace to reopen main window in case user closed all windows
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: cfg, completionHandler: nil)
            waitForAppFrontmost(pid: running.processIdentifier, attemptsLeft: 25) {
                // Brief settle so Chromium renderer receives focus before shortcut arrives
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    action()
                }
            }
        } else {
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { [weak self] app, _ in
                guard let pid = app?.processIdentifier else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    app?.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
                    self?.waitForAppFrontmost(pid: pid, attemptsLeft: 25) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
                            action()
                        }
                    }
                }
            }
        }
    }

    private func waitForAppFrontmost(pid: pid_t, attemptsLeft: Int, completion: @escaping () -> Void) {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid || attemptsLeft <= 0 {
            completion()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
            self?.waitForAppFrontmost(pid: pid, attemptsLeft: attemptsLeft - 1, completion: completion)
        }
    }

    private func findChatGPTRunningApps() -> [NSRunningApplication] {
        let codex = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
        if !codex.isEmpty { return codex }
        return NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.chat")
    }

    // MARK: - Typeless Shortcut Dispatch (Zero Audio Inspection)

    private func usesTypeless(in s: MappingSettings) -> Bool {
        for b in [s.singlePress, s.doublePress, s.longPress] {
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
            postKeyStroke(virtualKey: 0x31, flags: mod.downFlags)
            return
        }

        // Pure key-sequence toggle (no audio device queries):
        // Auto-expires toggle state after 60s so starting fresh is always reliable.
        let now = Date()
        if typelessToggleState && now.timeIntervalSince(typelessToggleTimestamp) < 60.0 {
            typelessToggleState = false
            postModifierTap(keyCode: mod.keyCode, downFlags: mod.downFlags)
        } else {
            typelessToggleState = true
            typelessToggleTimestamp = now
            postModifierTap(keyCode: mod.keyCode, downFlags: mod.downFlags)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.085) { [weak self] in
                self?.postModifierTap(keyCode: mod.keyCode, downFlags: mod.downFlags)
            }
        }
    }

    // MARK: - Low-Level Key Synthesis (Modifier-Bracketed for Electron / Chromium)

    private func postKeyStroke(virtualKey: CGKeyCode, flags: CGEventFlags) {
        guard let src = CGEventSource(stateID: .hidSystemState) else { return }

        // Build ordered modifier key list so Electron/IME sees genuine flagsChanged transitions
        var modKeys: [(CGKeyCode, CGEventFlags)] = []
        if flags.contains(.maskControl)   { modKeys.append((0x3B, CGEventFlags(rawValue: CGEventFlags.maskControl.rawValue | 0x00000001))) }
        if flags.contains(.maskAlternate) { modKeys.append((0x3A, CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x00000020))) }
        if flags.contains(.maskCommand)   { modKeys.append((0x37, CGEventFlags(rawValue: CGEventFlags.maskCommand.rawValue | 0x00000008))) }
        if flags.contains(.maskShift)     { modKeys.append((0x38, CGEventFlags(rawValue: CGEventFlags.maskShift.rawValue | 0x00000002))) }

        var activeFlags = CGEventFlags()
        for (modCode, modFlag) in modKeys {
            activeFlags.insert(modFlag)
            if let modDown = CGEvent(keyboardEventSource: src, virtualKey: modCode, keyDown: true) {
                modDown.type = .flagsChanged
                modDown.flags = activeFlags
                modDown.post(tap: .cghidEventTap)
            }
            usleep(12_000)
        }

        if let down = CGEvent(keyboardEventSource: src, virtualKey: virtualKey, keyDown: true),
           let up = CGEvent(keyboardEventSource: src, virtualKey: virtualKey, keyDown: false) {
            down.flags = activeFlags.isEmpty ? flags : activeFlags
            up.flags = activeFlags.isEmpty ? flags : activeFlags
            down.post(tap: .cghidEventTap)
            usleep(30_000)
            up.post(tap: .cghidEventTap)
            usleep(15_000)
        }

        for (modCode, modFlag) in modKeys.reversed() {
            activeFlags.remove(modFlag)
            if let modUp = CGEvent(keyboardEventSource: src, virtualKey: modCode, keyDown: false) {
                modUp.type = .flagsChanged
                modUp.flags = activeFlags
                modUp.post(tap: .cghidEventTap)
            }
            usleep(10_000)
        }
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

    // MARK: - Interactive Shortcut Recording (for Draft Settings)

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
            case .singlePress: self.draftSettings.singlePress.shortcut = recorded
            case .doublePress: self.draftSettings.doublePress.shortcut = recorded
            case .longPress:   self.draftSettings.longPress.shortcut = recorded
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
}
