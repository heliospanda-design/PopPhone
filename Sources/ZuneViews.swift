import SwiftUI
import AppKit

// MARK: - Dynamic Zune Theme Palette (Obsidian Dark & Ceramic Light)

struct ZunePalette {
    let isDark: Bool

    // Brand Zune Twist Accents (Shared Signature Identity)
    static let magenta = Color(red: 0.925, green: 0.000, blue: 0.549) // #EC008C
    static let orange  = Color(red: 0.949, green: 0.396, blue: 0.133) // #F26522

    static var twistGradient: LinearGradient {
        LinearGradient(colors: [magenta, orange], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var verticalSpineGradient: LinearGradient {
        LinearGradient(colors: [magenta, orange], startPoint: .top, endPoint: .bottom)
    }

    var bgPrimary: Color {
        isDark
            ? Color(red: 0.067, green: 0.067, blue: 0.075) // #111113 Zune Matte Black
            : Color(red: 0.957, green: 0.953, blue: 0.965) // #F4F3F6 Zune Ceramic Pearl
    }

    var bgCard: Color {
        isDark
            ? Color(red: 0.106, green: 0.106, blue: 0.122) // #1B1B1F
            : Color.white                                  // #FFFFFF
    }

    var bgCardActive: Color {
        isDark
            ? Color(red: 0.141, green: 0.125, blue: 0.153)
            : Color(red: 0.992, green: 0.965, blue: 0.980)
    }

    var bgInput: Color {
        isDark
            ? Color(red: 0.145, green: 0.145, blue: 0.168) // #25252B
            : Color(red: 0.933, green: 0.933, blue: 0.949) // #EEEEF2
    }

    var bgFooter: Color {
        isDark
            ? Color(red: 0.090, green: 0.090, blue: 0.104)
            : Color(red: 0.918, green: 0.914, blue: 0.930)
    }

    var border: Color {
        isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.10)
    }

    var textPrimary: Color {
        isDark ? Color.white : Color(red: 0.078, green: 0.078, blue: 0.094) // #141418
    }

    var textSecondary: Color {
        isDark ? Color.white.opacity(0.56) : Color(red: 0.34, green: 0.34, blue: 0.40)
    }

    var textDim: Color {
        isDark ? Color.white.opacity(0.32) : Color(red: 0.54, green: 0.54, blue: 0.60)
    }

    var watermark: Color {
        isDark ? Color.white.opacity(0.03) : Color.black.opacity(0.038)
    }

    var glowOpacity: Double {
        isDark ? 0.14 : 0.08
    }
}

enum ZunePivotTab: String, CaseIterable, Identifiable {
    case controls = "controls"
    case presets  = "presets"
    case hardware = "hardware"

    var id: String { rawValue }

    func label(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.controls, .zh): return "按键映射"
        case (.controls, .en): return "controls"
        case (.presets, .zh):  return "快捷预设"
        case (.presets, .en):  return "presets"
        case (.hardware, .zh): return "参数与隐私"
        case (.hardware, .en): return "settings & privacy"
        }
    }
}

// MARK: - Root Zune Deck View (Compact Non-Fullscreen 720x520)

struct ZuneDeckView: View {
    @ObservedObject var engine: HandsetEngine

    private var lang: UILanguage { engine.language }
    private var palette: ZunePalette { ZunePalette(isDark: engine.theme == .dark) }
    private var selectedTab: ZunePivotTab {
        ZunePivotTab(rawValue: engine.selectedTabRaw) ?? .controls
    }

