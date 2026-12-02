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
    static let mcpConfigChangedNotification = Notification.Name("com.heliospanda.PopPhone.configChanged")
    static let mcpTriggerGestureNotification = Notification.Name("com.heliospanda.PopPhone.triggerGesture")

    // UI appearance preferences (applied immediately for visual comfort)
    @Published var language: UILanguage {
        didSet {
            if language != oldValue && !isReloadingFromIPC {
                persistToDisk()
                onStateChanged?()
            }
        }
    }

    @Published var theme: UIThemeMode {
        didSet {
            if theme != oldValue && !isReloadingFromIPC {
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
    @Published var mcpCopiedFlash: Bool = false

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
    private var isReloadingFromIPC: Bool = false
    private var hasPromptedAccessibilityThisSession: Bool = false

    // Gesture state machine
    private var clickCount: Int = 0
    private var pendingSingleWork: DispatchWorkItem?
    private var pendingLongPressWork: DispatchWorkItem?
    private var isF18Down: Bool = false
    private var longPressConsumedForCurrentHold: Bool = false
    private var lastLongPressFiredAt: Date = .distantPast

    // Ephemeral in-memory toggle for Typeless hands-free keystrokes (zero audio access)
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

    // MARK: - Config Loading & Schema v1 -> v2 Migration

    private static func loadPersistedState(from url: URL) -> PersistedAppState {
        guard let data = try? Data(contentsOf: url) else {
            return PersistedAppState()
        }
        if let modern = try? JSONDecoder().decode(PersistedAppState.self, from: data),
           modern.schemaVersion >= 2 {
            return modern
        }
        // Migrate v1.1/v1.2 schema (category + aiPreset + mediaKind) -> v2 (target + action)
        struct LegacyBinding: Decodable {
            var category: String?
            var mediaKind: String?
            var aiPreset: String?
            var appPath: String?
            var appName: String?
            var shortcut: RecordedShortcut?
            var urlString: String?
        }
        struct LegacySettings: Decodable {
            var vendorID: Int?
            var productID: Int?
            var doubleClickMs: Int?
            var longPressMs: Int?
            var launchAtLogin: Bool?
            var startMinimized: Bool?
            var singlePress: LegacyBinding?
            var doublePress: LegacyBinding?
            var longPress: LegacyBinding?
        }
        struct LegacyWrapper: Decodable {
            var language: UILanguage?
            var theme: UIThemeMode?
            var settings: LegacySettings?
        }
        func convert(_ b: LegacyBinding?) -> ButtonActionBinding {
            guard let b = b else { return ButtonActionBinding() }
            var out = ButtonActionBinding()
            if let sc = b.shortcut { out.shortcut = sc }
            if let u = b.urlString { out.urlString = u }
            if let p = b.appPath { out.customAppPath = p }
            if let n = b.appName { out.customAppName = n }
            switch b.category {
            case "media":
                out.target = .media
                switch b.mediaKind {
                case "next_track": out.action = .mediaNext
                case "prev_track": out.action = .mediaPrev
                case "mute":       out.action = .mediaMute
                default:           out.action = .mediaPlayPause
                }
            case "ai_preset":
                switch b.aiPreset {
                case "chatgpt_dictation_current":
                    out.target = .chatgpt; out.action = .chatgptDictationCurrent
                case "chatgpt_voice_current", "chatgpt_voice_window":
                    out.target = .chatgpt; out.action = .chatgptVoiceCurrent
                case "chatgpt_voice_new":
                    out.target = .chatgpt; out.action = .chatgptVoiceNew
                case "chatgpt_voice_notch":
                    out.target = .chatgpt; out.action = .chatgptVoiceNotch
                case "typeless_dictation":
                    out.target = .typeless; out.action = .typelessDictation
                case "typeless_ask":
                    out.target = .typeless; out.action = .typelessAsk
                case "doubao_voice":
                    out.target = .doubao; out.action = .quickBarOptionSpace
                case "claude_quick":
                    out.target = .claude; out.action = .launchFocus
                case "apple_siri":
                    out.target = .siri; out.action = .invokeSiri
                default:
                    out.target = .chatgpt; out.action = .chatgptVoiceCurrent
                }
            case "launch_app":
                out.target = .customApp; out.action = .launchFocus
            case "shortcut":
                out.target = .system; out.action = .globalShortcut
            case "open_url":
                out.target = .system; out.action = .openURL
            case "disabled":
                out.target = .disabled; out.action = .none
            default:
                break
            }
            return out
        }

        if let wrap = try? JSONDecoder().decode(LegacyWrapper.self, from: data),
           let ls = wrap.settings {
            var s = MappingSettings()
            if let v = ls.vendorID { s.vendorID = v }
            if let p = ls.productID { s.productID = p }
            if let d = ls.doubleClickMs { s.doubleClickMs = d }
            if let l = ls.longPressMs { s.longPressMs = l }
            if let la = ls.launchAtLogin { s.launchAtLogin = la }
            if let sm = ls.startMinimized { s.startMinimized = sm }
            s.singlePress = convert(ls.singlePress)
            s.doublePress = convert(ls.doublePress)
            s.longPress = convert(ls.longPress)
            return PersistedAppState(
                schemaVersion: 2,
                language: wrap.language ?? .zh,
                theme: wrap.theme ?? .dark,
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
        setupMCPDistributedObservers()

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

    // MARK: - MCP Live IPC Observers (DistributedNotificationCenter)

    private func setupMCPDistributedObservers() {
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(
            forName: Self.mcpConfigChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reloadFromDiskViaMCP()
        }

        dnc.addObserver(
            forName: Self.mcpTriggerGestureNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self else { return }
            let raw = (note.object as? String) ?? (note.userInfo?["gesture"] as? String) ?? "single"
            if let g = GestureKind(rawValue: raw) {
                self.fireSavedGesture(g)
            }
        }
    }

    private func reloadFromDiskViaMCP() {
        let reloaded = Self.loadPersistedState(from: configURL)
        isReloadingFromIPC = true
        let oldSettings = savedSettings
        language = reloaded.language
        theme = reloaded.theme
        savedSettings = reloaded.settings
        draftSettings = reloaded.settings
        isReloadingFromIPC = false

        onThemeChanged?(theme)
        if savedSettings.vendorID != oldSettings.vendorID || savedSettings.productID != oldSettings.productID {
            restartHIDMonitor()
            applyHidutilRemap()
        }
        if savedSettings.launchAtLogin != oldSettings.launchAtLogin {
            syncLaunchAgent(enabled: savedSettings.launchAtLogin)
        }
        lastTriggeredLabel = "MCP SYNCED"
        onStateChanged?()
    }

    func copyMCPConfigSnippet() {
        let snippet = """
        {
          "mcpServers": {
            "popphone": {
              "command": "python3",
              "args": ["/path/to/PopPhone/mcp/popphone_mcp.py"]
            }
          }
        }
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(snippet, forType: .string)
        mcpCopiedFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.mcpCopiedFlash = false
        }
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
            schemaVersion: 2,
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

    // MARK: - Quick Presets (Loads into Draft; Click Save to Apply)

    func applyPresetToDraft(_ presetID: String) {
        switch presetID {
        case "classic_audio":
            draftSettings.singlePress = ButtonActionBinding(target: .media, action: .mediaPlayPause)
            draftSettings.doublePress = ButtonActionBinding(target: .media, action: .mediaNext)
            draftSettings.longPress   = ButtonActionBinding(target: .siri, action: .invokeSiri)
        case "chatgpt_typeless":
            draftSettings.singlePress = ButtonActionBinding(target: .chatgpt, action: .chatgptVoiceCurrent)
            draftSettings.doublePress = ButtonActionBinding(target: .typeless, action: .typelessDictation)
            draftSettings.longPress   = ButtonActionBinding(target: .media, action: .mediaPlayPause)
        case "chatgpt_all_three":
            draftSettings.singlePress = ButtonActionBinding(target: .chatgpt, action: .chatgptDictationCurrent)
            draftSettings.doublePress = ButtonActionBinding(target: .chatgpt, action: .chatgptVoiceCurrent)
            draftSettings.longPress   = ButtonActionBinding(target: .chatgpt, action: .chatgptVoiceNew)
        case "multi_agent":
            draftSettings.singlePress = ButtonActionBinding(target: .chatgpt, action: .chatgptVoiceCurrent)
            draftSettings.doublePress = ButtonActionBinding(target: .claude, action: .newChat)
            draftSettings.longPress   = ButtonActionBinding(target: .cursor, action: .cursorAgentComposer)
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

        if savedSettings.longPress.target != .disabled && savedSettings.longPress.action != .none {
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

        if savedSettings.doublePress.target == .disabled || savedSettings.doublePress.action == .none {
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

    // MARK: - Gesture Execution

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
        guard binding.target != .disabled, binding.action != .none else { return }

        // 1. Media Keys
        if let nxKey = binding.action.nxKeyType {
            postSystemMediaKey(nxKey)
            return
        }

        // 2. Siri
        if binding.action == .invokeSiri {
            let siriURL = URL(fileURLWithPath: "/System/Applications/Siri.app")
            NSWorkspace.shared.openApplication(at: siriURL, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
            return
        }

        // 3. System URL / Global Shortcut
        if binding.action == .openURL {
            if let url = URL(string: binding.urlString.trimmingCharacters(in: .whitespacesAndNewlines)) {
                NSWorkspace.shared.open(url)
            }
            return
        }
        if binding.action == .globalShortcut {
            guard ensureAccessibilityOrPrompt() else { return }
            postKeyStroke(
                virtualKey: CGKeyCode(binding.shortcut.keyCode),
                flags: CGEventFlags(rawValue: binding.shortcut.modifierFlagsRaw)
            )
            return
        }

        // 4. Typeless
        if binding.action == .typelessDictation {
            guard ensureAccessibilityOrPrompt() else { return }
            triggerTypeless(askAnything: false)
            return
        }
        if binding.action == .typelessAsk {
            guard ensureAccessibilityOrPrompt() else { return }
            triggerTypeless(askAnything: true)
            return
        }

        // 5. Resolve target app path & bundle IDs
        let appPath = binding.target == .customApp
            ? binding.customAppPath
            : (binding.target.defaultAppPath ?? binding.customAppPath)
        let bundleIDs = binding.target.defaultBundleIDs

        switch binding.action {
        case .launchFocus:
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false, then: nil)

        case .launchToggleHide:
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: true, then: nil)

        case .quickBarOptionSpace:
            guard ensureAccessibilityOrPrompt() else { return }
            let isRunning = findRunningApp(path: appPath, bundleIDs: bundleIDs) != nil
            if !isRunning && FileManager.default.fileExists(atPath: appPath) {
                activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                    self?.postKeyStroke(virtualKey: 0x31, flags: .maskAlternate)
                }
            } else {
                postKeyStroke(virtualKey: 0x31, flags: .maskAlternate)
            }

        case .chatgptVoiceNotch:
            guard ensureAccessibilityOrPrompt() else { return }
            let isRunning = findRunningApp(path: appPath, bundleIDs: bundleIDs) != nil
            if !isRunning && FileManager.default.fileExists(atPath: appPath) {
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = false
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: appPath), configuration: cfg) { [weak self] _, _ in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                        self?.postKeyStroke(virtualKey: 0x09, flags: .maskAlternate)
                    }
                }
            } else {
                postKeyStroke(virtualKey: 0x09, flags: .maskAlternate)
            }

        case .chatgptDictationCurrent:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                self?.postKeyStroke(virtualKey: 0x02, flags: [.maskCommand, .maskShift]) // ⌘⇧D
            }

        case .chatgptVoiceCurrent:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                guard let self = self else { return }
                if let pid = self.findRunningApp(path: appPath, bundleIDs: bundleIDs)?.processIdentifier,
                   self.pressChatGPTComposerVoiceButton(pid: pid) {
                    return
                }
                // Fallback to Ctrl+Shift+V if composer voice button wasn't found in AX tree
                self.postKeyStroke(virtualKey: 0x09, flags: [.maskControl, .maskShift])
            }

        case .chatgptVoiceNew:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                self?.postKeyStroke(virtualKey: 0x2D, flags: .maskCommand) // ⌘N
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                    self?.postKeyStroke(virtualKey: 0x09, flags: [.maskControl, .maskShift]) // ⌃⇧V
                }
            }

        case .newChat:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                self?.postKeyStroke(virtualKey: 0x2D, flags: .maskCommand) // ⌘N
            }

        case .cursorAgentComposer:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                self?.postKeyStroke(virtualKey: 0x22, flags: .maskCommand) // ⌘I
            }

        case .cursorChat:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                self?.postKeyStroke(virtualKey: 0x25, flags: .maskCommand) // ⌘L
            }

        case .launchAndShortcut:
            guard ensureAccessibilityOrPrompt() else { return }
            activateApp(path: appPath, bundleIDs: bundleIDs, toggleHide: false) { [weak self] in
                self?.postKeyStroke(
                    virtualKey: CGKeyCode(binding.shortcut.keyCode),
                    flags: CGEventFlags(rawValue: binding.shortcut.modifierFlagsRaw)
                )
            }

        default:
            break
        }
    }

    private func ensureAccessibilityOrPrompt() -> Bool {
        // First check silently; never spam system dialogs if already granted or already prompted once
        if checkAXTrusted(prompt: false) {
            isAccessibilityGranted = true
            hasPromptedAccessibilityThisSession = false
            return true
        }
        isAccessibilityGranted = false
        if !hasPromptedAccessibilityThisSession {
            hasPromptedAccessibilityThisSession = true
            _ = checkAXTrusted(prompt: true)
        }
        return false
    }

    // MARK: - Reliable App Activation & Focus Verification

    private func findRunningApp(path: String, bundleIDs: [String]) -> NSRunningApplication? {
        for bid in bundleIDs {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first {
                return app
            }
        }
        let url = URL(fileURLWithPath: path)
        if let bid = Bundle(url: url)?.bundleIdentifier,
           let app = NSRunningApplication.runningApplications(withBundleIdentifier: bid).first {
            return app
        }
        return nil
    }

    private func activateApp(path: String, bundleIDs: [String], toggleHide: Bool, then action: (() -> Void)?) {
        let appURL = URL(fileURLWithPath: path)
        if let running = findRunningApp(path: path, bundleIDs: bundleIDs) {
            if toggleHide && running.isActive {
                running.hide()
                return
            }
            running.unhide()
            running.activate(options: [.activateAllWindows])
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: cfg, completionHandler: nil)
            guard let action = action else { return }
            waitForAppFrontmost(pid: running.processIdentifier, attemptsLeft: 25) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    action()
                }
            }
        } else {
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { [weak self] app, _ in
                guard let action = action, let pid = app?.processIdentifier else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    app?.activate(options: [.activateAllWindows])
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

    // MARK: - Accessibility Click for ChatGPT In-Thread Voice Button (Avoids Pet Overlay Fallback)

    private func pressChatGPTComposerVoiceButton(pid: pid_t) -> Bool {
        let appEl = AXUIElementCreateApplication(pid)
        // Enable Chromium/Electron lazy accessibility tree
        AXUIElementSetAttributeValue(appEl, "AXManualAccessibility" as CFString, kCFBooleanTrue)

        var windowObj: CFTypeRef?
        if AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &windowObj) != .success || windowObj == nil {
            _ = AXUIElementCopyAttributeValue(appEl, kAXMainWindowAttribute as CFString, &windowObj)
        }
        guard let rootWindow = windowObj else { return false }

        let includeTerms = [
            "start voice", "use voice", "voice mode", "voice chat",
            "stop voice chat", "end voice", "cancel voice chat",
            "开始语音", "使用语音", "语音聊天", "语音模式", "语音对话",
            "停止语音", "结束语音"
        ]
        let excludeTerms = [
            "dictat", "听写", "语音输入", "mute", "静音",
            "speaker", "扬声器", "microphone", "麦克风",
            "pet", "宠物", "notch", "settings", "设置"
        ]

        var queue: [(AXUIElement, Int)] = [(rootWindow as! AXUIElement, 0)]
        var visited = 0
        let maxNodes = 900
        let maxDepth = 18

        while !queue.isEmpty && visited < maxNodes {
            let (el, depth) = queue.removeFirst()
            visited += 1

            var roleObj: CFTypeRef?
            let role: String = (AXUIElementCopyAttributeValue(el, kAXRoleAttribute as CFString, &roleObj) == .success)
                ? (roleObj as? String ?? "")
                : ""

            if role == (kAXButtonRole as String) {
                let text = axElementSearchableText(el).lowercased()
                if !text.isEmpty {
                    let excluded = excludeTerms.contains { text.contains($0) }
                    let matched = includeTerms.contains { text.contains($0) } || text == "voice" || text == "语音"
                    if matched && !excluded {
                        if AXUIElementPerformAction(el, kAXPressAction as CFString) == .success {
                            return true
                        }
                    }
                }
            }

            if depth < maxDepth {
                var childrenObj: CFTypeRef?
                if AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &childrenObj) == .success,
                   let children = childrenObj as? [AXUIElement] {
                    for child in children {
                        queue.append((child, depth + 1))
                    }
                }
            }
        }
        return false
    }

    private func axElementSearchableText(_ el: AXUIElement) -> String {
        var parts: [String] = []
        for attr in [kAXDescriptionAttribute, kAXTitleAttribute, kAXHelpAttribute] {
            var val: CFTypeRef?
            if AXUIElementCopyAttributeValue(el, attr as CFString, &val) == .success,
               let s = val as? String, !s.isEmpty {
                parts.append(s)
            }
        }
        return parts.joined(separator: " ")
    }

    // MARK: - Media & Typeless Helpers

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

    private func usesTypeless(in s: MappingSettings) -> Bool {
        [s.singlePress, s.doublePress, s.longPress].contains { $0.target == .typeless }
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
