import AppKit
import CryptoKit
import Foundation

public struct SemanticVersion: Comparable, Hashable, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: [String]

    public init?(parsing raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let withoutPrefix = trimmed.hasPrefix("v") || trimmed.hasPrefix("V")
            ? String(trimmed.dropFirst())
            : trimmed
        guard !withoutPrefix.isEmpty else { return nil }

        let withoutBuild = withoutPrefix.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? withoutPrefix
        let parts = withoutBuild.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let corePart = String(parts[0])
        let prereleasePart = parts.count > 1 ? String(parts[1]) : ""

        let nums = corePart.split(separator: ".").map(String.init)
        guard !nums.isEmpty, nums.count <= 3 else { return nil }
        guard let maj = Int(nums[0]), maj >= 0 else { return nil }
        let minVal = nums.count > 1 ? Int(nums[1]) : 0
        let patVal = nums.count > 2 ? Int(nums[2]) : 0
        guard let min = minVal, min >= 0, let pat = patVal, pat >= 0 else { return nil }

        self.major = maj
        self.minor = min
        self.patch = pat
        self.prerelease = prereleasePart.isEmpty
            ? []
            : prereleasePart.split(separator: ".").map(String.init)
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        // A normal version has higher precedence than a pre-release version.
        if lhs.prerelease.isEmpty && rhs.prerelease.isEmpty { return false }
        if lhs.prerelease.isEmpty { return false }
        if rhs.prerelease.isEmpty { return true }

        let count = max(lhs.prerelease.count, rhs.prerelease.count)
        for idx in 0..<count {
            if idx >= lhs.prerelease.count { return true }
            if idx >= rhs.prerelease.count { return false }
            let a = lhs.prerelease[idx]
            let b = rhs.prerelease[idx]
            if a == b { continue }
            switch (Int(a), Int(b)) {
            case let (ai?, bi?):
                return ai < bi
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                return a < b
            }
        }
        return false
    }
}

public struct AppReleaseAsset: Codable, Equatable, Sendable {
    public let name: String
    public let downloadURL: URL
    public let sizeBytes: Int64

    enum CodingKeys: String, CodingKey {
        case name
        case downloadURL = "browser_download_url"
        case sizeBytes = "size"
    }

    public init(name: String, downloadURL: URL, sizeBytes: Int64) {
        self.name = name
        self.downloadURL = downloadURL
        self.sizeBytes = sizeBytes
    }
}

public struct AppReleaseInfo: Equatable, Sendable {
    public let version: String
    public let tagName: String
    public let name: String
    public let releaseNotes: String
    public let publishedAt: Date?
    public let releasePageURL: URL
    public let downloadURL: URL?
    public let downloadAssetName: String?
    public let downloadSizeBytes: Int64?
    public let checksumsURL: URL?
    public let isZipInstaller: Bool

    public init(
        version: String,
        tagName: String,
        name: String,
        releaseNotes: String,
        publishedAt: Date?,
        releasePageURL: URL,
        downloadURL: URL?,
        downloadAssetName: String?,
        downloadSizeBytes: Int64?,
        checksumsURL: URL?,
        isZipInstaller: Bool
    ) {
        self.version = version
        self.tagName = tagName
        self.name = name
        self.releaseNotes = releaseNotes
        self.publishedAt = publishedAt
        self.releasePageURL = releasePageURL
        self.downloadURL = downloadURL
        self.downloadAssetName = downloadAssetName
        self.downloadSizeBytes = downloadSizeBytes
        self.checksumsURL = checksumsURL
        self.isZipInstaller = isZipInstaller
    }
}

public enum ReleaseNotesBlock: Equatable, Sendable {
    case heading(String)
    case paragraph(String)
    case bullet(text: String, commitHash: String?)
}

public enum AppUpdateStatus: Equatable, Sendable {
    case idle
    case checking
    case upToDate(currentVersion: String, checkedAt: Date)
    case available(AppReleaseInfo)
    case downloading(progress: Double?, receivedBytes: Int64, totalBytes: Int64?)
    case verifying
    case installing
    case relaunching(version: String)
    case openedExternalInstaller(fileName: String)
    case error(String)
}

public enum AppUpdateInstallOutcome: Equatable, Sendable {
    case relaunching(targetAppURL: URL)
    case openedExternalInstaller(fileURL: URL)
}