    var body: some View {
        ZStack(alignment: .leading) {
            // Theme background canvas
            palette.bgPrimary.ignoresSafeArea()

            // Subtle Zune ambient corner glow
            RadialGradient(
                colors: [
                    ZunePalette.magenta.opacity(palette.glowOpacity),
                    ZunePalette.orange.opacity(palette.glowOpacity * 0.4),
                    .clear
                ],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 340
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            // Cropped oversized Zune editorial background watermark
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Text("pop")
                        .font(.system(size: 136, weight: .ultraLight))
                        .tracking(-6)
                        .foregroundColor(palette.watermark)
                        .offset(x: 16, y: -22)
                }
            }
            .allowsHitTesting(false)

            // Signature 4px Zune Magenta-to-Orange left spine
            Rectangle()
                .fill(ZunePalette.verticalSpineGradient)
                .frame(width: 4)
                .ignoresSafeArea()

            // Main content column
            VStack(alignment: .leading, spacing: 0) {
                headerSection
                    .padding(.top, 28)
                    .padding(.horizontal, 28)

                pivotBarSection
                    .padding(.top, 14)
                    .padding(.horizontal, 28)

                Rectangle()
                    .fill(palette.border)
                    .frame(height: 1)
                    .padding(.top, 10)
                    .padding(.horizontal, 28)

                Group {
                    switch selectedTab {
                    case .controls:
                        controlsSection
                    case .presets:
                        presetsSection
                    case .hardware:
                        hardwareAndPrivacySection
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 28)
                .padding(.top, 14)
                .padding(.bottom, 12)

                saveFooterBar
            }
            .padding(.leading, 4)
        }
        .frame(width: 720, height: 520)
        .preferredColorScheme(engine.theme == .dark ? .dark : .light)
    }

    // MARK: - Header (Title + Theme Switcher + Language Switcher)

    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("pop phone")
                    .font(.system(size: 36, weight: .ultraLight))
                    .tracking(-1.4)
                    .foregroundColor(palette.textPrimary)

