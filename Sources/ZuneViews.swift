import SwiftUI
import AppKit

// MARK: - Dynamic Zune Theme Palette (Obsidian Dark & Ceramic Light)

struct ZunePalette {
    let isDark: Bool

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
            ? Color(red: 0.067, green: 0.067, blue: 0.075) // #111113
            : Color(red: 0.957, green: 0.953, blue: 0.965) // #F4F3F6
    }

    var bgCard: Color {
        isDark
            ? Color(red: 0.106, green: 0.106, blue: 0.122) // #1B1B1F
            : Color.white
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
        isDark ? Color.white : Color(red: 0.078, green: 0.078, blue: 0.094)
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
        case (.hardware, .zh): return "参数 · MCP · 隐私"
        case (.hardware, .en): return "settings & mcp"
        }
    }
}

// MARK: - Root Zune Deck View (Compact Non-Fullscreen 740x540)

struct ZuneDeckView: View {
    @ObservedObject var engine: HandsetEngine

    private var lang: UILanguage { engine.language }
    private var palette: ZunePalette { ZunePalette(isDark: engine.theme == .dark) }
    private var selectedTab: ZunePivotTab {
        ZunePivotTab(rawValue: engine.selectedTabRaw) ?? .controls
    }

    var body: some View {
        ZStack(alignment: .leading) {
            palette.bgPrimary.ignoresSafeArea()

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

            Rectangle()
                .fill(ZunePalette.verticalSpineGradient)
                .frame(width: 4)
                .ignoresSafeArea()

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
                        hardwareAndMCPSection
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 10)

                saveFooterBar
            }
            .padding(.leading, 4)
        }
        .frame(width: 740, height: 540)
        .preferredColorScheme(engine.theme == .dark ? .dark : .light)
    }

    // MARK: - Header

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
                } else {
                    updateHeaderBadge
                }
            }
        }
    }

    @ViewBuilder
    private var updateHeaderBadge: some View {
        switch engine.updater.state {
        case .available(let version, _, _):
            Button {
                engine.updater.downloadAndInstallUpdate()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 10))
                    Text(lang == .zh ? "发现新版本 v\(version) · 一键更新并重启" : "UPDATE v\(version) · INSTALL & RELAUNCH")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(ZunePalette.twistGradient)
            }
            .buttonStyle(.plain)
        case .downloading(let version):
            Text(lang == .zh ? "⬇ 正在下载 v\(version)..." : "⬇ DOWNLOADING v\(version)...")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(ZunePalette.magenta)
        case .installing(let version):
            Text(lang == .zh ? "⚙ 正在安装 v\(version) 并重启..." : "⚙ INSTALLING v\(version)...")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(ZunePalette.orange)
        default:
            EmptyView()
        }
    }

    private var updateButtonTitle: String {
        switch engine.updater.state {
        case .checking:
            return lang == .zh ? "检查中..." : "CHECKING..."
        case .upToDate(let v):
            return lang == .zh ? "✓ 已是最新 v\(v)" : "✓ UP TO DATE v\(v)"
        case .available(let v, _, _):
            return lang == .zh ? "⬆ 一键更新 v\(v)" : "⬆ INSTALL v\(v)"
        case .downloading(let v):
            return lang == .zh ? "下载 v\(v)..." : "DOWNLOADING..."
        case .installing:
            return lang == .zh ? "正在安装..." : "INSTALLING..."
        case .error:
            return lang == .zh ? "重试检查更新" : "RETRY UPDATE"
        case .idle:
            return lang == .zh ? "检查更新 (v\(engine.updater.currentVersion))" : "CHECK UPDATES (v\(engine.updater.currentVersion))"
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
                            .font(.system(size: lang == .en ? 18 : 15, weight: isSelected ? .semibold : .light))
                            .tracking(lang == .en ? -0.3 : 0.4)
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

    // MARK: - Tab 1: Two-Column Agent / App + Action Mapping

    private var controlsSection: some View {
        VStack(spacing: 8) {
            // Column headers so Agent vs Action separation is immediately obvious
            HStack(spacing: 12) {
                Text(lang == .zh ? "触发手势" : "GESTURE")
                    .frame(width: 126, alignment: .leading)
                Text(lang == .zh ? "1. 选择 Agent / 应用" : "1. TARGET AGENT / APP")
                    .frame(width: 162, alignment: .leading)
                Text(lang == .zh ? "2. 选择对应功能" : "2. FEATURE / ACTION")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(lang == .zh ? "试运行" : "TEST")
                    .frame(width: 64, alignment: .center)
            }
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundColor(palette.textDim)
            .padding(.horizontal, 17)

            ZuneGestureCard(
                gesture: .singlePress,
                binding: $engine.draftSettings.singlePress,
                openDropdownID: $engine.openDropdownID,
                lang: lang,
                palette: palette,
                isPulsing: engine.activePulseGesture == .singlePress,
                isRecordingShortcut: engine.recordingGesture == .singlePress,
                chatterflyHint: chatterflyHint(for: engine.draftSettings.singlePress),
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
                chatterflyHint: chatterflyHint(for: engine.draftSettings.doublePress),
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
                chatterflyHint: chatterflyHint(for: engine.draftSettings.longPress),
                onToggleRecord: { engine.toggleRecordingShortcut(for: .longPress) },
                onTest: { engine.testDraftGesture(.longPress) }
            )
        }
    }

    private func chatterflyHint(for binding: ButtonActionBinding) -> String? {
        guard binding.target == .chatterfly else { return nil }
        switch binding.action {
        case .chatterflyVoice, .chatterflyVoiceCommand, .chatterflyTranslate:
            return engine.chatterflyShortcutSummary(for: binding.action, lang: lang)
        default:
            return nil
        }
    }

    // MARK: - Tab 2: Quick Presets

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang == .zh
                 ? "点击预设可载入到编辑区，确认无误后点击右下角「保存设置」即可生效："
                 : "SELECT A PROFILE TO LOAD INTO DRAFT, THEN CLICK SAVE BELOW TO APPLY:")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(palette.textSecondary)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    presetTile(
                        id: "classic_audio",
                        code: "01 // DEFAULT AUDIO",
                        title: lang == .zh ? "经典音乐线控（默认）" : "Classic Music Control",
                        desc: lang == .zh
                            ? "单击：音乐与媒体 · 播放/暂停\n双击：音乐与媒体 · 下一首\n长按：Apple Siri · 唤醒"
                            : "Single: Media · Play / Pause\nDouble: Media · Next Track\nLong: Apple Siri"
                    )

                    presetTile(
                        id: "chatterfly_voice",
                        code: "02 // CHATTERFLY VOICE IME",
                        title: lang == .zh ? "Chatterfly 语音输入法" : "Chatterfly Voice IME",
                        desc: lang == .zh
                            ? "单击：Chatterfly · 全局语音输入\n双击：Chatterfly · AI 语音指令\n长按：音乐与媒体 · 播放/暂停"
                            : "Single: Chatterfly · Voice Dictation\nDouble: Chatterfly · AI Voice Command\nLong: Media · Play / Pause"
                    )

                    presetTile(
                        id: "chatgpt_typeless",
                        code: "03 // CHATGPT + TYPELESS",
                        title: lang == .zh ? "ChatGPT 语音 + Typeless" : "ChatGPT + Typeless",
                        desc: lang == .zh
                            ? "单击：ChatGPT · 当前对话语音输入 (⌘⇧D)\n双击：Typeless · 免提语音听写\n长按：ChatGPT · 唤起新的语音聊天 (⌃⇧V)"
                            : "Single: ChatGPT · Dictate Current (⌘⇧D)\nDouble: Typeless · Dictation\nLong: ChatGPT · New Voice Chat (⌃⇧V)"
                    )

                    presetTile(
                        id: "chatgpt_all_three",
                        code: "04 // CHATGPT VOICE SUITE",
                        title: lang == .zh ? "ChatGPT 语音三模式" : "ChatGPT Voice Suite",
                        desc: lang == .zh
                            ? "单击：ChatGPT · 当前对话语音输入 (⌘⇧D)\n双击：ChatGPT · 唤起新的语音聊天 (⌃⇧V)\n长按：ChatGPT · 顶部刘海悬浮语音 (⌥V)"
                            : "Single: ChatGPT · Dictate Current (⌘⇧D)\nDouble: ChatGPT · New Voice Chat (⌃⇧V)\nLong: ChatGPT · Notch Voice (⌥V)"
                    )

                    presetTile(
                        id: "multi_agent",
                        code: "05 // MULTI-AGENT WORKBENCH",
                        title: lang == .zh ? "多 Agent 协同工作台" : "Multi-Agent Workbench",
                        desc: lang == .zh
                            ? "单击：ChatGPT · 当前对话语音输入 (⌘⇧D)\n双击：Claude · 聚焦并新建对话\n长按：Cursor · 打开 Agent 面板 (⌘I)"
                            : "Single: ChatGPT · Dictate Current\nDouble: Claude · New Chat\nLong: Cursor · Agent Panel (⌘I)"
                    )
                }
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
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(palette.bgCard)
            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tab 3: Hardware, MCP Server Integration & Zero-Voice Privacy

    private var hardwareAndMCPSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Timing Sliders
            VStack(alignment: .leading, spacing: 8) {
                Text(lang == .zh ? "按键手感参数 // TIMING" : "BUTTON TIMING // THRESHOLDS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundColor(ZunePalette.magenta)

                HStack(spacing: 16) {
                    Text(lang == .zh ? "双击判定间隔" : "Double-Press Window")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 126, alignment: .leading)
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
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 58, alignment: .trailing)
                }

                HStack(spacing: 16) {
                    Text(lang == .zh ? "长按触发阈值" : "Long-Press Hold Time")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 126, alignment: .leading)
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
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 58, alignment: .trailing)
                }
            }
            .padding(11)
            .background(palette.bgCard)
            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

            HStack(alignment: .top, spacing: 10) {
                // MCP Integration Card
                VStack(alignment: .leading, spacing: 6) {
                    Text(lang == .zh ? "MCP 协议接入 // AGENT CONTROL" : "MCP SERVER // AGENT CONTROL")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(ZunePalette.orange)

                    Text(lang == .zh
                         ? "支持在 Claude / Cursor / Antigravity / Codex 中通过标准 MCP 协议读取或修改话筒按键配置，修改后本窗口自动实时热加载。"
                         : "Connect via stdio MCP (`mcp/popphone_mcp.py`) in Claude, Cursor, Antigravity, or Codex to inspect and configure handset mappings with live hot-reload.")
                        .font(.system(size: 11))
                        .lineSpacing(2)
                        .foregroundColor(palette.textSecondary)

                    HStack(spacing: 10) {
                        Button {
                            engine.copyMCPConfigSnippet()
                        } label: {
                            Text(engine.mcpCopiedFlash
                                 ? (lang == .zh ? "✓ 已复制 MCP 配置" : "✓ COPIED MCP JSON")
                                 : (lang == .zh ? "复制 MCP 配置" : "COPY MCP JSON"))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ZunePalette.twistGradient)
                        }
                        .buttonStyle(.plain)

                        Button {
                            if case .available = engine.updater.state {
                                engine.updater.downloadAndInstallUpdate()
                            } else {
                                engine.updater.checkForUpdates(manual: true)
                            }
                        } label: {
                            Text(updateButtonTitle)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(palette.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(palette.bgInput)
                                .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)

                    HStack(spacing: 14) {
                        Toggle(isOn: $engine.draftSettings.launchAtLogin) {
                            Text(lang == .zh ? "开机自启" : "Auto-Start")
                                .font(.system(size: 11))
                                .foregroundColor(palette.textPrimary)
                        }
                        .toggleStyle(.checkbox)

                        Toggle(isOn: $engine.draftSettings.autoCheckUpdates) {
                            Text(lang == .zh ? "自动检查更新" : "Auto-Check Updates")
                                .font(.system(size: 11))
                                .foregroundColor(palette.textPrimary)
                        }
                        .toggleStyle(.checkbox)
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
                .background(palette.bgCard)
                .overlay(Rectangle().stroke(palette.border, lineWidth: 1))

                // Strict Zero-Voice Privacy Card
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
                         ? "本程序及 MCP 服务仅用于硬件按键映射设置：\n• 不申请麦克风权限，不链接任何音频采集库\n• 除可选的版本更新检查外零网络请求，绝不接触或存储任何语音与对话内容\n• 仅限个人学习与非商业使用（禁止商用）。"
                         : "Pure HID button mapper & MCP config tool:\n• Zero microphone permission or audio APIs\n• Optional GitHub Release check only; never accesses or stores any voice/chat data\n• Personal & Non-Commercial use only.")
                        .font(.system(size: 11))
                        .lineSpacing(2)
                        .foregroundColor(palette.textSecondary)
                }
                .padding(11)
                .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
                .background(palette.bgCard)
                .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
            }
        }
    }

    // MARK: - Explicit Save Action Bar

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
                         ? "纯按键映射工具 · 不接触或存储任何语音内容 · 不可商用"
                         : "Pure HID Mapper · Zero Voice Storage · Non-Commercial")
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
                        .padding(.vertical, 5)
                        .frame(minWidth: 230, alignment: .leading)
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

