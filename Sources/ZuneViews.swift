import SwiftUI
import AppKit

// MARK: - Zune Design Tokens

enum ZuneTheme {
    static let bgPrimary   = Color(red: 0.067, green: 0.067, blue: 0.075) // #111113
    static let bgCard      = Color(red: 0.106, green: 0.106, blue: 0.122) // #1B1B1F
    static let bgCardHover = Color(red: 0.137, green: 0.137, blue: 0.157) // #232328
    static let bgInput     = Color(red: 0.145, green: 0.145, blue: 0.168) // #25252B
    static let border      = Color.white.opacity(0.09)
    static let textPrimary = Color.white
    static let textMuted   = Color.white.opacity(0.45)
    static let textDim     = Color.white.opacity(0.28)

    static let magenta     = Color(red: 0.925, green: 0.000, blue: 0.549) // #EC008C
    static let orange      = Color(red: 0.949, green: 0.396, blue: 0.133) // #F26522

    static var twistGradient: LinearGradient {
        LinearGradient(
            colors: [magenta, orange],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var verticalSpineGradient: LinearGradient {
        LinearGradient(
            colors: [magenta, orange],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

enum ZunePivotTab: String, CaseIterable, Identifiable {
    case controls = "controls"
    case presets  = "presets"
    case hardware = "hardware"
    case monitor  = "monitor"

    var id: String { rawValue }

    func label(_ lang: UILanguage) -> String {
        switch (self, lang) {
        case (.controls, .zh): return "按键映射"
        case (.controls, .en): return "controls"
        case (.presets, .zh):  return "快捷预设"
        case (.presets, .en):  return "presets"
        case (.hardware, .zh): return "设备与参数"
        case (.hardware, .en): return "hardware"
        case (.monitor, .zh):  return "实时信号"
        case (.monitor, .en):  return "monitor"
        }
    }
}

// MARK: - Root Zune Deck View (Compact Non-Fullscreen 690x490)

struct ZuneDeckView: View {
    @ObservedObject var engine: HandsetEngine

    private var selectedTab: ZunePivotTab {
        ZunePivotTab(rawValue: engine.selectedTabRaw) ?? .controls
    }

    private var lang: UILanguage { engine.config.language }

    var body: some View {
        ZStack(alignment: .leading) {
            // Deep matte obsidian background
            ZuneTheme.bgPrimary.ignoresSafeArea()

            // Subtle Zune ambient corner glow
            RadialGradient(
                colors: [ZuneTheme.magenta.opacity(0.14), ZuneTheme.orange.opacity(0.05), .clear],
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
                        .font(.system(size: 138, weight: .ultraLight, design: .default))
                        .tracking(-6)
                        .foregroundColor(.white.opacity(0.03))
                        .offset(x: 18, y: 26)
                }
            }
            .allowsHitTesting(false)

            // Signature 4px Zune magenta-to-orange left spine
            Rectangle()
                .fill(ZuneTheme.verticalSpineGradient)
                .frame(width: 4)
                .ignoresSafeArea()

            // Main content column
            VStack(alignment: .leading, spacing: 0) {
                headerSection
                    .padding(.top, 30)
                    .padding(.horizontal, 28)

                pivotBarSection
                    .padding(.top, 14)
                    .padding(.horizontal, 28)

                Rectangle()
                    .fill(ZuneTheme.border)
                    .frame(height: 1)
                    .padding(.top, 10)
                    .padding(.horizontal, 28)

                // Active Tab Body
                Group {
                    switch selectedTab {
                    case .controls:
                        controlsSection
                    case .presets:
                        presetsSection
                    case .hardware:
                        hardwareSection
                    case .monitor:
                        monitorSection
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 28)
                .padding(.top, 14)
                .padding(.bottom, 12)

                footerBar
                    .padding(.horizontal, 28)
                    .padding(.bottom, 12)
            }
            .padding(.leading, 4)
        }
        .frame(width: 690, height: 495)
        .preferredColorScheme(.dark)
    }

    // MARK: - Zune Header

    private var headerSection: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("pop phone")
                    .font(.system(size: 38, weight: .ultraLight))
                    .tracking(-1.4)
                    .foregroundColor(ZuneTheme.textPrimary)

                HStack(spacing: 8) {
                    Rectangle()
                        .fill(engine.isHandsetConnected ? AnyShapeStyle(ZuneTheme.twistGradient) : AnyShapeStyle(Color.white.opacity(0.25)))
                        .frame(width: 7, height: 7)

                    Text(statusHeadlineText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundColor(engine.isHandsetConnected ? .white.opacity(0.85) : ZuneTheme.textMuted)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 8) {
                // Language switcher [ 中文 | EN ]
                HStack(spacing: 0) {
                    ForEach(UILanguage.allCases, id: \.rawValue) { item in
                        Button {
                            engine.config.language = item
                        } label: {
                            Text(item == .zh ? "中文" : "EN")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(1.0)
                                .foregroundColor(lang == item ? .white : ZuneTheme.textMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(lang == item ? AnyShapeStyle(ZuneTheme.twistGradient) : AnyShapeStyle(ZuneTheme.bgCard))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))

                if !engine.isAccessibilityGranted {
                    Button {
                        engine.requestAccessibilityPermission()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 9))
                            Text(lang == .zh ? "开启辅助功能权限" : "GRANT ACCESSIBILITY")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(ZuneTheme.orange.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var statusHeadlineText: String {
        let hexVID = String(format: "%04X", engine.config.vendorID)
        let hexPID = String(format: "%04X", engine.config.productID)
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
        HStack(spacing: 24) {
            ForEach(ZunePivotTab.allCases) { tab in
                let isSelected = (selectedTab == tab)
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        engine.selectedTabRaw = tab.rawValue
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tab.label(lang))
                            .font(.system(size: lang == .en ? 20 : 16, weight: isSelected ? .medium : .light))
                            .tracking(lang == .en ? -0.5 : 0.5)
                            .foregroundColor(isSelected ? .white : ZuneTheme.textDim)

                        Rectangle()
                            .fill(isSelected ? AnyShapeStyle(ZuneTheme.twistGradient) : AnyShapeStyle(Color.clear))
                            .frame(width: 24, height: 2)
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    // MARK: - Tab 1: Controls (Single / Double / Long Press)

    private var controlsSection: some View {
        VStack(spacing: 10) {
            ZuneGestureCard(
                gesture: .singlePress,
                binding: $engine.config.singlePress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                isPulsing: engine.activePulseGesture == .singlePress,
                isRecordingShortcut: engine.recordingGesture == .singlePress,
                onToggleRecord: { engine.toggleRecordingShortcut(for: .singlePress) },
                onTest: { engine.fireGesture(.singlePress) }
            )

            ZuneGestureCard(
                gesture: .doublePress,
                binding: $engine.config.doublePress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                isPulsing: engine.activePulseGesture == .doublePress,
                isRecordingShortcut: engine.recordingGesture == .doublePress,
                onToggleRecord: { engine.toggleRecordingShortcut(for: .doublePress) },
                onTest: { engine.fireGesture(.doublePress) }
            )

            ZuneGestureCard(
                gesture: .longPress,
                binding: $engine.config.longPress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                isPulsing: engine.activePulseGesture == .longPress,
                isRecordingShortcut: engine.recordingGesture == .longPress,
                onToggleRecord: { engine.toggleRecordingShortcut(for: .longPress) },
                onTest: { engine.fireGesture(.longPress) }
            )
        }
    }

    // MARK: - Tab 2: Quick Presets

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang == .zh ? "一键套用预设方案（套用后仍可在「按键映射」中单独微调）：" : "SELECT A QUICK PROFILE (CUSTOMIZABLE ANYTIME IN CONTROLS):")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.6)
                .foregroundColor(ZuneTheme.textMuted)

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
                    code: "02 // AI VOICE DUO",
                    title: lang == .zh ? "ChatGPT + Typeless 双修" : "ChatGPT + Typeless",
                    desc: lang == .zh
                        ? "单击：ChatGPT 语音通话\n双击：Typeless 免提听写\n长按：音乐播放/暂停"
                        : "Single: ChatGPT Voice Chat\nDouble: Typeless Dictation\nLong: Play / Pause"
                )

                presetTile(
                    id: "notch_ai",
                    code: "03 // NOTCH HOTLINE",
                    title: lang == .zh ? "无感刘海 AI 电话热线" : "Notch Voice Hotline",
                    desc: lang == .zh
                        ? "单击：ChatGPT 顶部刘海语音\n双击：Typeless 免提听写\n长按：ChatGPT 主窗口语音"
                        : "Single: ChatGPT Notch Voice\nDouble: Typeless Dictation\nLong: ChatGPT Main Window"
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
            engine.applyQuickPreset(id)
            engine.selectedTabRaw = ZunePivotTab.controls.rawValue
        } label: {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(ZuneTheme.verticalSpineGradient)
                    .frame(width: 3)

                VStack(alignment: .leading, spacing: 5) {
                    Text(code)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundColor(ZuneTheme.magenta)

                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)

                    Text(desc)
                        .font(.system(size: 11))
                        .lineSpacing(2)
                        .foregroundColor(ZuneTheme.textMuted)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Spacer()
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(ZuneTheme.bgCard)
            .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab 3: Hardware & Timing

    private var hardwareSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Timing Sliders Card
            VStack(alignment: .leading, spacing: 12) {
                Text(lang == .zh ? "按键手感参数 // TIMING" : "BUTTON TIMING // THRESHOLDS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.5)
                    .foregroundColor(ZuneTheme.magenta)

                HStack(spacing: 20) {
                    Text(lang == .zh ? "双击判定窗口" : "Double-Press Window")
                        .font(.system(size: 12))
                        .foregroundColor(.white)
                        .frame(width: 140, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { Double(engine.config.doubleClickMs) },
                            set: { engine.config.doubleClickMs = Int($0.rounded()) }
                        ),
                        in: 180...500,
                        step: 10
                    )
                    .tint(ZuneTheme.magenta)

                    Text("\(engine.config.doubleClickMs) ms")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .frame(width: 68, alignment: .trailing)
                }

                HStack(spacing: 20) {
                    Text(lang == .zh ? "长按触发阈值" : "Long-Press Hold Time")
                        .font(.system(size: 12))
                        .foregroundColor(.white)
                        .frame(width: 140, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { Double(engine.config.longPressMs) },
                            set: { engine.config.longPressMs = Int($0.rounded()) }
                        ),
                        in: 300...1000,
                        step: 20
                    )
                    .tint(ZuneTheme.orange)

                    Text("\(engine.config.longPressMs) ms")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .frame(width: 68, alignment: .trailing)
                }
            }
            .padding(14)
            .background(ZuneTheme.bgCard)
            .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))

            // System & USB Device Card
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(lang == .zh ? "系统行为 // SYSTEM" : "SYSTEM // STARTUP")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundColor(ZuneTheme.orange)

                    Toggle(isOn: $engine.config.launchAtLogin) {
                        Text(lang == .zh ? "登录 macOS 时自动启动" : "Launch automatically at login")
                            .font(.system(size: 12))
                            .foregroundColor(.white)
                    }
                    .toggleStyle(.checkbox)

                    Toggle(isOn: $engine.config.startMinimized) {
                        Text(lang == .zh ? "开机静默驻留菜单栏（不弹窗）" : "Start minimized to Menu Bar")
                            .font(.system(size: 12))
                            .foregroundColor(.white)
                    }
                    .toggleStyle(.checkbox)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                .background(ZuneTheme.bgCard)
                .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))

                VStack(alignment: .leading, spacing: 10) {
                    Text(lang == .zh ? "目标设备 // USB HID" : "TARGET // USB HID")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundColor(ZuneTheme.magenta)

                    Text(String(format: "VID: 0x%04X (%d)   PID: 0x%04X (%d)",
                                engine.config.vendorID, engine.config.vendorID,
                                engine.config.productID, engine.config.productID))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(ZuneTheme.textMuted)

                    HStack(spacing: 8) {
                        Button {
                            engine.applyHidutilRemap()
                            engine.appendLog(badge: "REMAP", detail: "Manual HID remap refreshed")
                        } label: {
                            Text(lang == .zh ? "刷新驱动重映射" : "RE-APPLY HID")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.8)
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(ZuneTheme.bgInput)
                                .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        if engine.config.vendorID != 0x2D1D || engine.config.productID != 0x000F {
                            Button {
                                engine.config.vendorID = 0x2D1D
                                engine.config.productID = 0x000F
                            } label: {
                                Text("RESET POP PHONE")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(ZuneTheme.magenta)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                .background(ZuneTheme.bgCard)
                .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Tab 4: Live Monitor

    private var monitorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(lang == .zh ? "按下话筒实体键可实时查看信号识别记录：" : "PRESS HANDSET BUTTON TO INSPECT REAL-TIME GESTURE EVENTS:")
                    .font(.system(size: 11))
                    .foregroundColor(ZuneTheme.textMuted)
                Spacer()
                Button {
                    engine.logs.removeAll()
                } label: {
                    Text(lang == .zh ? "清空日志" : "CLEAR")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.0)
                        .foregroundColor(ZuneTheme.textMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(ZuneTheme.bgCard)
                        .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(engine.logs) { item in
                        HStack(spacing: 10) {
                            Text(item.timestamp)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(ZuneTheme.textDim)
                                .frame(width: 86, alignment: .leading)

                            Text(item.badge)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(ZuneTheme.magenta.opacity(0.65))
                                .frame(width: 104, alignment: .leading)

                            Text(item.detail)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.white.opacity(0.85))
                                .lineLimit(1)

                            Spacer()
                        }
                        .padding(.vertical, 4)
                        .padding(.horizontal, 8)
                        .background(ZuneTheme.bgCard)
                    }
                }
            }
            .background(Color.black.opacity(0.25))
            .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
        }
    }

    // MARK: - Footer Status Bar

    private var footerBar: some View {
        HStack {
            if let latest = engine.logs.first {
                Text("\(latest.badge) // \(latest.detail)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(ZuneTheme.textMuted)
                    .lineLimit(1)
            } else {
                Text("READY")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(ZuneTheme.textDim)
            }
            Spacer()
            Text(lang == .zh ? "关闭窗口后仍常驻右上角菜单栏 📞" : "CLOSING WINDOW KEEPS AGENT ACTIVE IN MENU BAR 📞")
                .font(.system(size: 10, weight: .medium))
                .tracking(0.5)
                .foregroundColor(ZuneTheme.textDim)
        }
    }
}

// MARK: - Individual Gesture Mapping Card

struct ZuneDropdownSelect<Option: Identifiable & Equatable>: View {
    let dropdownID: String
    @Binding var openDropdownID: String?
    let currentTitle: String
    let options: [Option]
    let selected: Option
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
                    .foregroundColor(.white)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("▾")
                    .font(.system(size: 10))
                    .foregroundColor(isOpen ? ZuneTheme.magenta : ZuneTheme.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(width: width)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .background(ZuneTheme.bgInput)
            .overlay(
                Rectangle()
                    .stroke(isOpen ? ZuneTheme.magenta : ZuneTheme.border, lineWidth: 1)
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
                                .fill(active ? AnyShapeStyle(ZuneTheme.twistGradient) : AnyShapeStyle(Color.clear))
                                .frame(width: 3, height: 16)

                            Text(optionTitle(item))
                                .font(.system(size: 12, weight: active ? .semibold : .regular))
                                .foregroundColor(active ? .white : .white.opacity(0.82))

                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(minWidth: 220, alignment: .leading)
                        .background(active ? ZuneTheme.bgInput : Color.clear)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .background(ZuneTheme.bgPrimary)
        }
    }
}

struct ZuneGestureCard: View {
    let gesture: GestureKind
    @Binding var binding: ButtonActionBinding
    @Binding var openDropdownID: String?
    let lang: UILanguage
    let isPulsing: Bool
    let isRecordingShortcut: Bool
    let onToggleRecord: () -> Void
    let onTest: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // Left accent bar (lights up brightly on physical press)
            Rectangle()
                .fill(isPulsing ? AnyShapeStyle(ZuneTheme.twistGradient) : AnyShapeStyle(Color.white.opacity(0.18)))
                .frame(width: isPulsing ? 5 : 3)

            VStack(alignment: .leading, spacing: 8) {
                // Top Row: Gesture Label + Action Category Selector + Test Button
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(gesture.indexTag()) // \(gesture.zuneCode())")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.4)
                            .foregroundColor(isPulsing ? ZuneTheme.orange : ZuneTheme.magenta)

                        Text(gesture.localizedTitle(lang))
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white)
                    }
                    .frame(width: 140, alignment: .leading)

                    // Category Selector
                    ZuneDropdownSelect(
                        dropdownID: "\(gesture.rawValue)_cat",
                        openDropdownID: $openDropdownID,
                        currentTitle: binding.category.localizedTitle(lang),
                        options: ActionCategory.allCases,
                        selected: binding.category,
                        optionTitle: { $0.localizedTitle(lang) },
                        width: 158,
                        onSelect: { binding.category = $0 }
                    )

                    // Inline Detail Control
                    detailConfigurationView
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Square Zune Test Trigger Button
                    Button(action: onTest) {
                        Text(lang == .zh ? "测试 ▶" : "TEST ▶")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(isPulsing ? AnyShapeStyle(ZuneTheme.twistGradient) : AnyShapeStyle(ZuneTheme.bgInput))
                            .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(height: 82)
        .background(isPulsing ? ZuneTheme.bgCardHover : ZuneTheme.bgCard)
        .overlay(
            Rectangle()
                .stroke(isPulsing ? ZuneTheme.magenta.opacity(0.7) : ZuneTheme.border, lineWidth: 1)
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
                    .foregroundColor(.white)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Button {
                    pickApplication()
                } label: {
                    Text(lang == .zh ? "选择程序..." : "CHOOSE...")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(ZuneTheme.magenta)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(ZuneTheme.bgInput)
                        .overlay(Rectangle().stroke(ZuneTheme.magenta.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.2))
            .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))

        case .shortcut:
            ShortcutRecorderButton(
                shortcut: binding.shortcut,
                isRecording: isRecordingShortcut,
                lang: lang,
                onToggle: onToggleRecord
            )

        case .openURL:
            TextField(
                lang == .zh ? "输入 URL 或 shortcuts://..." : "https:// or shortcuts://...",
                text: $binding.urlString
            )
            .textFieldStyle(.plain)
            .font(.system(size: 11, design: .monospaced))
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(ZuneTheme.bgInput)
            .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))

        case .disabled:
            Text(lang == .zh ? "此动作当前不触发任何操作" : "No action bound")
                .font(.system(size: 11))
                .foregroundColor(ZuneTheme.textDim)
                .padding(.leading, 4)
        }
    }

    private func zuneDropdownLabel(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer()
            Text("▾")
                .font(.system(size: 10))
                .foregroundColor(ZuneTheme.textMuted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(ZuneTheme.bgInput)
        .overlay(Rectangle().stroke(ZuneTheme.border, lineWidth: 1))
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
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Circle()
                    .fill(isRecording ? ZuneTheme.magenta : Color.white.opacity(0.35))
                    .frame(width: 6, height: 6)

                Text(isRecording
                     ? (lang == .zh ? "请按下组合键 (Esc 取消)..." : "PRESS SHORTCUT (ESC CANCEL)...")
                     : shortcut.displayString)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Spacer()

                Text(isRecording ? "REC" : (lang == .zh ? "录制" : "RECORD"))
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(isRecording ? .white : ZuneTheme.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isRecording ? ZuneTheme.magenta.opacity(0.32) : ZuneTheme.bgInput)
            .overlay(
                Rectangle()
                    .stroke(isRecording ? ZuneTheme.magenta : ZuneTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