                HStack(spacing: 8) {
                    Rectangle()
                        .fill(engine.isHandsetConnected
                              ? AnyShapeStyle(ZunePalette.twistGradient)
                              : AnyShapeStyle(palette.textDim))
                        .frame(width: 7, height: 7)

                    Text(statusHeadlineText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(engine.isHandsetConnected ? palette.textPrimary.opacity(0.85) : palette.textSecondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 8) {
                    // Theme Switcher [ ☀ 浅色 | ☾ 深色 ]
                    HStack(spacing: 0) {
                        ForEach([UIThemeMode.light, UIThemeMode.dark], id: \.rawValue) { mode in
                            let active = (engine.theme == mode)
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    engine.theme = mode
                                }
                            } label: {
                                Text(mode.localizedLabel(lang))
                                    .font(.system(size: 10, weight: .bold))
                                    .tracking(0.6)
                                    .foregroundColor(active ? .white : palette.textSecondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(active ? AnyShapeStyle(ZunePalette.twistGradient) : AnyShapeStyle(palette.bgCard))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

                    // Language Switcher [ 中文 | EN ]
                    HStack(spacing: 0) {
                        ForEach(UILanguage.allCases, id: \.rawValue) { item in
                            let active = (lang == item)
                            Button {
                                engine.language = item
                            } label: {
                                Text(item == .zh ? "中文" : "EN")
                                    .font(.system(size: 10, weight: .bold))
                                    .tracking(0.8)
                                    .foregroundColor(active ? .white : palette.textSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(active ? AnyShapeStyle(ZunePalette.twistGradient) : AnyShapeStyle(palette.bgCard))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                }

                if !engine.isAccessibilityGranted {
                    Button {
                        engine.requestAccessibilityPermission()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 9))
                            Text(lang == .zh ? "开启辅助功能权限（发送快捷键必需）" : "GRANT ACCESSIBILITY PERMISSION")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.6)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(ZunePalette.orange)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var statusHeadlineText: String {
        let hexVID = String(format: "%04X", engine.savedSettings.vendorID)
        let hexPID = String(format: "%04X", engine.savedSettings.productID)
        if engine.isHandsetConnected {
            return lang == .zh
                ? "已连接 // \(engine.detectedProductName.uppercased()) [\(hexVID):\(hexPID)]"
                : "ONLINE // \(engine.detectedProductName.uppercased()) [\(hexVID):\(hexPID)]"
        } else {
            return lang == .zh
                ? "待机监听中 // 等待插入 USB 话筒 [\(hexVID):\(hexPID)]"
                : "STANDBY // AWAITING HANDSET [\(hexVID):\(hexPID)]"
        }
    }

    // MARK: - Zune Horizontal Pivot Navigation

    private var pivotBarSection: some View {
        HStack(spacing: 26) {
            ForEach(ZunePivotTab.allCases) { tab in
                let isSelected = (selectedTab == tab)
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        engine.selectedTabRaw = tab.rawValue
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tab.label(lang))
                            .font(.system(size: lang == .en ? 19 : 16, weight: isSelected ? .semibold : .light))
                            .tracking(lang == .en ? -0.4 : 0.4)
                            .foregroundColor(isSelected ? palette.textPrimary : palette.textDim)

                        Rectangle()
                            .fill(isSelected ? AnyShapeStyle(ZunePalette.twistGradient) : AnyShapeStyle(Color.clear))
                            .frame(width: 26, height: 2)
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer()

            if !engine.lastTriggeredLabel.isEmpty {
                Text("⚡ \(engine.lastTriggeredLabel)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(ZunePalette.magenta)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(palette.bgCard)
                    .overlay(Rectangle().stroke(ZunePalette.magenta.opacity(0.4), lineWidth: 1))
            }
        }
    }

    // MARK: - Tab 1: Controls (Edits Draft; Committed via Save Button)

    private var controlsSection: some View {
        VStack(spacing: 10) {
            ZuneGestureCard(
                gesture: .singlePress,
                binding: $engine.draftSettings.singlePress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                palette: palette,
                isPulsing: engine.activePulseGesture == .singlePress,
                isRecordingShortcut: engine.recordingGesture == .singlePress,
                onToggleRecord: { engine.toggleRecordingShortcut(for: .singlePress) },
                onTest: { engine.testDraftGesture(.singlePress) }
            )

            ZuneGestureCard(
                gesture: .doublePress,
                binding: $engine.draftSettings.doublePress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                palette: palette,
                isPulsing: engine.activePulseGesture == .doublePress,
                isRecordingShortcut: engine.recordingGesture == .doublePress,
                onToggleRecord: { engine.toggleRecordingShortcut(for: .doublePress) },
                onTest: { engine.testDraftGesture(.doublePress) }
            )

            ZuneGestureCard(
                gesture: .longPress,
                binding: $engine.draftSettings.longPress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                palette: palette,
                isPulsing: engine.activePulseGesture == .longPress,
                isRecordingShortcut: engine.recordingGesture == .longPress,
                onToggleRecord: { engine.toggleRecordingShortcut(for: .longPress) },
                onTest: { engine.testDraftGesture(.longPress) }
            )
        }
    }

    // MARK: - Tab 2: Quick Presets (Loads into Draft -> Click Save to Apply)

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang == .zh
                 ? "点击预设可载入到编辑区，确认无误后点击右下角「保存设置」即可生效："
                 : "SELECT A PROFILE TO LOAD INTO DRAFT, THEN CLICK SAVE BELOW TO APPLY:")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(palette.textSecondary)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                presetTile(
                    id: "classic_audio",
                    code: "01 // DEFAULT AUDIO",
                    title: lang == .zh ? "经典音乐线控（默认）" : "Classic Music Control",
                    desc: lang == .zh
                        ? "单击：播放/暂停\n双击：下一首音乐\n长按：唤醒 Apple Siri"
                        : "Single: Play / Pause\nDouble: Next Track\nLong: Apple Siri"
                )

                presetTile(
                    id: "chatgpt_typeless",
                    code: "02 // CHATGPT + TYPELESS",
                    title: lang == .zh ? "ChatGPT 语音 + Typeless" : "ChatGPT + Typeless",
                    desc: lang == .zh
                        ? "单击：ChatGPT 当前对话语音聊天\n双击：Typeless 免提语音输入\n长按：音乐播放/暂停"
                        : "Single: ChatGPT Current Voice\nDouble: Typeless Dictation\nLong: Play / Pause"
                )

                presetTile(
                    id: "chatgpt_all_three",
                    code: "03 // CHATGPT FULL SUITE",
                    title: lang == .zh ? "ChatGPT 全场景三件套" : "ChatGPT 3-Mode Suite",
                    desc: lang == .zh
                        ? "单击：当前对话语音输入 (⌘⇧D)\n双击：当前对话语音聊天 (⌃⇧V)\n长按：唤起新的语音聊天 (⌘N+⌃⇧V)"
                        : "Single: Dictate in Current Chat\nDouble: Voice in Current Chat\nLong: Start New Voice Chat"
                )

                presetTile(
                    id: "doubao_siri",
                    code: "04 // DOUBAO + SIRI",
                    title: lang == .zh ? "豆包 + Siri 助手模式" : "Doubao + Siri",
                    desc: lang == .zh
                        ? "单击：唤起豆包桌面快捷框\n双击：唤醒 Apple Siri\n长按：音乐播放/暂停"
                        : "Single: Doubao Quick Bar\nDouble: Apple Siri\nLong: Play / Pause"
                )
            }
        }
    }

    private func presetTile(id: String, code: String, title: String, desc: String) -> some View {
        Button {
            engine.applyPresetToDraft(id)
            engine.selectedTabRaw = ZunePivotTab.controls.rawValue
        } label: {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(ZunePalette.verticalSpineGradient)
                    .frame(width: 3)

                VStack(alignment: .leading, spacing: 5) {
                    Text(code)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(ZunePalette.magenta)

                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(palette.textPrimary)

                    Text(desc)
                        .font(.system(size: 11))
                        .lineSpacing(2)
                        .foregroundColor(palette.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Spacer()
            }
            .frame(maxWidth: .infinity, minHeight: 106, alignment: .leading)
            .background(palette.bgCard)
            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab 3: Hardware Parameters & Privacy Guarantee

    private var hardwareAndPrivacySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Timing Sliders Card
            VStack(alignment: .leading, spacing: 10) {
                Text(lang == .zh ? "按键手感参数 // TIMING" : "BUTTON TIMING // THRESHOLDS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(ZunePalette.magenta)

                HStack(spacing: 18) {
                    Text(lang == .zh ? "双击判定间隔" : "Double-Press Window")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 130, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { Double(engine.draftSettings.doubleClickMs) },
                            set: { engine.draftSettings.doubleClickMs = Int($0.rounded()) }
                        ),
                        in: 180...500,
                        step: 10
                    )
                    .tint(ZunePalette.magenta)

                    Text("\(engine.draftSettings.doubleClickMs) ms")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 64, alignment: .trailing)
                }

                HStack(spacing: 18) {
                    Text(lang == .zh ? "长按触发阈值" : "Long-Press Hold Time")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 130, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { Double(engine.draftSettings.longPressMs) },
                            set: { engine.draftSettings.longPressMs = Int($0.rounded()) }
                        ),
                        in: 300...1000,
                        step: 20
                    )
                    .tint(ZunePalette.orange)

                    Text("\(engine.draftSettings.longPressMs) ms")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 64, alignment: .trailing)
                }
            }
            .padding(12)
            .background(palette.bgCard)
            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

            HStack(alignment: .top, spacing: 12) {
                // Startup Settings
                VStack(alignment: .leading, spacing: 8) {
                    Text(lang == .zh ? "启动与设备 // SYSTEM" : "STARTUP & USB HID")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(ZunePalette.orange)

                    Toggle(isOn: $engine.draftSettings.launchAtLogin) {
                        Text(lang == .zh ? "登录 macOS 时自动启动" : "Launch at login")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textPrimary)
                    }
                    .toggleStyle(.checkbox)

                    Toggle(isOn: $engine.draftSettings.startMinimized) {
                        Text(lang == .zh ? "开机静默驻留右上角菜单栏" : "Start minimized to Menu Bar")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textPrimary)
                    }
                    .toggleStyle(.checkbox)

                    Text(String(format: "USB VID: 0x%04X  PID: 0x%04X",
                                engine.draftSettings.vendorID, engine.draftSettings.productID))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(palette.textSecondary)
                        .padding(.top, 2)
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                .background(palette.bgCard)
                .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

                // Strict Zero-Voice Privacy Architecture Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 11))
                            .foregroundColor(ZunePalette.magenta)
                        Text(lang == .zh ? "隐私与零语音存储声明" : "ZERO-VOICE PRIVACY")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.2)
                            .foregroundColor(ZunePalette.magenta)
                    }

