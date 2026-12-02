import Cocoa
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let engine = HandsetEngine()
    private var statusItem: NSStatusItem!
    private var deckWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        engine.onStateChanged = { [weak self] in
            DispatchQueue.main.async {
                self?.rebuildStatusMenu()
            }
        }
        engine.onThemeChanged = { [weak self] newTheme in
            DispatchQueue.main.async {
                self?.applyWindowAppearance(newTheme)
            }
        }
        engine.start()
        setupStatusItem()

        let launchedInBackground = CommandLine.arguments.contains("--background")
        if launchedInBackground && engine.savedSettings.startMinimized {
            NSApp.setActivationPolicy(.accessory)
        } else {
            showDeckWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showDeckWindow()
        return true
    }

    // MARK: - Compact Non-Fullscreen Zune Window (720 x 520)

    @objc func showDeckWindow() {
        NSApp.setActivationPolicy(.regular)
        if deckWindow == nil {
            let contentView = ZuneDeckView(engine: engine)
            let hosting = NSHostingController(rootView: contentView)

            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 740, height: 540),
                styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.title = "PopPhone"
            win.titleVisibility = .hidden
            win.titlebarAppearsTransparent = true
            win.isMovableByWindowBackground = true
            win.collectionBehavior = [.fullScreenNone]
            win.isReleasedWhenClosed = false
            win.delegate = self
            win.contentViewController = hosting
            win.center()
            deckWindow = win
        }

        applyWindowAppearance(engine.theme)
        deckWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func applyWindowAppearance(_ theme: UIThemeMode) {
        guard let win = deckWindow else { return }
        if theme == .dark {
            win.appearance = NSAppearance(named: .darkAqua)
            win.backgroundColor = NSColor(calibratedRed: 0.067, green: 0.067, blue: 0.075, alpha: 1.0)
        } else {
            win.appearance = NSAppearance(named: .aqua)
            win.backgroundColor = NSColor(calibratedRed: 0.957, green: 0.953, blue: 0.965, alpha: 1.0)
        }
    }

    func windowWillClose(_ notification: Notification) {
        // Revert any unsaved draft edits on close or keep clean menu-bar residency
        NSApp.setActivationPolicy(.accessory)
    }

    // MARK: - Menu Bar Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        rebuildStatusMenu()
    }

    func rebuildStatusMenu() {
        guard let statusItem = statusItem else { return }
        if let btn = statusItem.button {
            let sym = engine.isHandsetConnected ? "phone.fill" : "phone"
            if let img = NSImage(systemSymbolName: sym, accessibilityDescription: "PopPhone") {
                img.isTemplate = true
                btn.image = img
            } else {
                btn.title = "📞"
            }
        }

        let lang = engine.language
        let menu = NSMenu()

        let openItem = NSMenuItem(
            title: lang == .zh ? "打开 PopPhone 设置面板..." : "Open PopPhone Settings...",
            action: #selector(showDeckWindow),
            keyEquivalent: "o"
        )
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        let connText = engine.isHandsetConnected
            ? (lang == .zh ? "📞 \(engine.detectedProductName)：已连接" : "📞 \(engine.detectedProductName): Online")
            : (lang == .zh ? "📞 复古话筒：未连接" : "📞 Handset: Disconnected")
        let connItem = NSMenuItem(title: connText, action: nil, keyEquivalent: "")
        connItem.isEnabled = false
        menu.addItem(connItem)

        if !engine.isAccessibilityGranted {
            let permItem = NSMenuItem(
                title: lang == .zh ? "⚠️ 点击授权辅助功能权限" : "⚠️ Grant Accessibility Permission",
                action: #selector(promptAccessibility),
                keyEquivalent: ""
            )
            permItem.target = self
            menu.addItem(permItem)
        }

        menu.addItem(.separator())

        let s1 = NSMenuItem(
            title: "\(lang == .zh ? "单击" : "Single") → \(engine.savedSettings.singlePress.summaryText(lang))",
            action: #selector(testSingle),
            keyEquivalent: ""
        )
        s1.target = self
        menu.addItem(s1)

        let s2 = NSMenuItem(
            title: "\(lang == .zh ? "双击" : "Double") → \(engine.savedSettings.doublePress.summaryText(lang))",
            action: #selector(testDouble),
            keyEquivalent: ""
        )
        s2.target = self
        menu.addItem(s2)

        let s3 = NSMenuItem(
            title: "\(lang == .zh ? "长按" : "Long") → \(engine.savedSettings.longPress.summaryText(lang))",
            action: #selector(testLong),
            keyEquivalent: ""
        )
        s3.target = self
        menu.addItem(s3)

        menu.addItem(.separator())

        switch engine.updater.state {
        case .available(let ver, _, _):
            let updItem = NSMenuItem(
                title: lang == .zh ? "⬆ 发现新版本 v\(ver) — 一键更新并重启" : "⬆ Update Available v\(ver) — Install & Relaunch",
                action: #selector(installAvailableUpdate),
                keyEquivalent: ""
            )
            updItem.target = self
            menu.addItem(updItem)
        case .downloading(let ver):
            let dlItem = NSMenuItem(
                title: lang == .zh ? "⬇ 正在下载 v\(ver)..." : "⬇ Downloading v\(ver)...",
                action: nil,
                keyEquivalent: ""
            )
            dlItem.isEnabled = false
            menu.addItem(dlItem)
        default:
            let chkItem = NSMenuItem(
                title: lang == .zh ? "检查更新 (v\(engine.updater.currentVersion))..." : "Check for Updates (v\(engine.updater.currentVersion))...",
                action: #selector(checkUpdatesManually),
                keyEquivalent: ""
            )
            chkItem.target = self
            menu.addItem(chkItem)
        }

        menu.addItem(.separator())

        let restoreItem = NSMenuItem(
            title: lang == .zh ? "恢复默认媒体键并退出" : "Restore Default Media Keys & Quit",
            action: #selector(restoreAndQuit),
            keyEquivalent: ""
        )
        restoreItem.target = self
        menu.addItem(restoreItem)

        let quitItem = NSMenuItem(
            title: lang == .zh ? "退出 PopPhone" : "Quit PopPhone",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func promptAccessibility() {
        engine.requestAccessibilityPermission()
    }

    @objc private func testSingle() { engine.fireSavedGesture(.singlePress) }
    @objc private func testDouble() { engine.fireSavedGesture(.doublePress) }
    @objc private func testLong()   { engine.fireSavedGesture(.longPress) }

    @objc private func checkUpdatesManually() {
        engine.updater.checkForUpdates(manual: true)
    }

    @objc private func installAvailableUpdate() {
        engine.updater.downloadAndInstallUpdate()
    }

    @objc private func restoreAndQuit() {
        engine.stopAndRestoreDefaultMediaKeys()
        NSApp.terminate(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

@main
struct PopPhoneAppEntry {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