public enum AppUpdateError: Error, LocalizedError, Sendable {
    case invalidEndpoint
    case httpError(statusCode: Int)
    case missingInstallerAsset
    case downloadFailed(String)
    case checksumMismatch(expected: String, actual: String)
    case extractionFailed(String)
    case invalidAppBundle
    case installFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidEndpoint:
            return "Invalid update endpoint URL."
        case .httpError(let statusCode):
            return "GitHub Releases returned HTTP \(statusCode)."
        case .missingInstallerAsset:
            return "This release does not include a macOS installer package yet."
        case .downloadFailed(let detail):
            return "Failed to download update: \(detail)"
        case .checksumMismatch:
            return "Downloaded update failed SHA-256 checksum verification and was discarded."
        case .extractionFailed(let detail):
            return "Failed to extract update archive: \(detail)"
        case .invalidAppBundle:
            return "Downloaded update did not contain a valid DevDock.app bundle."
        case .installFailed(let detail):
            return "Failed to install update: \(detail)"
        }
    }
}

private struct GitHubLatestReleasePayload: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let publishedAt: String?
    let htmlURL: String
    let draft: Bool?
    let prerelease: Bool?
    let assets: [AppReleaseAsset]?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case publishedAt = "published_at"
        case htmlURL = "html_url"
        case draft
        case prerelease
        case assets
    }
}

public enum AppUpdateService {
    public static let latestReleaseEndpoint = "https://api.github.com/repos/sahsisunny/devdock/releases/latest"
    public static let releasesPageURL = URL(string: "https://github.com/sahsisunny/devdock/releases")!

    public static func currentAppVersion(bundle: Bundle = .main) -> String {
        let raw = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let raw, !raw.isEmpty {
            return raw
        }
        return "1.1.4"
    }