                    Text(lang == .zh
                         ? "本程序仅作为纯硬件按键重映射设置工具：\n• 不申请麦克风权限，不链接任何音频采集库\n• 不发起任何网络请求，不读取剪贴板\n• 本地仅保存按键映射配置，绝不接触、记录或存储任何语音及对话内容。"
                         : "Pure hardware HID button mapper:\n• Zero microphone permission or audio APIs\n• Zero network requests or clipboard access\n• Stores only button mappings; never accesses or stores any voice or chat content.")
                        .font(.system(size: 11))
                        .lineSpacing(2)
                        .foregroundColor(palette.textSecondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                .background(palette.bgCard)
                .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Explicit Save Action Bar (Always Visible at Bottom)

    private var saveFooterBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.border)
                .frame(height: 1)

            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundColor(palette.textDim)
                    Text(lang == .zh
                         ? "纯按键映射工具 · 不接触或存储任何语音内容"
                         : "Pure HID Mapper · Never accesses or stores any voice content")
                        .font(.system(size: 11))
                        .foregroundColor(palette.textSecondary)
                }

                Spacer()

                if engine.saveConfirmationFlash {
                    Text(lang == .zh ? "✓ 设置已保存生效" : "✓ SETTINGS SAVED")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(ZunePalette.magenta)
                } else if engine.hasUnsavedChanges {
                    Text(lang == .zh ? "● 有未保存的修改" : "● UNSAVED CHANGES")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(ZunePalette.orange)

                    Button {
                        engine.revertDraftSettings()
                    } label: {
                        Text(lang == .zh ? "还原" : "REVERT")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                            .foregroundColor(palette.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(palette.bgCard)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    engine.saveDraftSettings()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.square.fill")
                            .font(.system(size: 11))
                        Text(lang == .zh ? "保存设置" : "SAVE SETTINGS")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.8)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(
                        engine.hasUnsavedChanges
                            ? AnyShapeStyle(ZunePalette.twistGradient)
                            : AnyShapeStyle(ZunePalette.magenta.opacity(0.82))
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 10)
            .background(palette.bgFooter)
        }
    }
}

