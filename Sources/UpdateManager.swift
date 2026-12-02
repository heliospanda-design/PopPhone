import Cocoa
import Combine

// MARK: - GitHub Release Models

private struct GitHubReleaseAsset: Decodable {
    let name: String
    let browser_download_url: String
}

private struct GitHubReleaseResponse: Decodable {
    let tag_name: String
    let name: String?
    let html_url: String
    let assets: [GitHubReleaseAsset]
}

enum UpdateState: Equatable {
    case idle
    case checking
    case upToDate(String)
    case available(version: String, downloadURL: URL, releasePageURL: URL)
    case downloading(version: String)
    case installing(version: String)
    case error(String)
}

// MARK: - Native In-App Auto-Updater (Zero Third-Party Dependencies)

final class UpdateManager: ObservableObject {
    @Published var state: UpdateState = .idle

    private let repoOwner = "heliospanda-design"
    private let repoName = "PopPhone"
    private let expectedAssetName = "PopPhone-macOS-Universal.zip"
    private var periodicTimer: Timer?

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.4.0"
    }

    func startAutoCheckLoop(enabledProvider: @escaping () -> Bool) {
        // Initial delayed check so app startup remains instant
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
            if enabledProvider() {
                self?.checkForUpdates(manual: false)
            }
        }
        // Check once every 12 hours while running in the menu bar
        periodicTimer?.invalidate()
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 12 * 3600, repeats: true) { [weak self] _ in
            if enabledProvider() {
                self?.checkForUpdates(manual: false)
            }
        }
    }

    func checkForUpdates(manual: Bool) {
        if case .downloading = state { return }
        if case .installing = state { return }

        if manual {
            state = .checking
        }

        let apiStr = "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest"
        guard let url = URL(string: apiStr) else { return }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("PopPhone/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: req) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let error = error {
                    if manual {
                        self.state = .error("网络请求失败: \(error.localizedDescription)")
                    }
                    return
                }
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      let data = data,
                      let release = try? JSONDecoder().decode(GitHubReleaseResponse.self, from: data) else {
                    if manual {
                        self.state = .error("无法获取最新版本信息")
                    }
                    return
                }

                let latestClean = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
                if Self.isVersion(latestClean, newerThan: self.currentVersion),
                   let asset = release.assets.first(where: { $0.name == self.expectedAssetName }),
                   let dlURL = URL(string: asset.browser_download_url),
                   let pageURL = URL(string: release.html_url) {
                    self.state = .available(version: latestClean, downloadURL: dlURL, releasePageURL: pageURL)
                } else if manual {
                    self.state = .upToDate(self.currentVersion)
                }
            }
        }.resume()
    }

    func downloadAndInstallUpdate() {
        guard case let .available(version, downloadURL, _) = state else { return }
        state = .downloading(version: version)

        var req = URLRequest(url: downloadURL, timeoutInterval: 120)
        req.setValue("PopPhone/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: req) { [weak self] tempZipURL, response, error in
            guard let self = self else { return }
            if let error = error {
                DispatchQueue.main.async { self.state = .error("下载失败: \(error.localizedDescription)") }
                return
            }
            guard let tempZipURL = tempZipURL,
                  let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                DispatchQueue.main.async { self.state = .error("安装包下载异常，请稍后重试") }
                return
            }

            let workDir = URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("popphone-update-\(UUID().uuidString)", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)
                let savedZip = workDir.appendingPathComponent("PopPhone.zip")
                try FileManager.default.moveItem(at: tempZipURL, to: savedZip)

                DispatchQueue.main.async { self.state = .installing(version: version) }

                // Extract using native macOS ditto
                let extractDir = workDir.appendingPathComponent("extracted", isDirectory: true)
                try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
                let ditto = Process()
                ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                ditto.arguments = ["-xk", savedZip.path, extractDir.path]
                try ditto.run()
                ditto.waitUntilExit()
                guard ditto.terminationStatus == 0 else {
                    DispatchQueue.main.async { self.state = .error("解压更新包失败") }
                    return
                }

                let newAppBundle = extractDir.appendingPathComponent("PopPhone.app")
                guard FileManager.default.fileExists(atPath: newAppBundle.path) else {
                    DispatchQueue.main.async { self.state = .error("更新包内未找到 PopPhone.app") }
                    return
                }

                // Clear quarantine attribute so macOS relaunches smoothly
                let xattr = Process()
                xattr.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
                xattr.arguments = ["-dr", "com.apple.quarantine", newAppBundle.path]
                try? xattr.run()
                xattr.waitUntilExit()

                // Launch detached helper script to swap bundle & relaunch after we quit
                let targetAppPath = Bundle.main.bundlePath
                let currentPID = ProcessInfo.processInfo.processIdentifier
                let scriptPath = workDir.appendingPathComponent("apply_update.sh")
                let scriptContent = """
                #!/bin/sh
                PID=\(currentPID)
                SRC="\(newAppBundle.path)"
                DST="\(targetAppPath)"
                WORK="\(workDir.path)"
                i=0
                while kill -0 "$PID" 2>/dev/null && [ $i -lt 50 ]; do
                  sleep 0.1
                  i=$((i + 1))
                done
                rm -rf "$DST"
                cp -R "$SRC" "$DST"
                touch "$DST"
                open "$DST"
                rm -rf "$WORK"
                """
                try scriptContent.write(to: scriptPath, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptPath.path)

                let launcher = Process()
                launcher.executableURL = URL(fileURLWithPath: "/bin/sh")
                launcher.arguments = [scriptPath.path]
                try launcher.run()

                DispatchQueue.main.async {
                    NSApp.terminate(nil)
                }
            } catch {
                DispatchQueue.main.async {
                    self.state = .error("安装失败: \(error.localizedDescription)")
                }
            }
        }.resume()
    }

    static func isVersion(_ lhs: String, newerThan rhs: String) -> Bool {
        let a = lhs.split(separator: ".").compactMap { Int($0) }
        let b = rhs.split(separator: ".").compactMap { Int($0) }
        let count = max(a.count, b.count)
        for i in 0..<count {
            let av = i < a.count ? a[i] : 0
            let bv = i < b.count ? b[i] : 0
            if av != bv { return av > bv }
        }
        return false
    }
}