    public static func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        guard let candidateVer = SemanticVersion(parsing: candidate),
              let currentVer = SemanticVersion(parsing: current) else {
            return false
        }
        return candidateVer > currentVer
    }

    public static func selectMacOSAsset(from assets: [AppReleaseAsset]) -> (asset: AppReleaseAsset, isZip: Bool)? {
        if let macZip = assets.first(where: {
            let lower = $0.name.lowercased()
            return lower.hasSuffix("-macos.zip") || (lower.hasSuffix(".zip") && lower.contains("mac"))
        }) {
            return (macZip, true)
        }
        if let genericZip = assets.first(where: {
            let lower = $0.name.lowercased()
            return lower.hasSuffix(".zip") && !lower.contains("win") && !lower.contains("linux")
        }) {
            return (genericZip, true)
        }
        if let dmg = assets.first(where: { $0.name.lowercased().hasSuffix(".dmg") }) {
            return (dmg, false)
        }
        return nil
    }

    public static func selectChecksumsAsset(from assets: [AppReleaseAsset]) -> AppReleaseAsset? {
        assets.first(where: { $0.name.uppercased().contains("SHA256SUMS") })
    }

    public static func parseSHA256Sums(_ text: String) -> [String: String] {
        var map: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let parts = trimmed.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count == 2 else { continue }
            let hash = String(parts[0]).lowercased()
            guard hash.count == 64, hash.allSatisfy({ $0.isHexDigit }) else { continue }
            var fileName = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
            if fileName.hasPrefix("*") {
                fileName = String(fileName.dropFirst())
            }
            if fileName.hasPrefix("./") {
                fileName = String(fileName.dropFirst(2))
            }
            let baseName = URL(fileURLWithPath: fileName).lastPathComponent
            if !baseName.isEmpty {
                map[baseName] = hash
            }
        }
        return map
    }

    public static func parseReleaseNotes(_ raw: String, releaseTitle: String? = nil) -> [ReleaseNotesBlock] {
        let stopHeadings = [
            "downloads",
            "installing devdock",
            "why this warning",
            "verify your download"
        ]
        var blocks: [ReleaseNotesBlock] = []
        var paragraphBuffer: [String] = []
        let normalizedTitle = releaseTitle?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        func flushParagraph() {
            guard !paragraphBuffer.isEmpty else { return }
            let joined = paragraphBuffer.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                blocks.append(.paragraph(joined))
            }
            paragraphBuffer.removeAll(keepingCapacity: true)
        }

        let lines = raw.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmed.isEmpty {
                flushParagraph()
                continue
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushParagraph()
                continue
            }

            // Markdown headings (#, ##, ###)
            if trimmed.hasPrefix("#") {
                let titlePart = trimmed.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespacesAndNewlines)
                let lower = titlePart.lowercased()
                if stopHeadings.contains(where: { lower.hasPrefix($0) }) {
                    flushParagraph()
                    break
                }
                flushParagraph()
                if !titlePart.isEmpty && lower != normalizedTitle {
                    blocks.append(.heading(titlePart))
                }
                continue
            }

            // Bullet items (- or *)
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                flushParagraph()
                var body = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                var commitHash: String? = nil

                if body.hasSuffix(")"), let openIdx = body.lastIndex(of: "(") {
                    let hashCandidate = String(body[body.index(after: openIdx)..<body.index(before: body.endIndex)])
                    if (7...40).contains(hashCandidate.count), hashCandidate.allSatisfy({ $0.isHexDigit }) {
                        commitHash = String(hashCandidate.prefix(7))
                        body = String(body[..<openIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                }

                if !body.isEmpty {
                    blocks.append(.bullet(text: body, commitHash: commitHash))
                }
                continue
            }

            // Blockquote lines
            if trimmed.hasPrefix(">") {
                let quoteText = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
                if !quoteText.isEmpty {
                    paragraphBuffer.append(quoteText)
                }
                continue
            }

            paragraphBuffer.append(trimmed)
        }

        flushParagraph()
        return blocks
    }

    public static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 65_536) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func resolveInstallTargetURL(
        currentBundleURL: URL = Bundle.main.bundleURL,
        fileManager: FileManager = .default
    ) -> URL {
        let currentPath = currentBundleURL.path
        let applicationsURL = URL(fileURLWithPath: "/Applications/DevDock.app")
        let userApplicationsDir = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Applications", isDirectory: true)
        let userApplicationsURL = userApplicationsDir.appendingPathComponent("DevDock.app")

        if currentBundleURL.pathExtension.lowercased() == "app",
           !currentPath.hasPrefix("/Volumes/"),
           fileManager.isWritableFile(atPath: currentBundleURL.deletingLastPathComponent().path) {
            return currentBundleURL
        }
        if fileManager.isWritableFile(atPath: "/Applications") {
            return applicationsURL
        }
        return userApplicationsURL
    }

    public static func checkForUpdates(
        currentVersion: String = currentAppVersion(),
        session: URLSession = .shared
    ) async throws -> (hasUpdate: Bool, release: AppReleaseInfo?) {
        guard let url = URL(string: latestReleaseEndpoint) else {
            throw AppUpdateError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("DevDock/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw AppUpdateError.httpError(statusCode: http.statusCode)
        }

        let payload = try JSONDecoder().decode(GitHubLatestReleasePayload.self, from: data)
        if payload.draft == true {
            return (false, nil)
        }

        let normalizedVersion = payload.tagName.hasPrefix("v") || payload.tagName.hasPrefix("V")
            ? String(payload.tagName.dropFirst())
            : payload.tagName

        let isoFormatter = ISO8601DateFormatter()
        let publishedDate = payload.publishedAt.flatMap { isoFormatter.date(from: $0) }
        let pageURL = URL(string: payload.htmlURL) ?? releasesPageURL
        let assets = payload.assets ?? []
        let selected = selectMacOSAsset(from: assets)
        let checksumAsset = selectChecksumsAsset(from: assets)

        let releaseInfo = AppReleaseInfo(
            version: normalizedVersion,
            tagName: payload.tagName,
            name: (payload.name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? payload.name!
                : "DevDock \(payload.tagName)",
            releaseNotes: (payload.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            publishedAt: publishedDate,
            releasePageURL: pageURL,
            downloadURL: selected?.asset.downloadURL,
            downloadAssetName: selected?.asset.name,
            downloadSizeBytes: selected?.asset.sizeBytes,
            checksumsURL: checksumAsset?.downloadURL,
            isZipInstaller: selected?.isZip ?? false
        )

        let hasUpdate = isNewerVersion(normalizedVersion, than: currentVersion)
        return (hasUpdate, releaseInfo)
    }

    public static func downloadAndInstall(
        release: AppReleaseInfo,
        currentBundleURL: URL = Bundle.main.bundleURL,
        session: URLSession = .shared,
        onStageChange: @escaping @Sendable (AppUpdateStatus) -> Void
    ) async throws -> AppUpdateInstallOutcome {
        guard let downloadURL = release.downloadURL,
              let assetName = release.downloadAssetName else {
            throw AppUpdateError.missingInstallerAsset
        }

        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("devdock-update-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)

        let downloadedFileURL = stagingDir.appendingPathComponent(assetName)
        var cleanupStaging = true
        defer {
            if cleanupStaging {
                try? fm.removeItem(at: stagingDir)
            }
        }

        onStageChange(.downloading(progress: 0, receivedBytes: 0, totalBytes: release.downloadSizeBytes))

        var downloadRequest = URLRequest(url: downloadURL)
        downloadRequest.timeoutInterval = 120
        downloadRequest.setValue("DevDock/\(currentAppVersion())", forHTTPHeaderField: "User-Agent")

        let (byteStream, response) = try await session.bytes(for: downloadRequest)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw AppUpdateError.httpError(statusCode: http.statusCode)
        }

        let totalExpected: Int64? = {
            if response.expectedContentLength > 0 { return response.expectedContentLength }
            return release.downloadSizeBytes
        }()

        fm.createFile(atPath: downloadedFileURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: downloadedFileURL)
        var hasher = SHA256()
        var receivedBytes: Int64 = 0
        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var lastReportTime = Date.distantPast

        do {
            for try await byte in byteStream {
                try Task.checkCancellation()
                buffer.append(byte)
                if buffer.count >= 65_536 {
                    try handle.write(contentsOf: buffer)
                    hasher.update(data: buffer)
                    receivedBytes += Int64(buffer.count)
                    buffer.removeAll(keepingCapacity: true)

                    let now = Date()
                    if now.timeIntervalSince(lastReportTime) >= 0.08 {
                        lastReportTime = now
                        let fraction = totalExpected.map { total in
                            total > 0 ? min(1.0, Double(receivedBytes) / Double(total)) : 0
                        }
                        onStageChange(.downloading(progress: fraction, receivedBytes: receivedBytes, totalBytes: totalExpected))
                    }
                }
            }
            if !buffer.isEmpty {
                try handle.write(contentsOf: buffer)
                hasher.update(data: buffer)
                receivedBytes += Int64(buffer.count)
            }
            try handle.close()
        } catch {
            try? handle.close()
            throw error
        }

        onStageChange(.downloading(progress: 1.0, receivedBytes: receivedBytes, totalBytes: totalExpected ?? receivedBytes))

        // Verify SHA-256 against SHA256SUMS.txt if provided in the release.
        if let checksumsURL = release.checksumsURL {
            onStageChange(.verifying)
            var sumRequest = URLRequest(url: checksumsURL)
            sumRequest.timeoutInterval = 20
            sumRequest.setValue("DevDock/\(currentAppVersion())", forHTTPHeaderField: "User-Agent")
            if let (sumData, sumResp) = try? await session.data(for: sumRequest),
               let http = sumResp as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let sumText = String(data: sumData, encoding: .utf8) {
                let checksums = parseSHA256Sums(sumText)
                if let expected = checksums[assetName] {
                    let actual = hasher.finalize().map { String(format: "%02x", $0) }.joined()
                    guard actual == expected else {
                        throw AppUpdateError.checksumMismatch(expected: expected, actual: actual)
                    }
                }
            }
        }

        if !release.isZipInstaller {
            cleanupStaging = false
            _ = await MainActor.run {
                NSWorkspace.shared.open(downloadedFileURL)
            }
            onStageChange(.openedExternalInstaller(fileName: assetName))
            return .openedExternalInstaller(fileURL: downloadedFileURL)
        }

        onStageChange(.installing)
        let extractDir = stagingDir.appendingPathComponent("extracted", isDirectory: true)
        try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)

        let unzipResult = try await Task.detached(priority: .userInitiated) { () -> Int32 in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            proc.arguments = ["-x", "-k", downloadedFileURL.path, extractDir.path]
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus
        }.value

        guard unzipResult == 0 else {
            throw AppUpdateError.extractionFailed("ditto exited with status \(unzipResult)")
        }

        guard let extractedAppURL = findAppBundle(in: extractDir, fileManager: fm) else {
            throw AppUpdateError.invalidAppBundle
        }

        // Verify executable exists inside bundle
        let execURL = extractedAppURL.appendingPathComponent("Contents/MacOS/DevDock")
        guard fm.fileExists(atPath: execURL.path) else {
            throw AppUpdateError.invalidAppBundle
        }

        // Clear quarantine flag on extracted app before swapping
        await Task.detached(priority: .userInitiated) {
            let xattr = Process()
            xattr.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
            xattr.arguments = ["-cr", extractedAppURL.path]
            try? xattr.run()
            xattr.waitUntilExit()
        }.value

        let targetAppURL = resolveInstallTargetURL(currentBundleURL: currentBundleURL, fileManager: fm)
        try fm.createDirectory(at: targetAppURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let scriptURL = stagingDir.appendingPathComponent("apply-update.sh")
        let script = """
        #!/bin/sh
        trap '' HUP
        PID="$1"
        NEW_APP="$2"
        TARGET_APP="$3"
        STAGING_DIR="$4"

        echo "[$(date)] Starting DevDock update swap PID=$PID TARGET=$TARGET_APP"
        WAIT_COUNT=0
        while kill -0 "$PID" 2>/dev/null; do
          sleep 0.2
          WAIT_COUNT=$((WAIT_COUNT + 1))
          if [ "$WAIT_COUNT" -ge 75 ]; then
            kill -9 "$PID" 2>/dev/null || true
            sleep 0.3
            break
          fi
        done

        BACKUP_APP="${TARGET_APP}.backup.$$"
        rm -rf "$BACKUP_APP"
        if [ -e "$TARGET_APP" ]; then
          mv "$TARGET_APP" "$BACKUP_APP" || { echo "Failed to move old bundle"; exit 1; }
        fi

        if mv "$NEW_APP" "$TARGET_APP" 2>/dev/null || /usr/bin/ditto "$NEW_APP" "$TARGET_APP"; then
          rm -rf "$BACKUP_APP"
        else
          echo "Failed to install new bundle, restoring backup"
          if [ -e "$BACKUP_APP" ]; then
            mv "$BACKUP_APP" "$TARGET_APP" 2>/dev/null || /usr/bin/ditto "$BACKUP_APP" "$TARGET_APP"
          fi
          exit 1
        fi

        /usr/bin/xattr -cr "$TARGET_APP" 2>/dev/null || true
        LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
        if [ -x "$LSREG" ]; then
          "$LSREG" -f "$TARGET_APP" 2>/dev/null || true
        fi

        sleep 0.3
        open -n "$TARGET_APP" || open "$TARGET_APP"
        rm -rf "$STAGING_DIR"
        echo "[$(date)] Completed DevDock update relaunch"
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let pid = ProcessInfo.processInfo.processIdentifier
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [
            "-c",
            "nohup /bin/sh \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" >/tmp/devdock-updater.log 2>&1 </dev/null &",
            "devdock-updater",
            scriptURL.path,
            String(pid),
            extractedAppURL.path,
            targetAppURL.path,
            stagingDir.path
        ]
        helper.standardOutput = FileHandle.nullDevice
        helper.standardError = FileHandle.nullDevice
        do {
            try helper.run()
            helper.waitUntilExit()
        } catch {
            throw AppUpdateError.installFailed(error.localizedDescription)
        }

        // Prevent defer from deleting stagingDir while the helper script is running.
        cleanupStaging = false
        onStageChange(.relaunching(version: release.version))
        return .relaunching(targetAppURL: targetAppURL)
    }

    private static func findAppBundle(in directory: URL, fileManager: FileManager) -> URL? {
        let direct = directory.appendingPathComponent("DevDock.app", isDirectory: true)
        if fileManager.fileExists(atPath: direct.path) {
            return direct
        }
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        for case let itemURL as URL in enumerator {
            if itemURL.lastPathComponent == "DevDock.app" {
                return itemURL
            }
            if itemURL.pathExtension.lowercased() == "app" {
                enumerator.skipDescendants()
            }
        }
        return nil
    }
}
