import AppKit
import CryptoKit
import Foundation
import NotchVaultCore

@MainActor
public final class UpdateManager: ObservableObject {
    public static let shared = UpdateManager()

    public enum Status: Equatable, Sendable {
        case idle
        case checking
        case upToDate(version: String)
        case updateAvailable(AppReleaseInfo)
        case downloading(AppReleaseInfo, progress: Double)
        case verifying(AppReleaseInfo)
        case installing(AppReleaseInfo)
        case failed(String)
    }

    @Published public private(set) var status: Status = .idle
    @Published public private(set) var lastCheckedAt: Date?
    @Published public private(set) var latestReleaseInfo: AppReleaseInfo?

    public var availableRelease: AppReleaseInfo? {
        switch status {
        case .updateAvailable(let info),
            .downloading(let info, _),
            .verifying(let info),
            .installing(let info):
            return info
        default:
            return nil
        }
    }

    public var currentVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? "1.0.1"
    }

    public var currentBuild: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
    }

    public var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    public var isAppTranslocated: Bool {
        Bundle.main.bundleURL.path.contains("/AppTranslocation/")
    }

    public var canSelfUpdate: Bool {
        guard isBundledApp, !isAppTranslocated else { return false }
        let parent = Bundle.main.bundleURL.deletingLastPathComponent()
        return FileManager.default.isWritableFile(atPath: parent.path)
    }

    public var selfUpdateUnavailableReason: String? {
        if !isBundledApp {
            return "Run from NotchVault.app to install updates inside the app."
        }
        if isAppTranslocated {
            return "Move NotchVault.app to /Applications before installing updates."
        }
        let parent = Bundle.main.bundleURL.deletingLastPathComponent()
        if !FileManager.default.isWritableFile(atPath: parent.path) {
            return
                "NotchVault.app folder is read-only. Move it to /Applications or download manually."
        }
        return nil
    }

    public var isBusy: Bool {
        switch status {
        case .checking, .downloading, .verifying, .installing:
            return true
        default:
            return false
        }
    }

    private let lastCheckedKey = "com.notchvault.lastUpdateCheckDate"
    private var periodicTask: Task<Void, Never>?
    private var activeTask: Task<Void, Never>?
    private var onUpdateFound: ((AppReleaseInfo) -> Void)?

    private init() {
        let saved = UserDefaults.standard.double(forKey: lastCheckedKey)
        if saved > 0 {
            lastCheckedAt = Date(timeIntervalSince1970: saved)
        }
    }

    /// Starts periodic background checks (5 s after launch, then every 6 hours).
    public func configureBackgroundChecks(
        autoCheckEnabled: @escaping @MainActor () -> Bool,
        autoInstallEnabled: @escaping @MainActor () -> Bool,
        onUpdateFound: @escaping @MainActor (AppReleaseInfo) -> Void
    ) {
        self.onUpdateFound = onUpdateFound
        periodicTask?.cancel()
        periodicTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            while !Task.isCancelled {
                guard let self else { return }
                if autoCheckEnabled() && !self.isBusy {
                    await self.performCheck(userInitiated: false, autoInstall: autoInstallEnabled())
                }
                // Re-check every 6 hours.
                try? await Task.sleep(nanoseconds: 6 * 3600 * 1_000_000_000)
            }
        }
    }

    public func stopBackgroundChecks() {
        periodicTask?.cancel()
        periodicTask = nil
    }

    public func checkForUpdates(userInitiated: Bool = true, autoInstall: Bool = false) {
        guard !isBusy else { return }
        activeTask?.cancel()
        activeTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.performCheck(userInitiated: userInitiated, autoInstall: autoInstall)
        }
    }

    public func installAvailableUpdate() {
        guard let release = availableRelease else { return }
        guard !isBusy else { return }
        activeTask?.cancel()
        activeTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.downloadVerifyAndInstall(release)
        }
    }

    public func openReleasesPage() {
        NSWorkspace.shared.open(availableRelease?.releaseURL ?? AppUpdateLogic.releasesPageURL)
    }

    private func performCheck(userInitiated: Bool, autoInstall: Bool) async {
        status = .checking

        var request = URLRequest(url: AppUpdateLogic.latestReleaseAPIURL, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("NotchVault/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 403 || http.statusCode == 429 {
                    if userInitiated {
                        status = .failed("GitHub rate limit reached. Try again in a few minutes.")
                    } else {
                        status = .idle
                    }
                    return
                }
                if http.statusCode == 404 {
                    recordCheckTimestamp()
                    status = .upToDate(version: currentVersion)
                    return
                }
                guard (200...299).contains(http.statusCode) else {
                    if userInitiated {
                        status = .failed("Update check failed (HTTP \(http.statusCode)).")
                    } else {
                        status = .idle
                    }
                    return
                }
            }

            guard let release = AppUpdateLogic.parseLatestRelease(jsonData: data) else {
                if userInitiated {
                    status = .failed("Could not read release information from GitHub.")
                } else {
                    status = .idle
                }
                return
            }

            recordCheckTimestamp()
            latestReleaseInfo = release

            if AppUpdateLogic.isNewerVersion(release.version, than: currentVersion) {
                status = .updateAvailable(release)
                onUpdateFound?(release)
                if autoInstall && canSelfUpdate {
                    await downloadVerifyAndInstall(release)
                }
            } else {
                status = .upToDate(version: currentVersion)
            }
        } catch is CancellationError {
            status = .idle
        } catch {
            if userInitiated {
                status = .failed("Unable to check for updates: \(error.localizedDescription)")
            } else {
                status = .idle
            }
        }
    }

    private func downloadVerifyAndInstall(_ release: AppReleaseInfo) async {
        guard canSelfUpdate else {
            status = .failed(
                selfUpdateUnavailableReason
                    ?? "Cannot install updates automatically from this location.")
            return
        }
        guard AppUpdateLogic.isAllowedUpdateURL(release.zipAssetURL) else {
            status = .failed("Refused untrusted download URL.")
            return
        }

        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent(
            "notchvault-update-\(UUID().uuidString)", isDirectory: true)
        var cleanupTemp = true
        defer {
            if cleanupTemp {
                try? fm.removeItem(at: tempDir)
            }
        }

        do {
            try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)

            // 1. Fetch mandatory SHA256SUMS.txt manifest
            guard let checksumURL = release.checksumURL,
                AppUpdateLogic.isAllowedUpdateURL(checksumURL)
            else {
                status = .failed(
                    "Release is missing SHA256SUMS.txt; download manually from Releases.")
                return
            }

            status = .downloading(release, progress: 0)
            let (manifestData, manifestResp) = try await fetchData(from: checksumURL, timeout: 20)
            if let http = manifestResp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                status = .failed("Could not fetch checksum manifest (HTTP \(http.statusCode)).")
                return
            }
            guard let manifestText = String(data: manifestData, encoding: .utf8),
                let expectedSHA = AppUpdateLogic.parseSHA256(
                    forFileName: release.zipAssetName, from: manifestText)
            else {
                status = .failed(
                    "Could not verify expected SHA-256 checksum for \(release.zipAssetName).")
                return
            }

            // 2. Stream ZIP download to disk while hashing with SHA-256
            let zipURL = tempDir.appendingPathComponent(release.zipAssetName)
            let actualSHA = try await downloadFileAndHash(
                from: release.zipAssetURL,
                to: zipURL,
                expectedSize: release.zipSizeBytes
            ) { [weak self] progress in
                self?.status = .downloading(release, progress: progress)
            }

            // 3. Verify SHA-256 checksum before extraction
            status = .verifying(release)
            guard actualSHA.lowercased() == expectedSHA.lowercased() else {
                status = .failed("Downloaded update failed SHA-256 integrity verification.")
                return
            }

            // 4. Extract using ditto (preserves bundle symlinks, permissions, and code signatures)
            let extractDir = tempDir.appendingPathComponent("extracted", isDirectory: true)
            try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
            let dittoResult = try await runProcess(
                "/usr/bin/ditto", ["-x", "-k", zipURL.path, extractDir.path])
            guard dittoResult.exitCode == 0 else {
                status = .failed("Failed to unpack update archive.")
                return
            }

            let newAppURL = extractDir.appendingPathComponent("NotchVault.app")
            guard fm.fileExists(atPath: newAppURL.path) else {
                status = .failed("Update archive does not contain NotchVault.app.")
                return
            }

            // 5. Verify Info.plist bundle identifier & version
            let plistURL = newAppURL.appendingPathComponent("Contents/Info.plist")
            guard let plistData = try? Data(contentsOf: plistURL),
                let plist = try? PropertyListSerialization.propertyList(
                    from: plistData, format: nil) as? [String: Any],
                let bundleID = plist["CFBundleIdentifier"] as? String,
                bundleID == "com.notchvault.app"
            else {
                status = .failed("Downloaded app bundle identifier check failed.")
                return
            }

            if let shortVersion = plist["CFBundleShortVersionString"] as? String,
                let downloadedVer = SemanticVersion(shortVersion),
                let expectedVer = SemanticVersion(release.version),
                downloadedVer != expectedVer
            {
                status = .failed(
                    "Downloaded version (\(shortVersion)) does not match release (\(release.version))."
                )
                return
            }

            // 6. Verify code signature integrity
            let codesignResult = try await runProcess(
                "/usr/bin/codesign", ["--verify", "--deep", "--strict", newAppURL.path])
            guard codesignResult.exitCode == 0 else {
                status = .failed("Downloaded app code signature verification failed.")
                return
            }

            // 7. Guard against SwiftPM Bundle.module crash regression
            let newBinaryURL = newAppURL.appendingPathComponent("Contents/MacOS/NotchVault")
            let forbiddenA = ["could not load", "resource bundle: from "].joined(separator: " ")
            let forbiddenB = ["unable to find bundle named", "NotchVault_NotchVault"].joined(separator: " ")
            if let binaryStrings = try? await runProcess("/usr/bin/strings", [newBinaryURL.path]),
                binaryStrings.exitCode == 0,
                binaryStrings.output.contains(forbiddenA)
                    || binaryStrings.output.contains(forbiddenB)
            {
                status = .failed("Update binary failed bundle safety check.")
                return
            }

            // 8. Spawn detached swap-and-relaunch helper and quit cleanly
            status = .installing(release)
            let scriptURL = tempDir.appendingPathComponent("apply-update.sh")
            let script = """
                #!/bin/sh
                set -eu
                PID="$1"
                NEW_APP="$2"
                TARGET_APP="$3"
                TMP_DIR="$4"
                BACKUP_APP="${TARGET_APP}.backup-$$"

                i=0
                while kill -0 "$PID" 2>/dev/null; do
                    i=$((i + 1))
                    if [ "$i" -ge 150 ]; then
                        break
                    fi
                    sleep 0.1
                done

                mv "$TARGET_APP" "$BACKUP_APP"
                if /usr/bin/ditto "$NEW_APP" "$TARGET_APP"; then
                    /usr/bin/xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true
                    rm -rf "$BACKUP_APP"
                else
                    rm -rf "$TARGET_APP" 2>/dev/null || true
                    mv "$BACKUP_APP" "$TARGET_APP"
                    rm -rf "$TMP_DIR"
                    exit 1
                fi
                rm -rf "$TMP_DIR"
                /usr/bin/open "$TARGET_APP"
                """
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

            let launcher = Process()
            launcher.executableURL = URL(fileURLWithPath: "/bin/sh")
            launcher.arguments = [
                "-c",
                "nohup /bin/sh \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" >/dev/null 2>&1 &",
                "sh",
                scriptURL.path,
                String(ProcessInfo.processInfo.processIdentifier),
                newAppURL.path,
                Bundle.main.bundleURL.path,
                tempDir.path,
            ]
            launcher.standardInput = FileHandle.nullDevice
            launcher.standardOutput = FileHandle.nullDevice
            launcher.standardError = FileHandle.nullDevice
            try launcher.run()
            launcher.waitUntilExit()

            cleanupTemp = false
            NSApp.terminate(nil)
        } catch is CancellationError {
            status = .updateAvailable(release)
        } catch {
            status = .failed("Update failed: \(error.localizedDescription)")
        }
    }

    private func fetchData(from url: URL, timeout: TimeInterval) async throws -> (Data, URLResponse)
    {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue("NotchVault/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        if let finalURL = response.url, !AppUpdateLogic.isAllowedUpdateURL(finalURL) {
            throw URLError(.secureConnectionFailed)
        }
        return (data, response)
    }

    private func downloadFileAndHash(
        from url: URL,
        to destination: URL,
        expectedSize: Int64,
        onProgress: @escaping @MainActor (Double) -> Void
    ) async throws -> String {
        var req = URLRequest(url: url, timeoutInterval: 120)
        req.setValue("NotchVault/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await URLSession.shared.bytes(for: req)

        if let finalURL = response.url, !AppUpdateLogic.isAllowedUpdateURL(finalURL) {
            throw URLError(.secureConnectionFailed)
        }
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }

        let totalBytes = max(expectedSize, response.expectedContentLength)
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var hasher = SHA256()
        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var received: Int64 = 0
        var lastReported: Double = -1

        for try await byte in bytes {
            buffer.append(byte)
            if buffer.count >= 65_536 {
                hasher.update(data: buffer)
                try handle.write(contentsOf: buffer)
                received += Int64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                if totalBytes > 0 {
                    let pct = min(1.0, Double(received) / Double(totalBytes))
                    if pct - lastReported >= 0.02 || pct >= 1.0 {
                        lastReported = pct
                        onProgress(pct)
                    }
                }
            }
        }
        if !buffer.isEmpty {
            hasher.update(data: buffer)
            try handle.write(contentsOf: buffer)
            received += Int64(buffer.count)
        }
        onProgress(1.0)

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func runProcess(_ executable: String, _ arguments: [String]) async throws -> (
        exitCode: Int32, output: String
    ) {
        try await Task.detached(priority: .utility) {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
        }.value
    }

    private func recordCheckTimestamp() {
        let now = Date()
        lastCheckedAt = now
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastCheckedKey)
    }
}