// MARK: - Individual Gesture Mapping Card (Split: Dropdown 1 = Agent/App, Dropdown 2 = Feature Action)

struct ZuneGestureCard: View {
    let gesture: GestureKind
    @Binding var binding: ButtonActionBinding
    @Binding var openDropdownID: String?
    let lang: UILanguage
    let palette: ZunePalette
    let isPulsing: Bool
    let isRecordingShortcut: Bool
    let chatterflyHint: String?
    let onToggleRecord: () -> Void
    let onTest: () -> Void

    private var needsExtraRow: Bool {
        binding.target == .customApp || binding.action.needsShortcutRecorder || binding.action.needsURLField || chatterflyHint != nil
    }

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
                            .tracking(1.3)
                            .foregroundColor(isPulsing ? ZunePalette.orange : ZunePalette.magenta)

                        Text(gesture.localizedTitle(lang))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                    }
                    .frame(width: 126, alignment: .leading)

                    // Dropdown 1: Target Agent / App
                    ZuneDropdownSelect(
                        dropdownID: "\(gesture.rawValue)_target",
                        openDropdownID: $openDropdownID,
                        currentTitle: binding.target.localizedTitle(lang),
                        options: TargetAgentApp.allCases,
                        selected: binding.target,
                        palette: palette,
                        optionTitle: { $0.localizedTitle(lang) },
                        width: 162,
                        onSelect: { newTarget in
                            binding.target = newTarget
                            if !newTarget.availableActions.contains(binding.action) {
                                binding.action = newTarget.defaultAction
                            }
                        }
                    )

                    // Dropdown 2: Feature Action for selected Agent / App
                    ZuneDropdownSelect(
                        dropdownID: "\(gesture.rawValue)_action",
                        openDropdownID: $openDropdownID,
                        currentTitle: binding.action.localizedTitle(lang),
                        options: binding.target.availableActions,
                        selected: binding.action,
                        palette: palette,
                        optionTitle: { $0.localizedTitle(lang) },
                        width: nil,
                        onSelect: { binding.action = $0 }
                    )

                    // Test Draft Action Button
                    Button(action: onTest) {
                        Text(lang == .zh ? "测试 ▶" : "TEST ▶")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundColor(isPulsing ? .white : palette.textPrimary)
                            .frame(width: 64)
                            .padding(.vertical, 7)
                            .background(isPulsing ? AnyShapeStyle(ZunePalette.twistGradient) : AnyShapeStyle(palette.bgInput))
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                // Optional inline secondary row for Custom App picker / Shortcut Recorder / URL Field
                if needsExtraRow {
                    HStack(spacing: 10) {
                        Spacer().frame(width: 126)

                        if binding.target == .customApp {
                            HStack(spacing: 8) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: binding.customAppPath))
                                    .resizable()
                                    .frame(width: 18, height: 18)
                                Text(binding.customAppName.isEmpty ? "App" : binding.customAppName)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(palette.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Button {
                                    pickApplication()
                                } label: {
                                    Text(lang == .zh ? "选择 .app..." : "CHOOSE .APP...")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(ZunePalette.magenta)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(palette.bgCard)
                                        .overlay(Rectangle().stroke(ZunePalette.magenta.opacity(0.45), lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(palette.bgInput)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                        }

                        if binding.action.needsShortcutRecorder {
                            ShortcutRecorderButton(
                                shortcut: binding.shortcut,
                                isRecording: isRecordingShortcut,
                                lang: lang,
                                palette: palette,
                                onToggle: onToggleRecord
                            )
                        }

                        if let hint = chatterflyHint {
                            Text("⚡ \(hint)")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(ZunePalette.orange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(palette.bgInput)
                                .overlay(Rectangle().stroke(ZunePalette.orange.opacity(0.35), lineWidth: 1))
                            Spacer()
                        }

                        if binding.action.needsURLField {
                            TextField(
                                lang == .zh ? "输入 URL 或 shortcuts://run-shortcut?name=..." : "https:// or shortcuts://...",
                                text: $binding.urlString
                            )
                            .textFieldStyle(.plain)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(palette.bgInput)
                            .overlay(Rectangle().stroke(palette.border, lineWidth: 1))
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(minHeight: needsExtraRow ? 98 : 76)
        .background(isPulsing ? palette.bgCardActive : palette.bgCard)
        .overlay(
            Rectangle()
                .stroke(isPulsing ? ZunePalette.magenta.opacity(0.75) : palette.border, lineWidth: 1)
        )
        .animation(.easeOut(duration: 0.15), value: isPulsing)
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
            binding.customAppPath = url.path
            binding.customAppName = FileManager.default.displayName(atPath: url.path)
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
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)

                Spacer()

                Text(isRecording ? "REC" : (lang == .zh ? "录制快捷键" : "RECORD"))
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(isRecording ? ZunePalette.magenta : palette.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(isRecording ? ZunePalette.magenta.opacity(0.18) : palette.bgInput)
            .overlay(
                Rectangle()
                    .stroke(isRecording ? ZunePalette.magenta : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