// MARK: - Pure SwiftUI Zune Popover Dropdown

struct ZuneDropdownSelect<Option: Identifiable & Equatable>: View {
    let dropdownID: String
    @Binding var openDropdownID: String?
    let currentTitle: String
    let options: [Option]
    let selected: Option
    let palette: ZunePalette
    let optionTitle: (Option) -> String
    let width: CGFloat?
    let onSelect: (Option) -> Void

    private var isOpen: Bool { openDropdownID == dropdownID }

    var body: some View {
        Button {
            openDropdownID = isOpen ? nil : dropdownID
        } label: {
            HStack(spacing: 6) {
                Text(currentTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("▾")
                    .font(.system(size: 10))
                    .foregroundColor(isOpen ? ZunePalette.magenta : palette.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(width: width)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .background(palette.bgInput)
            .overlay(
                Rectangle()
                    .stroke(isOpen ? ZunePalette.magenta : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .popover(
            isPresented: Binding(
                get: { openDropdownID == dropdownID },
                set: { shown in
                    if !shown && openDropdownID == dropdownID {
                        openDropdownID = nil
                    }
                }
            ),
            arrowEdge: .bottom
        ) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(options) { item in
                    let active = (item == selected)
                    Button {
                        onSelect(item)
                        openDropdownID = nil
                    } label: {
                        HStack(spacing: 8) {
                            Rectangle()
                                .fill(active ? AnyShapeStyle(ZunePalette.twistGradient) : AnyShapeStyle(Color.clear))
                                .frame(width: 3, height: 16)

                            Text(optionTitle(item))
                                .font(.system(size: 12, weight: active ? .semibold : .regular))
                                .foregroundColor(active ? palette.textPrimary : palette.textSecondary)

                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(minWidth: 250, alignment: .leading)
                        .background(active ? palette.bgInput : Color.clear)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .background(palette.bgCard)
        }
    }
}

// MARK: - Individual Gesture Mapping Card

struct ZuneGestureCard: View {
    let gesture: GestureKind
    @Binding var binding: ButtonActionBinding
    @Binding var openDropdownID: String?
    let lang: UILanguage
    let palette: ZunePalette
    let isPulsing: Bool
    let isRecordingShortcut: Bool
    let onToggleRecord: () -> Void
    let onTest: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(isPulsing
                      ? AnyShapeStyle(ZunePalette.twistGradient)
                      : AnyShapeStyle(palette.border.opacity(2.0)))
                .frame(width: isPulsing ? 5 : 3)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(gesture.indexTag()) // \(gesture.zuneCode())")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.4)
                            .foregroundColor(isPulsing ? ZunePalette.orange : ZunePalette.magenta)

                        Text(gesture.localizedTitle(lang))
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                    }
                    .frame(width: 132, alignment: .leading)

                    // Category Selector
                    ZuneDropdownSelect(
                        dropdownID: "\(gesture.rawValue)_cat",
                        openDropdownID: $openDropdownID,
                        currentTitle: binding.category.localizedTitle(lang),
                        options: ActionCategory.allCases,
                        selected: binding.category,
                        palette: palette,
                        optionTitle: { $0.localizedTitle(lang) },
                        width: 152,
                        onSelect: { binding.category = $0 }
                    )

                    // Inline Detail Control
                    detailConfigurationView
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Test Draft Action Button
                    Button(action: onTest) {
                        Text(lang == .zh ? "测试 ▶" : "TEST ▶")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundColor(isPulsing ? .white : palette.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(isPulsing ? AnyShapeStyle(ZunePalette.twistGradient) : AnyShapeStyle(palette.bgInput))
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(height: 82)
        .background(isPulsing ? palette.bgCardActive : palette.bgCard)
        .overlay(
            Rectangle()
                .stroke(isPulsing ? ZunePalette.magenta.opacity(0.75) : palette.border, lineWidth: 1)
        )
        .animation(.easeOut(duration: 0.15), value: isPulsing)
    }

    @ViewBuilder
    private var detailConfigurationView: some View {
        switch binding.category {
        case .media:
            ZuneDropdownSelect(
                dropdownID: "\(gesture.rawValue)_media",
                openDropdownID: $openDropdownID,
                currentTitle: binding.mediaKind.localizedTitle(lang),
                options: MediaActionKind.allCases,
                selected: binding.mediaKind,
                palette: palette,
                optionTitle: { $0.localizedTitle(lang) },
                width: nil,
                onSelect: { binding.mediaKind = $0 }
            )

        case .aiPreset:
            ZuneDropdownSelect(
                dropdownID: "\(gesture.rawValue)_ai",
                openDropdownID: $openDropdownID,
                currentTitle: binding.aiPreset.localizedTitle(lang),
                options: AIPresetKind.allCases,
                selected: binding.aiPreset,
                palette: palette,
                optionTitle: { $0.localizedTitle(lang) },
                width: nil,
                onSelect: { binding.aiPreset = $0 }
            )

        case .launchApp:
            HStack(spacing: 8) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: binding.appPath))
                    .resizable()
                    .frame(width: 20, height: 20)

                Text(binding.appName.isEmpty ? "App" : binding.appName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Button {
                    pickApplication()
                } label: {
                    Text(lang == .zh ? "选择程序..." : "CHOOSE...")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(ZunePalette.magenta)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(palette.bgCard)
                        .overlay(Rectangle().stroke(ZunePalette.magenta.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(palette.bgInput)
            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

        case .shortcut:
            ShortcutRecorderButton(
                shortcut: binding.shortcut,
                isRecording: isRecordingShortcut,
                lang: lang,
                palette: palette,
                onToggle: onToggleRecord
            )

        case .openURL:
            TextField(
                lang == .zh ? "输入 URL 或 shortcuts://..." : "https:// or shortcuts://...",
                text: $binding.urlString
            )
            .textFieldStyle(.plain)
            .font(.system(size: 11, design: .monospaced))
            .foregroundColor(palette.textPrimary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(palette.bgInput)
            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

        case .disabled:
            Text(lang == .zh ? "此动作当前不触发任何操作" : "No action bound")
                .font(.system(size: 11))
                .foregroundColor(palette.textDim)
                .padding(.leading, 4)
        }
    }

    private func pickApplication() {
        let panel = NSOpenPanel()
        panel.title = lang == .zh ? "选择要唤起的 macOS 应用程序" : "Choose Application"
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.application]
        if panel.runModal() == .OK, let url = panel.url {
            binding.appPath = url.path
            binding.appName = FileManager.default.displayName(atPath: url.path)
                .replacingOccurrences(of: ".app", with: "")
        }
    }
}

// MARK: - Interactive Shortcut Recorder Button

struct ShortcutRecorderButton: View {
    let shortcut: RecordedShortcut
    let isRecording: Bool
    let lang: UILanguage
    let palette: ZunePalette
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Circle()
                    .fill(isRecording ? ZunePalette.magenta : palette.textDim)
                    .frame(width: 6, height: 6)

                Text(isRecording
                     ? (lang == .zh ? "请按下组合键 (Esc 取消)..." : "PRESS SHORTCUT (ESC CANCEL)...")
                     : shortcut.displayString)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)

                Spacer()

                Text(isRecording ? "REC" : (lang == .zh ? "录制" : "RECORD"))
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(isRecording ? ZunePalette.magenta : palette.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isRecording ? ZunePalette.magenta.opacity(0.18) : palette.bgInput)
            .overlay(
                Rectangle()
                    .stroke(isRecording ? ZunePalette.magenta : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
