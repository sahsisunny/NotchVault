import CryptoKit
import XCTest
@testable import NotchVaultCore

final class NotchVaultCoreTests: XCTestCase {
    func testJSONDetectionFormattingAndValidation() throws {
        let raw = #"{"b":2,"a":1}"#
        XCTAssertEqual(ClipboardIntelligence.detect(raw).kind, .json)
        XCTAssertNil(ClipboardIntelligence.jsonValidationError(raw))
        let formatted = try ClipboardIntelligence.formatJSON(raw)
        XCTAssertTrue(formatted.contains("\n"))
        let minified = try ClipboardIntelligence.minifyJSON(formatted)
        XCTAssertEqual(minified, #"{"a":1,"b":2}"#)
        XCTAssertNotNil(ClipboardIntelligence.jsonValidationError(#"{"broken":}"#))
    }

    func testJSONSyntaxHighlighterHandlesStandaloneHyphens() {
        let samples = ["-", "--", "a - b", "-foo", #"{"key": -}"#, #"{"a": -1, "b": "x-y"}"#]
        for sample in samples {
            let tokens = SyntaxHighlighter.tokenize(sample, kind: .json)
            XCTAssertEqual(tokens.map(\.text).joined(), sample)
            XCTAssertFalse(tokens.contains(where: { $0.text.isEmpty }))
        }
    }

    func testURLDetectionAndQueryParsing() {
        let url = "https://notchvault.app/docs?ref=cli&tab=1#top"
        XCTAssertEqual(ClipboardIntelligence.detect(url).kind, .url)
        XCTAssertEqual(ClipboardIntelligence.urlDomain(url), "notchvault.app")
        XCTAssertEqual(ClipboardIntelligence.stripURLQuery(url), "https://notchvault.app/docs")
        let params = ClipboardIntelligence.urlQueryItems(url)
        XCTAssertEqual(params.count, 2)
        XCTAssertEqual(params[0].name, "ref")
    }

    func testUUIDDetection() {
        let uuid = ClipboardIntelligence.generateUUID()
        XCTAssertEqual(ClipboardIntelligence.detect(uuid).kind, .uuid)
    }

    func testColorDetectionHexAndRGB() {
        let hex = ClipboardIntelligence.parseColor("#0A84FF")
        XCTAssertNotNil(hex)
        XCTAssertEqual(hex?.hex, "#0A84FF")

        let rgb = ClipboardIntelligence.parseColor("rgb(10, 132, 255)")
        XCTAssertNotNil(rgb)
        XCTAssertEqual(rgb?.hex, "#0A84FF")
    }

    func testTimestampDetection() {
        let ts = "1735100000"
        XCTAssertEqual(ClipboardIntelligence.detect(ts).kind, .timestamp)
        XCTAssertNotNil(ClipboardIntelligence.convertTimestamp(ts))
    }

    func testBase64RoundTrip() {
        let text = "Hello NotchVault Clipboard!"
        let encoded = ClipboardIntelligence.encodeBase64(text)
        XCTAssertEqual(ClipboardIntelligence.decodeBase64(encoded), text)
    }

    func testJWTDecoding() {
        let token = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJkZXZfOTk4MSIsImV4cCI6MTg5MzQ1NjAwMH0.signature_part_123"
        XCTAssertEqual(ClipboardIntelligence.detect(token).kind, .jwt)
        let decoded = ClipboardIntelligence.decodeJWT(token)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.subject, "dev_9981")
        XCTAssertEqual(decoded?.isExpired, false)
    }

    func testSyntaxHighlighterJSONTokens() {
        let tokens = SyntaxHighlighter.tokenize(#"{"ok":true,"n":42}"#, kind: .json)
        XCTAssertTrue(tokens.contains(SyntaxToken(text: "\"ok\"", kind: .key)))
        XCTAssertTrue(tokens.contains(SyntaxToken(text: "true", kind: .boolean)))
        XCTAssertTrue(tokens.contains(SyntaxToken(text: "42", kind: .number)))
    }

    func testPrivacySecretDetection() {
        let secret = "api_key = 'super_secret_token_12345'"
        XCTAssertTrue(PrivacyManager.inspect(secret).isSensitive)
        XCTAssertEqual(PrivacyManager.inspect(secret).label, "API Key")

        // Real-world short GitHub token from user report
        let ghToken = "ghp_xYz123AbC456DeF789"
        XCTAssertTrue(PrivacyManager.inspect(ghToken).isSensitive)
        XCTAssertEqual(PrivacyManager.inspect(ghToken).label, "Token")

        XCTAssertTrue(PrivacyManager.inspect("sk-proj-1234567890abcdefghijklmnop").isSensitive)
        XCTAssertTrue(PrivacyManager.inspect("Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.abcdef123456").isSensitive)
        XCTAssertTrue(PrivacyManager.inspect("MyStr0ng!Pass99").isSensitive)
        XCTAssertEqual(PrivacyManager.inspect("MyStr0ng!Pass99").label, "Password")

        // Must NOT trigger false positives on non-secrets
        XCTAssertFalse(PrivacyManager.inspect("Hello world").isSensitive)
        XCTAssertFalse(PrivacyManager.inspect("task-management-service").isSensitive)
        XCTAssertFalse(PrivacyManager.inspect("67fdbb17b49691af9f6c78d0").isSensitive)
        XCTAssertFalse(PrivacyManager.inspect("https://example.com/docs/my-task-tracker").isSensitive)
    }

    func testFilterGroups() {
        XCTAssertEqual(ContentKind.json.filterGroup, .data)
        XCTAssertEqual(ContentKind.shell.filterGroup, .code)
        XCTAssertEqual(ContentKind.url.filterGroup, .web)
        XCTAssertEqual(ContentKind.image.filterGroup, .media)
        XCTAssertEqual(ContentKind.fileReference.filterGroup, .system)
    }

    func testSmartCollectionMatching() {
        let devCols = UserProfile.developer.defaultCollections
        let sqlItem = ClipboardItem(
            content: "SELECT e.first_name, d.name FROM employees e INNER JOIN departments d ON e.department_id = d.id;",
            kind: .sql
        )
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: sqlItem, in: devCols)?.name, "Queries & Database")

        let jsonItem = ClipboardItem(content: #"{"status":"ok"}"#, kind: .json)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: jsonItem, in: devCols)?.name, "API & Data")

        let gitItem = ClipboardItem(content: "git rebase -i HEAD~3", kind: .shell)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: gitItem, in: devCols)?.name, "Terminal & Git")

        let dockerItem = ClipboardItem(content: "docker compose up -d", kind: .shell)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: dockerItem, in: devCols)?.name, "Terminal & Git")

        let errItem = ClipboardItem(content: "Traceback (most recent call last): TypeError: undefined", kind: .plainText)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: errItem, in: devCols)?.name, "Errors & Logs")

        let pdfFile = ClipboardItem(content: "/tmp/report.pdf", kind: .fileReference, filePaths: ["/tmp/report.pdf"])
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: pdfFile, in: devCols)?.name, "Files & Documents")

        let pngFile = ClipboardItem(content: "/tmp/banner.png", kind: .fileReference, filePaths: ["/tmp/banner.png"])
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: pngFile, in: devCols)?.name, "Images & Media")

        let randomItem = ClipboardItem(content: "xyz", kind: .plainText)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: randomItem, in: devCols)?.name, "Other")
    }

    func testUserProfilesTaxonomyAndOther() {
        XCTAssertTrue(UserProfile.developer.defaultCollections.contains { $0.name == "Other" })
        XCTAssertTrue(UserProfile.designer.defaultCollections.contains { $0.name == "Other" })
        XCTAssertTrue(UserProfile.student.defaultCollections.contains { $0.name == "Other" })
        XCTAssertTrue(UserProfile.general.defaultCollections.contains { $0.name == "Other" })

        let studentCols = UserProfile.student.defaultCollections
        let formula = ClipboardItem(content: "f(x) = \\frac{a}{b} + ∑ x_i", kind: .plainText)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: formula, in: studentCols)?.name, "Formulas & Equations")

        let designerCols = UserProfile.designer.defaultCollections
        let color = ClipboardItem(content: "#FF375F", kind: .hexColor)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: color, in: designerCols)?.name, "Colors & Tokens")

        let generalCols = UserProfile.general.defaultCollections
        let travel = ClipboardItem(content: "Flight AI-102 PNR ABC123 Gate B4", kind: .plainText)
        XCTAssertEqual(SmartCollectionMatcher.suggestedCollection(for: travel, in: generalCols)?.name, "Travel & Bookings")
    }

    func testSmartTagger() {
        let swiftItem = ClipboardItem(content: "import SwiftUI\nstruct Card: View {}", kind: .code, language: "swift")
        XCTAssertTrue(SmartTagger.suggestTags(for: swiftItem).contains("Swift"))

        let secretItem = ClipboardItem(content: "password = 'my_secret_value'", kind: .plainText)
        XCTAssertTrue(SmartTagger.suggestTags(for: secretItem).contains("Password"))

        let apiItem = ClipboardItem(content: "api_key=sk-1234567890abcdefghijklmnop", kind: .plainText)
        XCTAssertTrue(SmartTagger.suggestTags(for: apiItem).contains("API Key"))

        let pdfFile = ClipboardItem(content: "/tmp/syllabus.pdf", kind: .fileReference, filePaths: ["/tmp/syllabus.pdf"])
        XCTAssertTrue(SmartTagger.suggestTags(for: pdfFile).contains("PDF"))
    }

    func testSecretVaultEncryptionAndMasking() {
        let key = SymmetricKey(size: .bits256)
        let vault = SecretVault(inMemoryKey: key)
        let secret = "sk-live-supersecret-9876543210abcdef"

        guard let sealed = vault.seal(secret) else {
            return XCTFail("Failed to seal secret")
        }
        XCTAssertNotEqual(sealed, secret)
        XCTAssertFalse(sealed.contains("supersecret"))
        XCTAssertEqual(vault.open(sealed), secret)
        XCTAssertEqual(vault.openResult(sealed), .success(secret))
        XCTAssertEqual(vault.openResult("not-valid-base64!!!"), .failure(.invalidCiphertext))
        let wrongKeyVault = SecretVault(inMemoryKey: SymmetricKey(size: .bits256))
        XCTAssertEqual(wrongKeyVault.openResult(sealed), .failure(.decryptionFailed))

        let masked = SecretVault.mask(secret)
        XCTAssertTrue(masked.hasPrefix("sk-"))
        XCTAssertTrue(masked.hasSuffix("cdef"))
        XCTAssertTrue(masked.contains("•"))
        XCTAssertFalse(masked.contains("supersecret"))

        let shortMasked = SecretVault.mask("pass12")
        XCTAssertFalse(shortMasked.contains("pass12"))
    }

    func testCollectionCatalogIncludesAllProfilesWithoutDuplicates() {
        let all = ClipboardCollection.allCatalogCollections
        let names = all.map { $0.name.lowercased() }
        XCTAssertEqual(ClipboardCollection.catalogSections.count, 6)
        XCTAssertEqual(Set(names).count, all.count)
        XCTAssertEqual(all.count, 29)
        for col in all {
            XCTAssertNotEqual(SmartCollectionMatcher.ruleSummary(for: col.name), "Custom collection", "Missing summary for \(col.name)")
        }
        XCTAssertTrue(names.contains("queries & database"))
        XCTAssertTrue(names.contains("colors & tokens"))
        XCTAssertTrue(names.contains("formulas & equations"))
        XCTAssertTrue(names.contains("travel & bookings"))
        XCTAssertTrue(names.contains("other"))
    }

    func testNewTypeHelpersAndGenerators() {
        // Tracking strip keeps functional params while removing utm_/fbclid
        let dirty = "https://example.com/article?id=42&utm_source=x&fbclid=abc123"
        XCTAssertEqual(ClipboardIntelligence.stripURLTracking(dirty), "https://example.com/article?id=42")
        XCTAssertTrue(ClipboardIntelligence.markdownLink(dirty)?.contains("](https://example.com/article") == true)

        // JSON -> TypeScript / Swift codegen
        let json = #"{"name":"NotchVault","version":2,"active":true}"#
        let ts = ClipboardIntelligence.jsonToTypeScript(json)
        XCTAssertTrue(ts?.contains("export interface RootModel") == true)
        XCTAssertTrue(ts?.contains("active: boolean;") == true)
        let swift = ClipboardIntelligence.jsonToSwiftStruct(json)
        XCTAssertTrue(swift?.contains("struct RootModel: Codable") == true)
        XCTAssertTrue(swift?.contains("let version: Int") == true)

        // Color contrast & WCAG
        if let blue = ClipboardIntelligence.parseColor("#007AFF") {
            XCTAssertGreaterThan(blue.contrastAgainstWhite, 3.0)
            XCTAssertTrue(blue.swiftUIString.contains("Color(red:"))
            XCTAssertEqual(blue.cssString, "--color-accent: #007AFF;")
        } else {
            XCTFail("Failed to parse #007AFF")
        }

        // Case conversion & word count
        XCTAssertEqual(ClipboardIntelligence.transformCase("hello world test", to: .camelCase), "helloWorldTest")
        XCTAssertEqual(ClipboardIntelligence.transformCase("hello world test", to: .snakeCase), "hello_world_test")
        XCTAssertEqual(ClipboardIntelligence.wordCount("hello   world\nagain"), 3)
        XCTAssertTrue(ClipboardIntelligence.isPDFPath("/tmp/Design_Specs.PDF"))
    }

    func testStaticRelativeTimeLabel() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-20)).relativeTimeLabel(relativeTo: now), "Just now")
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-65)).relativeTimeLabel(relativeTo: now), "1 min ago")
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-600)).relativeTimeLabel(relativeTo: now), "10 mins ago")
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-3600)).relativeTimeLabel(relativeTo: now), "1 hr ago")
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-7200)).relativeTimeLabel(relativeTo: now), "2 hrs ago")
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-86_400)).relativeTimeLabel(relativeTo: now), "Yesterday")
        XCTAssertEqual(ClipboardItem(content: "a", timestamp: now.addingTimeInterval(-3 * 86_400)).relativeTimeLabel(relativeTo: now), "3 days ago")
    }

    func testStorageUsageCalculation() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-storage-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = ClipboardStorage(directory: tempDir)
        storage.saveHistory([ClipboardItem(content: "hello world")])
        storage.saveCollections(ClipboardCollection.defaults)
        storage.saveSettings(AppSettings())

        let smallImage = storage.saveImageData(Data(repeating: 0xAA, count: 1024), id: UUID())
        let largeImage = storage.saveImageData(Data(repeating: 0xBB, count: 4096), id: UUID())
        XCTAssertNotNil(smallImage)
        XCTAssertNotNil(largeImage)

        // Hidden files should be ignored
        let hiddenURL = storage.imagesDirectory.appendingPathComponent(".DS_Store")
        try Data(repeating: 0xFF, count: 512).write(to: hiddenURL)

        let usage = storage.calculateStorageUsage()
        XCTAssertEqual(usage.imageCount, 2)
        XCTAssertEqual(usage.imagesBytes, 5120)
        XCTAssertEqual(usage.images.first?.sizeBytes, 4096)
        XCTAssertEqual(usage.images.last?.sizeBytes, 1024)
        XCTAssertGreaterThan(usage.historyBytes, 0)
        XCTAssertGreaterThan(usage.collectionsBytes, 0)
        XCTAssertGreaterThan(usage.settingsBytes, 0)
        XCTAssertEqual(usage.otherBytes, 0)
        XCTAssertEqual(
            usage.totalBytes,
            usage.historyBytes + usage.collectionsBytes + usage.settingsBytes + usage.imagesBytes + usage.otherBytes
        )

        if let largeImage {
            storage.deleteImage(fileName: largeImage)
        }
        let afterDelete = storage.calculateStorageUsage()
        XCTAssertEqual(afterDelete.imageCount, 1)
        XCTAssertEqual(afterDelete.imagesBytes, 1024)
    }

    func testWipeAllDataClearsEverythingAndRecreatesDirectories() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotchVaultWipeTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = ClipboardStorage(directory: tempDir)
        storage.saveHistory([ClipboardItem(content: "hello", kind: .plainText)])
        storage.saveCollections(UserProfile.developer.defaultCollections)
        storage.saveSettings(AppSettings(historyLimit: 100, hasCompletedOnboarding: true))
        _ = storage.saveImageData(Data(repeating: 0xAA, count: 512))

        XCTAssertGreaterThan(storage.calculateStorageUsage().totalBytes, 0)

        try storage.wipeAllData()

        let usage = storage.calculateStorageUsage()
        XCTAssertEqual(usage.totalBytes, 0)
        XCTAssertEqual(usage.imageCount, 0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: storage.baseDirectory.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: storage.imagesDirectory.path))
        XCTAssertEqual(storage.loadSettings().hasCompletedOnboarding, false)
    }

    func testNotchAppearanceModeDefaultsGracefully() throws {
        let legacyJSON = Data(#"{"historyLimit":250,"appearanceMode":"Dark"}"#.utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.historyLimit, 250)
        XCTAssertEqual(decoded.appearanceMode, .dark)
        XCTAssertEqual(decoded.notchAppearanceMode, .matchApp)
        XCTAssertEqual(decoded.notchCopyAnimationStyle, .none)
        XCTAssertEqual(decoded.notchOpenAnimationStyle, .none)
        XCTAssertEqual(decoded.deleteAnimationStyle, .none)
        XCTAssertEqual(decoded.enableCopySounds, false)
        XCTAssertEqual(decoded.soundVolume, 0.45, accuracy: 0.001)
        XCTAssertEqual(decoded.notchQuickActions, [.copy, .pin])

        let customJSON = Data(#"{"notchQuickActions":["Copy","Fix Title","Delete"],"notchCopyAnimationStyle":"Shockwave Ripple","notchOpenAnimationStyle":"Origami Unfold","deleteAnimationStyle":"Particle Dust","enableCopySounds":true,"soundVolume":0.7}"#.utf8)
        let custom = try JSONDecoder().decode(AppSettings.self, from: customJSON)
        XCTAssertEqual(custom.notchQuickActions, [.copy, .smartTitle, .delete])
        XCTAssertEqual(custom.notchCopyAnimationStyle, .shockwaveRipple)
        XCTAssertEqual(custom.notchOpenAnimationStyle, .origamiUnfold)
        XCTAssertEqual(custom.deleteAnimationStyle, .particleVanish)
        XCTAssertEqual(custom.enableCopySounds, true)
        XCTAssertEqual(custom.soundVolume, 0.7, accuracy: 0.001)

        let fresh = AppSettings()
        XCTAssertEqual(fresh.notchCopyAnimationStyle, .none)
        XCTAssertEqual(fresh.notchOpenAnimationStyle, .none)
        XCTAssertEqual(fresh.deleteAnimationStyle, .none)
        XCTAssertEqual(fresh.enableCopySounds, false)
        XCTAssertEqual(fresh.autoCheckUpdates, true)
        XCTAssertEqual(fresh.autoInstallUpdates, false)
    }

    func testAppUpdateLogicVersionParsingAndReleaseValidation() throws {
        XCTAssertTrue(AppUpdateLogic.isNewerVersion("v1.0.1", than: "1.0.0"))
        XCTAssertTrue(AppUpdateLogic.isNewerVersion("1.10.0", than: "1.2.0"))
        XCTAssertTrue(AppUpdateLogic.isNewerVersion("1.0.0", than: "1.0.0-beta.1"))
        XCTAssertFalse(AppUpdateLogic.isNewerVersion("v1.0.0", than: "1.0.0"))
        XCTAssertFalse(AppUpdateLogic.isNewerVersion("0.9.9", than: "1.0.0"))
        XCTAssertFalse(AppUpdateLogic.isNewerVersion("invalid", than: "1.0.0"))

        let manifest = """
        c16a97a6b0232ea6aed9aeb3179954b3b5fb46bd3f42bee0029e8d6de088d54d  NotchVault-1.0.1-macOS.dmg
        0368df4769e809be42361b4ce6fd756ba3b48c212f013ce5c5127f778e455332  NotchVault-1.0.1-macOS.zip
        """
        XCTAssertEqual(
            AppUpdateLogic.parseSHA256(forFileName: "NotchVault-1.0.1-macOS.zip", from: manifest),
            "0368df4769e809be42361b4ce6fd756ba3b48c212f013ce5c5127f778e455332"
        )
        XCTAssertNil(AppUpdateLogic.parseSHA256(forFileName: "Other.zip", from: manifest))

        let releaseJSON = Data(#"""
        {
          "tag_name": "v1.0.1",
          "name": "NotchVault v1.0.1",
          "draft": false,
          "prerelease": false,
          "published_at": "2026-12-26T01:00:00Z",
          "html_url": "https://github.com/sahsisunny/NotchVault/releases/tag/v1.0.1",
          "body": "## NotchVault v1.0.1\n\n### Added\n- **In-app auto updates** with [GitHub Releases](https://github.com/sahsisunny/NotchVault/releases) support\n- `None` option for _all_ animations\n\n### Fixed\n- *fix(app):* launch crash on macOS 15 by @sahsisunny in https://github.com/sahsisunny/NotchVault/pull/12\n\n### Downloads & Checksums\n- **`NotchVault-1.0.1-macOS.zip`** — SHA-256: `abc`\n\n```bash\nxattr -dr com.apple.quarantine /Applications/NotchVault.app\n```\n**Full Changelog**: https://github.com/sahsisunny/NotchVault/compare/v1.0.0...v1.0.1",
          "assets": [
            {
              "name": "NotchVault-1.0.1-macOS.zip",
              "browser_download_url": "https://github.com/sahsisunny/NotchVault/releases/download/v1.0.1/NotchVault-1.0.1-macOS.zip",
              "size": 5340891
            },
            {
              "name": "SHA256SUMS.txt",
              "browser_download_url": "https://github.com/sahsisunny/NotchVault/releases/download/v1.0.1/SHA256SUMS.txt",
              "size": 186
            }
          ]
        }
        """#.utf8)
        let release = try XCTUnwrap(AppUpdateLogic.parseLatestRelease(jsonData: releaseJSON))
        XCTAssertEqual(release.tagName, "v1.0.1")
        XCTAssertEqual(release.version, "1.0.1")
        XCTAssertEqual(release.zipAssetName, "NotchVault-1.0.1-macOS.zip")
        XCTAssertNotNil(release.checksumURL)
        XCTAssertEqual(release.noteGroups.map(\.title), ["New", "Fixed"])
        XCTAssertEqual(release.notes, [
            "In-app auto updates with GitHub Releases support",
            "None option for all animations",
            "Launch crash on macOS 15"
        ])

        let untrustedJSON = Data(#"""
        {
          "tag_name": "v9.9.9",
          "draft": false,
          "prerelease": false,
          "assets": [
            {
              "name": "NotchVault-9.9.9-macOS.zip",
              "browser_download_url": "http://evil.example.com/NotchVault.zip",
              "size": 123
            }
          ]
        }
        """#.utf8)
        XCTAssertNil(AppUpdateLogic.parseLatestRelease(jsonData: untrustedJSON))
    }

    func testLegacyHistoryAutoMigratesToV2Envelope() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-legacy-migration-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let items = [
            ClipboardItem(
                content: "SELECT * FROM users;",
                kind: .sql,
                language: "sql",
                timestamp: Date(timeIntervalSince1970: 1_750_000_000),
                sourceApp: "TablePlus",
                isPinned: true,
                tags: ["SQL"]
            ),
            ClipboardItem(
                content: "https://notchvault.app/docs",
                kind: .url,
                timestamp: Date(timeIntervalSince1970: 1_750_000_120)
            )
        ]

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let legacyData = try encoder.encode(items)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let historyURL = tempDir.appendingPathComponent("history.json")
        try legacyData.write(to: historyURL, options: .atomic)

        let storage = ClipboardStorage(directory: tempDir)
        let firstLoad = storage.loadHistoryResult()
        XCTAssertEqual(firstLoad.items, items)
        XCTAssertTrue(firstLoad.migrated)
        XCTAssertNil(firstLoad.error)
        XCTAssertNil(storage.lastError)

        let rewrittenData = try Data(contentsOf: historyURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let envelope = try decoder.decode(HistoryEnvelope.self, from: rewrittenData)
        XCTAssertEqual(envelope.schemaVersion, ClipboardStorage.currentSchemaVersion)
        XCTAssertEqual(envelope.items, items)

        let secondLoad = storage.loadHistoryResult()
        XCTAssertEqual(secondLoad.items, items)
        XCTAssertFalse(secondLoad.migrated)
        XCTAssertNil(secondLoad.error)
        XCTAssertNil(storage.lastError)
    }

    func testHistoryEnvelopeRoundTripAndVersionHandling() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-envelope-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = ClipboardStorage(directory: tempDir)

        // Missing file returns empty with no error
        let emptyLoad = storage.loadHistoryResult()
        XCTAssertTrue(emptyLoad.items.isEmpty)
        XCTAssertFalse(emptyLoad.migrated)
        XCTAssertNil(emptyLoad.error)
        XCTAssertNil(storage.lastError)

        let items = [
            ClipboardItem(
                content: #"{"hello":"world"}"#,
                kind: .json,
                language: "json",
                timestamp: Date(timeIntervalSince1970: 1_750_000_500),
                sourceApp: "Terminal",
                copyCount: 3,
                tags: ["JSON"]
            )
        ]

        // v2 round-trip
        storage.saveHistory(items)
        let loaded = storage.loadHistoryResult()
        XCTAssertEqual(loaded.items, items)
        XCTAssertFalse(loaded.migrated)
        XCTAssertNil(loaded.error)

        let historyURL = tempDir.appendingPathComponent("history.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let savedEnvelope = try decoder.decode(HistoryEnvelope.self, from: Data(contentsOf: historyURL))
        XCTAssertEqual(savedEnvelope.schemaVersion, ClipboardStorage.currentSchemaVersion)
        XCTAssertEqual(savedEnvelope.items, items)

        // Lower envelope schemaVersion (v1) migrates up to currentSchemaVersion
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let v1Data = try encoder.encode(HistoryEnvelope(schemaVersion: 1, items: items))
        try v1Data.write(to: historyURL, options: .atomic)

        let v1Load = storage.loadHistoryResult()
        XCTAssertEqual(v1Load.items, items)
        XCTAssertTrue(v1Load.migrated)
        XCTAssertNil(v1Load.error)
        let upgradedEnvelope = try decoder.decode(HistoryEnvelope.self, from: Data(contentsOf: historyURL))
        XCTAssertEqual(upgradedEnvelope.schemaVersion, ClipboardStorage.currentSchemaVersion)

        // Future schemaVersion (v99) loads without downgrading
        let v99Data = try encoder.encode(HistoryEnvelope(schemaVersion: 99, items: items))
        try v99Data.write(to: historyURL, options: .atomic)

        let v99Load = storage.loadHistoryResult()
        XCTAssertEqual(v99Load.items, items)
        XCTAssertFalse(v99Load.migrated)
        XCTAssertNil(v99Load.error)
        let preservedEnvelope = try decoder.decode(HistoryEnvelope.self, from: Data(contentsOf: historyURL))
        XCTAssertEqual(preservedEnvelope.schemaVersion, 99)
    }

    func testCorruptHistoryAndSettingsRecoveryCreatesBackups() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-corrupt-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let corruptHistory = Data("{corrupt-json!!!".utf8)
        let historyURL = tempDir.appendingPathComponent("history.json")
        try corruptHistory.write(to: historyURL, options: .atomic)

        let storage = ClipboardStorage(directory: tempDir)
        let first = storage.loadHistoryResult()
        XCTAssertTrue(first.items.isEmpty)
        XCTAssertFalse(first.migrated)
        XCTAssertNotNil(first.error)
        XCTAssertTrue(first.error?.contains("backed up to") == true)
        XCTAssertEqual(storage.lastError, first.error)

        // Second load must create a distinct duplicate backup without overwriting the first
        let secondItems = storage.loadHistory()
        XCTAssertTrue(secondItems.isEmpty)
        XCTAssertNotNil(storage.lastError)

        let files = try FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil)
        let historyBackups = files.filter {
            $0.lastPathComponent.hasPrefix("history.corrupt-") && $0.pathExtension == "json"
        }
        XCTAssertEqual(historyBackups.count, 2)
        for backup in historyBackups {
            XCTAssertEqual(try Data(contentsOf: backup), corruptHistory)
        }

        // Corrupt settings.json falls back cleanly to defaults and preserves a backup
        let corruptSettings = Data("[not-an-object".utf8)
        let settingsURL = tempDir.appendingPathComponent("settings.json")
        try corruptSettings.write(to: settingsURL, options: .atomic)
        let defaults = storage.loadSettings()
        XCTAssertEqual(defaults.historyLimit, 500)
        XCTAssertEqual(defaults.quickPopupShortcut, .defaultQuickPopup)
        XCTAssertEqual(defaults.workspaceShortcut, .defaultWorkspace)

        let updatedFiles = try FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil)
        let settingsBackups = updatedFiles.filter {
            $0.lastPathComponent.hasPrefix("settings.corrupt-") && $0.pathExtension == "json"
        }
        XCTAssertEqual(settingsBackups.count, 1)
        XCTAssertEqual(try Data(contentsOf: settingsBackups[0]), corruptSettings)
    }

    func testShortcutBindingConflictsWarningsAndLegacySettingsDecoding() throws {
        let cmd = ShortcutBinding.cmdMask
        let shift = ShortcutBinding.shiftMask
        let option = ShortcutBinding.optionMask

        let a = ShortcutBinding(keyCode: 9, carbonModifiers: cmd | shift, displayString: "⌘⇧V")
        let b = ShortcutBinding(keyCode: 9, carbonModifiers: cmd | shift, displayString: "⌘⇧V")
        let sameComboDifferentLabel = ShortcutBinding(keyCode: 9, carbonModifiers: cmd | shift, displayString: "Shift+Cmd+V")
        let differentKey = ShortcutBinding(keyCode: 8, carbonModifiers: cmd | shift, displayString: "⌘⇧C")
        let differentMods = ShortcutBinding(keyCode: 9, carbonModifiers: cmd | option, displayString: "⌘⌥V")

        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, differentKey)
        XCTAssertNotEqual(a, differentMods)
        XCTAssertTrue(a.conflicts(with: sameComboDifferentLabel))
        XCTAssertFalse(a.conflicts(with: differentKey))
        XCTAssertFalse(a.conflicts(with: differentMods))

        // Common system shortcuts must produce conflict warnings
        let conflictingKeyCodes: [UInt32] = [8, 9, 7, 6, 0, 12, 13, 48, 49]
        for keyCode in conflictingKeyCodes {
            let binding = ShortcutBinding(keyCode: keyCode, carbonModifiers: cmd, displayString: "⌘\(keyCode)")
            XCTAssertNotNil(binding.systemConflictWarning, "Expected warning for ⌘ + keyCode \(keyCode)")
        }
        for keyCode in [UInt32(20), 21, 23] {
            let binding = ShortcutBinding(keyCode: keyCode, carbonModifiers: cmd | shift, displayString: "⌘⇧\(keyCode)")
            XCTAssertNotNil(binding.systemConflictWarning, "Expected warning for ⌘⇧ + keyCode \(keyCode)")
        }

        // Safe combos return nil
        XCTAssertNil(ShortcutBinding.defaultQuickPopup.systemConflictWarning)
        XCTAssertNil(ShortcutBinding.defaultWorkspace.systemConflictWarning)
        XCTAssertNil(differentMods.systemConflictWarning)

        // Legacy AppSettings JSON without shortcut binding keys defaults cleanly
        let legacyJSON = Data(#"{"historyLimit":300,"enableAppleIntelligence":false}"#.utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.historyLimit, 300)
        XCTAssertEqual(decoded.quickPopupShortcut, .defaultQuickPopup)
        XCTAssertEqual(decoded.workspaceShortcut, .defaultWorkspace)
        XCTAssertEqual(decoded.quickPopupShortcutDisplay, ShortcutBinding.defaultQuickPopup.displayString)
        XCTAssertEqual(decoded.workspaceShortcutDisplay, ShortcutBinding.defaultWorkspace.displayString)

        // Custom binding without display string derives displayString from binding
        let customJSON = Data(#"{"quickPopupShortcut":{"keyCode":9,"carbonModifiers":2304,"displayString":"⌘⌥V"}}"#.utf8)
        let customDecoded = try JSONDecoder().decode(AppSettings.self, from: customJSON)
        XCTAssertEqual(customDecoded.quickPopupShortcut, differentMods)
        XCTAssertEqual(customDecoded.quickPopupShortcutDisplay, "⌘⌥V")
        XCTAssertEqual(customDecoded.workspaceShortcut, .defaultWorkspace)
    }

    func testJWTDecodingEdgeCases() {
        func base64URL(_ json: String) -> String {
            Data(json.utf8)
                .base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }

        let header = base64URL(#"{"alg":"HS256","typ":"JWT"}"#)
        let pastPayload = base64URL(#"{"sub":"past_user","iat":999999000,"exp":1000000000}"#)
        let futurePayload = base64URL(#"{"sub":"future_user","iat":1700000000,"exp":4102444800}"#)
        let noExpPayload = base64URL(#"{"sub":"no_exp_user"}"#)

        let pastDecoded = ClipboardIntelligence.decodeJWT("\(header).\(pastPayload).signature_part")
        XCTAssertNotNil(pastDecoded)
        XCTAssertEqual(pastDecoded?.subject, "past_user")
        XCTAssertEqual(pastDecoded?.isExpired, true)
        XCTAssertEqual(pastDecoded?.expirationDate, Date(timeIntervalSince1970: 1_000_000_000))
        XCTAssertEqual(pastDecoded?.issuedAtDate, Date(timeIntervalSince1970: 999_999_000))

        let futureDecoded = ClipboardIntelligence.decodeJWT("\(header).\(futurePayload).signature_part")
        XCTAssertNotNil(futureDecoded)
        XCTAssertEqual(futureDecoded?.subject, "future_user")
        XCTAssertEqual(futureDecoded?.isExpired, false)
        XCTAssertEqual(futureDecoded?.expirationDate, Date(timeIntervalSince1970: 4_102_444_800))

        let noExpDecoded = ClipboardIntelligence.decodeJWT("\(header).\(noExpPayload).signature_part")
        XCTAssertNotNil(noExpDecoded)
        XCTAssertEqual(noExpDecoded?.subject, "no_exp_user")
        XCTAssertNil(noExpDecoded?.expirationDate)
        XCTAssertEqual(noExpDecoded?.isExpired, false)

        // Malformed tokens return nil
        XCTAssertNil(ClipboardIntelligence.decodeJWT("not-a-jwt"))
        XCTAssertNil(ClipboardIntelligence.decodeJWT("only.two"))
        XCTAssertNil(ClipboardIntelligence.decodeJWT("a.b.c.d"))
        XCTAssertNil(ClipboardIntelligence.decodeJWT("!!!.@@@.###"))
    }

    func testBase64UUIDTimestampAndURLHelpersEdgeCases() {
        // Base64 round-trip & validation
        for sample in ["", "Hello NotchVault!", "Unicode 🚀✨\nLine 2\tTab"] {
            let encoded = ClipboardIntelligence.encodeBase64(sample)
            XCTAssertEqual(ClipboardIntelligence.decodeBase64(encoded), sample)
        }
        let validLongBase64 = ClipboardIntelligence.encodeBase64("Hello NotchVault Clipboard!")
        XCTAssertTrue(ClipboardIntelligence.isBase64(validLongBase64))
        XCTAssertFalse(ClipboardIntelligence.isBase64("YWJj")) // too short (< 16)
        XCTAssertFalse(ClipboardIntelligence.isBase64("YWJj ZGVm Z2hp amts")) // contains spaces
        XCTAssertFalse(ClipboardIntelligence.isBase64("YWJjZGVmZ2hpamts\n")) // contains newline
        XCTAssertFalse(ClipboardIntelligence.isBase64("not_valid_length_")) // not multiple of 4
        XCTAssertFalse(ClipboardIntelligence.isBase64("$$$$%%%%^^^^&&&&")) // invalid chars
        let nonPrintableBase64 = Data(0..<12).base64EncodedString()
        XCTAssertFalse(ClipboardIntelligence.isBase64(nonPrintableBase64))
        let invalidUTF8Base64 = Data([0xFF, 0xFE, 0xFD, 0xFC]).base64EncodedString()
        XCTAssertNil(ClipboardIntelligence.decodeBase64(invalidUTF8Base64))

        // UUID helpers
        let generated = ClipboardIntelligence.generateUUID()
        XCTAssertTrue(ClipboardIntelligence.isUUID(generated))
        XCTAssertEqual(generated, generated.lowercased())
        XCTAssertTrue(ClipboardIntelligence.isUUID(generated.uppercased()))
        XCTAssertFalse(ClipboardIntelligence.isUUID(""))
        XCTAssertFalse(ClipboardIntelligence.isUUID("not-a-uuid"))
        XCTAssertFalse(ClipboardIntelligence.isUUID("12345678-1234-1234-1234-12345678901"))
        XCTAssertFalse(ClipboardIntelligence.isUUID("12345678-1234-1234-1234-12345678901Z"))

        // Timestamp helpers (10-digit seconds vs 13-digit milliseconds)
        let sec = ClipboardIntelligence.timestampDate("1735100000")
        XCTAssertEqual(sec?.isMilliseconds, false)
        XCTAssertEqual(sec?.date, Date(timeIntervalSince1970: 1_735_100_000))

        let paddedSec = ClipboardIntelligence.timestampDate("  1735100000  ")
        XCTAssertEqual(paddedSec?.isMilliseconds, false)
        XCTAssertEqual(paddedSec?.date, Date(timeIntervalSince1970: 1_735_100_000))

        let ms = ClipboardIntelligence.timestampDate("1735100000123")
        XCTAssertEqual(ms?.isMilliseconds, true)
        XCTAssertNotNil(ms)
        if let ms {
            XCTAssertEqual(ms.date.timeIntervalSince1970, 1_735_100_000.123, accuracy: 0.001)
        }

        XCTAssertNil(ClipboardIntelligence.timestampDate("not-a-timestamp"))
        XCTAssertNil(ClipboardIntelligence.timestampDate(""))
        XCTAssertNil(ClipboardIntelligence.timestampDate("12:30:00"))

        // URL helpers
        XCTAssertEqual(ClipboardIntelligence.urlDomain("  https://docs.example.com:8443/path  "), "docs.example.com")
        XCTAssertNil(ClipboardIntelligence.urlDomain("not a url"))
        XCTAssertEqual(
            ClipboardIntelligence.stripURLQuery("https://example.com/guide?a=1&b=2#section"),
            "https://example.com/guide"
        )
        XCTAssertEqual(
            ClipboardIntelligence.stripURLQuery("https://example.com/clean"),
            "https://example.com/clean"
        )
        XCTAssertNil(ClipboardIntelligence.stripURLQuery("not a url"))
        XCTAssertEqual(
            ClipboardIntelligence.stripURLTracking("https://example.com/p?id=7&UTM_SOURCE=mail&mc_cid=1&si=abc&ref=x&q=swift#top"),
            "https://example.com/p?id=7&q=swift#top"
        )
        XCTAssertEqual(
            ClipboardIntelligence.stripURLTracking("https://example.com/p?utm_source=x&fbclid=y&gclid=z"),
            "https://example.com/p"
        )
        XCTAssertEqual(
            ClipboardIntelligence.markdownLink("https://www.example.com/my-article_title"),
            "[My Article Title — example.com](https://www.example.com/my-article_title)"
        )
        XCTAssertEqual(
            ClipboardIntelligence.markdownLink("https://example.com/docs", title: "  Docs  "),
            "[Docs](https://example.com/docs)"
        )
        XCTAssertEqual(
            ClipboardIntelligence.markdownLink("https://example.com/docs", title: "   "),
            "[Docs — example.com](https://example.com/docs)"
        )
        XCTAssertNil(ClipboardIntelligence.markdownLink("not a url"))
    }

    func testClipboardSourceResolverRemoteAndLocal() {
        // 1. Remote Universal Clipboard with no app ID MUST NOT fall back to active Mac window
        let anonRemote = ClipboardSourceResolver.resolve(
            pasteboardTypes: ["public.utf8-plain-text", "com.apple.is-remote-clipboard"],
            explicitSourceBundleID: nil,
            frontmostAppName: "Xcode",
            frontmostBundleID: "com.apple.dt.Xcode"
        )
        XCTAssertTrue(anonRemote.isRemote)
        XCTAssertFalse(anonRemote.isMobile)
        XCTAssertEqual(anonRemote.sourceApp, "Universal Clipboard")
        XCTAssertEqual(anonRemote.sourceBundleID, ClipboardSourceResolver.remoteClipboardType)
        XCTAssertEqual(anonRemote.extraTags, ["Handoff"])

        // 2. Remote copy with iOS app UTI exposes app name & Mobile tag
        let safariIOS = ClipboardSourceResolver.resolve(
            pasteboardTypes: ["public.url", "com.apple.is-remote-clipboard", "com.apple.mobilesafari.metadata"],
            explicitSourceBundleID: nil,
            frontmostAppName: "Terminal",
            frontmostBundleID: "com.apple.Terminal"
        )
        XCTAssertTrue(safariIOS.isRemote)
        XCTAssertTrue(safariIOS.isMobile)
        XCTAssertEqual(safariIOS.sourceApp, "Safari · iPhone/iPad")
        XCTAssertEqual(safariIOS.sourceBundleID, "com.apple.mobilesafari")
        XCTAssertEqual(safariIOS.extraTags, ["Handoff", "Mobile"])

        // 3. Remote copy with explicit org.nspasteboard.source from another Mac
        let remoteMac = ClipboardSourceResolver.resolve(
            pasteboardTypes: ["public.utf8-plain-text", "com.apple.is-remote-clipboard"],
            explicitSourceBundleID: "com.microsoft.VSCode",
            frontmostAppName: "Safari",
            frontmostBundleID: "com.apple.Safari",
            appNameLookup: { id in id == "com.microsoft.VSCode" ? "VS Code" : nil }
        )
        XCTAssertTrue(remoteMac.isRemote)
        XCTAssertFalse(remoteMac.isMobile)
        XCTAssertEqual(remoteMac.sourceApp, "VS Code · Handoff")
        XCTAssertEqual(remoteMac.sourceBundleID, "com.microsoft.VSCode")
        XCTAssertEqual(remoteMac.extraTags, ["Handoff"])

        // 4. Local copy with explicit org.nspasteboard.source overrides frontmost window
        let localExplicit = ClipboardSourceResolver.resolve(
            pasteboardTypes: ["public.utf8-plain-text", "org.nspasteboard.source"],
            explicitSourceBundleID: "com.apple.Terminal",
            frontmostAppName: "Chrome",
            frontmostBundleID: "com.google.Chrome",
            appNameLookup: { id in id == "com.apple.Terminal" ? "Terminal" : nil }
        )
        XCTAssertFalse(localExplicit.isRemote)
        XCTAssertFalse(localExplicit.isMobile)
        XCTAssertEqual(localExplicit.sourceApp, "Terminal")
        XCTAssertEqual(localExplicit.sourceBundleID, "com.apple.Terminal")
        XCTAssertTrue(localExplicit.extraTags.isEmpty)

        // 5. Local copy without explicit marker falls back to Mac frontmost window
        let localFallback = ClipboardSourceResolver.resolve(
            pasteboardTypes: ["public.utf8-plain-text"],
            explicitSourceBundleID: nil,
            frontmostAppName: "VS Code",
            frontmostBundleID: "com.microsoft.VSCode"
        )
        XCTAssertFalse(localFallback.isRemote)
        XCTAssertEqual(localFallback.sourceApp, "VS Code")
        XCTAssertEqual(localFallback.sourceBundleID, "com.microsoft.VSCode")

        // 6. Generic iOS marker without known app name labels as iPhone / iPad
        let genericMobile = ClipboardSourceResolver.resolve(
            pasteboardTypes: ["public.utf8-plain-text", "com.apple.is-remote-clipboard", "com.apple.uikit.text"],
            explicitSourceBundleID: nil,
            frontmostAppName: "Slack",
            frontmostBundleID: "com.tinyspeck.macapp"
        )
        XCTAssertTrue(genericMobile.isRemote)
        XCTAssertTrue(genericMobile.isMobile)
        XCTAssertEqual(genericMobile.sourceApp, "iPhone / iPad")
        XCTAssertEqual(genericMobile.extraTags, ["Handoff", "Mobile"])

        // 7. Item icon helper distinguishes mobile vs generic handoff vs local
        let mobileItem = ClipboardItem(content: "hi", sourceApp: "Messages · iPhone/iPad", sourceBundleID: "com.apple.MobileSMS", tags: ["Handoff", "Mobile"])
        let handoffItem = ClipboardItem(content: "hi", sourceApp: "Universal Clipboard", sourceBundleID: "com.apple.is-remote-clipboard", tags: ["Handoff"])
        let localItem = ClipboardItem(content: "hi", sourceApp: "Xcode", sourceBundleID: "com.apple.dt.Xcode")
        XCTAssertEqual(ClipboardSourceResolver.symbolName(for: mobileItem), "iphone")
        XCTAssertEqual(ClipboardSourceResolver.symbolName(for: handoffItem), "laptopcomputer.and.iphone")
        XCTAssertNil(ClipboardSourceResolver.symbolName(for: localItem))
    }

    func testTextPolishPolicyEligibilityAndSanitization() {
        // Allows natural chat messages from any app (Slack, WhatsApp, browser, etc.)
        let slackItem = ClipboardItem(
            content: "hi bro can u please check the pr today before eod",
            kind: .plainText,
            sourceApp: "Slack",
            sourceBundleID: "com.tinyspeck.slackmacgap"
        )
        XCTAssertNil(TextPolishPolicy.evaluate(item: slackItem, excludedBundleIDs: ["com.1password.1password"]))

        let whatsappItem = ClipboardItem(
            content: "i am reachng office in 10 mins pls start the meeting",
            kind: .plainText,
            sourceApp: "WhatsApp",
            sourceBundleID: "net.whatsapp.WhatsApp"
        )
        XCTAssertNil(TextPolishPolicy.evaluate(item: whatsappItem))

        // Skips Vault secrets & sensitive text
        let vaultItem = ClipboardItem(
            content: "encrypted-payload",
            kind: .plainText,
            isSensitive: true,
            isEncrypted: true
        )
        XCTAssertEqual(TextPolishPolicy.evaluate(item: vaultItem), .sensitive)

        let secretText = "my api key is sk-1234567890abcdefghijklmnopqrstuv"
        XCTAssertEqual(TextPolishPolicy.evaluate(text: secretText, kind: .plainText), .sensitive)

        // Skips excluded apps
        XCTAssertEqual(
            TextPolishPolicy.evaluate(
                item: slackItem,
                excludedBundleIDs: ["com.tinyspeck.slackmacgap"]
            ),
            .excludedApp
        )

        // Skips non-prose kinds (code, url, json, markdown, sql, shell, image, fileReference)
        for nonProseKind: ContentKind in [.code, .json, .sql, .url, .shell, .markdown, .image, .fileReference, .email, .phone, .uuid, .jwt] {
            XCTAssertEqual(
                TextPolishPolicy.evaluate(
                    text: "This is long enough to otherwise pass length checks.",
                    kind: nonProseKind
                ),
                .nonProse
            )
        }

        // Skips bare file paths & reverse-DNS identifiers
        XCTAssertEqual(
            TextPolishPolicy.evaluate(text: "/Users/sunny/Documents/notes.txt", kind: .plainText),
            .nonProse
        )
        XCTAssertEqual(
            TextPolishPolicy.evaluate(text: "com.tinyspeck.slackmacgap", kind: .plainText),
            .nonProse
        )

        // Skips empty, too short (< 12 chars or < 3 words), and too long (> 2400 chars)
        XCTAssertEqual(TextPolishPolicy.evaluate(text: "   \n ", kind: .plainText), .empty)
        XCTAssertEqual(TextPolishPolicy.evaluate(text: "hi bro", kind: .plainText), .tooShort)
        XCTAssertEqual(TextPolishPolicy.evaluate(text: "supercalifragilistic", kind: .plainText), .tooShort)
        let tooLong = String(repeating: "word ", count: 500)
        XCTAssertEqual(TextPolishPolicy.evaluate(text: tooLong, kind: .plainText), .tooLong)

        // Sanitizes preamble labels, fences, and unrequested wrapper quotes
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "Polished: \"Hi, please check the PR today before EOD.\"",
                original: "hi pls check the pr today before eod"
            ),
            "Hi, please check the PR today before EOD."
        )
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "Here is the polished text:\nI'll colour the chart tomorrow.",
                original: "i will color the chart tommorow"
            ),
            "I'll colour the chart tomorrow."
        )
        // Keeps quotes when the original text itself was quoted
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "\"Please organise the meeting tomorrow.\"",
                original: "\"pls organize the meting tommorow\""
            ),
            "\"Please organise the meeting tomorrow.\""
        )

        // Strips unrequested emojis while preserving user's own emojis and currency symbols
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "Thank you for sharing the update! 😊✨ Please pay ₹5,000 by Friday.",
                original: "thanks for sharing update please pay ₹5,000 by friday"
            ),
            "Thank you for sharing the update! Please pay ₹5,000 by Friday."
        )
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "Thank you for sharing the update! 🙏✨",
                original: "thanks for sharing update 🙏"
            ),
            "Thank you for sharing the update! 🙏"
        )

        // Replaces unrequested em-dashes, spaced en-dashes, and double hyphens
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "Please review the PR — it is urgent -- thanks!",
                original: "pls review the pr it is urgent thanks"
            ),
            "Please review the PR, it is urgent, thanks!"
        )
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "We will meet from 10–11 AM – please confirm.",
                original: "we will meet from 10–11 am please confirm"
            ),
            "We will meet from 10–11 AM – please confirm."
        )
        XCTAssertEqual(
            TextPolishPolicy.sanitizeModelOutput(
                "The call is scheduled for 10–11 AM – please join on time.",
                original: "call is at 10 to 11 am please join on time"
            ),
            "The call is scheduled for 10–11 AM, please join on time."
        )

        // Allows short 3-word, 10-char messages
        XCTAssertNil(TextPolishPolicy.evaluate(text: "pls fix it", kind: .plainText))

        // Meaningful change & plausible rewrite guardrails
        XCTAssertFalse(TextPolishPolicy.isMeaningfulChange(original: "Hello world.", polished: " Hello world. \n"))
        XCTAssertTrue(TextPolishPolicy.isMeaningfulChange(original: "pls organise", polished: "Please organise"))
        XCTAssertTrue(TextPolishPolicy.isPlausibleRewrite(original: "i am coming", polished: "I am coming."))
        XCTAssertFalse(
            TextPolishPolicy.isPlausibleRewrite(
                original: "ok thanks",
                polished: String(repeating: "This model hallucinated a long explanation. ", count: 10)
            )
        )
    }

    func testTextPolishSettingsAndItemBackwardCompatibility() throws {
        // Legacy AppSettings JSON without textPolish fields decodes safely with defaults
        let legacyJSON = """
        {
          "historyLimit": 250,
          "enableAppleIntelligence": true
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.textPolishMode, .suggestOnCopy)
        XCTAssertEqual(decoded.textPolishLanguage, .system)
        XCTAssertEqual(decoded.polishTextShortcut, .defaultPolishText)
        XCTAssertEqual(decoded.polishTextShortcut.keyCode, 35)
        XCTAssertEqual(decoded.polishTextShortcutDisplay, "⌘⇧P")
        XCTAssertEqual(decoded.historyLimit, 250)

        // System language suggestion & selectable languages (19 officially supported + Hindi & Hinglish beta)
        XCTAssertTrue(TextPolishLanguage.englishLanguages.contains(.indianEnglish))
        XCTAssertEqual(TextPolishLanguage.indianLanguages, [.hinglish, .hindi])
        XCTAssertTrue(TextPolishLanguage.hindi.isBestEffort)
        XCTAssertTrue(TextPolishLanguage.hinglish.isBestEffort)
        XCTAssertFalse(TextPolishLanguage.indianEnglish.isBestEffort)
        XCTAssertTrue(TextPolishLanguage.globalLanguages.contains(.spanish))
        XCTAssertTrue(TextPolishLanguage.globalLanguages.contains(.japanese))
        XCTAssertEqual(TextPolishLanguage.selectableLanguages.count, 21)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "en-IN", locale: Locale(identifier: "en_IN")), .indianEnglish)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "en-US", locale: Locale(identifier: "en_US")), .usEnglish)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "en-GB", locale: Locale(identifier: "en_GB")), .ukEnglish)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "en-AU", locale: Locale(identifier: "en_AU")), .australianEnglish)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "es-419", locale: Locale(identifier: "es_419")), .spanish)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "fr-CA", locale: Locale(identifier: "fr_CA")), .french)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "zh-Hant-HK", locale: Locale(identifier: "zh_HK")), .chineseTraditional)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "zh-CN", locale: Locale(identifier: "zh_CN")), .chineseSimplified)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "hi-IN", locale: Locale(identifier: "hi_IN")), .hindi)
        XCTAssertEqual(TextPolishLanguage.systemSuggested(preferredLanguageIdentifier: "ru-RU", locale: Locale(identifier: "ru_RU")), .indianEnglish)
        XCTAssertEqual(TextPolishLanguage.system.resolved(preferredLanguageIdentifier: "en-US", locale: Locale(identifier: "en_US")), .usEnglish)

        // Unknown legacy language string safely falls back to `.system`
        let removedLangJSON = """
        { "textPolishLanguage": "Klingon" }
        """.data(using: .utf8)!
        let fallbackDecoded = try JSONDecoder().decode(AppSettings.self, from: removedLangJSON)
        XCTAssertEqual(fallbackDecoded.textPolishLanguage, .system)

        // Valid languages (including Hinglish and Hindi) round-trip cleanly
        var custom = decoded
        custom.textPolishLanguage = .hinglish
        let redecoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(custom))
        XCTAssertEqual(redecoded.textPolishLanguage, .hinglish)
        custom.textPolishLanguage = .hindi
        let redecodedHindi = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(custom))
        XCTAssertEqual(redecodedHindi.textPolishLanguage, .hindi)

        // CJK text without ASCII spaces is eligible for polishing
        XCTAssertNil(TextPolishPolicy.evaluate(text: "明日の会議を確認してください", kind: .plainText))

        // Polish quick action exists and defaults remain unchanged
        XCTAssertTrue(NotchQuickAction.allCases.contains(.polish))
        XCTAssertEqual(NotchQuickAction.defaults, [.copy, .pin])

        // ClipboardItem suggestion & revert helpers
        var item = ClipboardItem(content: "i am reachng late", kind: .plainText)
        XCTAssertFalse(item.hasPolishSuggestion)
        XCTAssertFalse(item.canRevertPolish)
        item.polishedContent = "I am reaching late."
        XCTAssertTrue(item.hasPolishSuggestion)
        item.originalContent = "i am reachng late"
        item.content = "I am reaching late."
        item.polishedContent = nil
        XCTAssertFalse(item.hasPolishSuggestion)
        XCTAssertTrue(item.canRevertPolish)
    }

    func testNotchDimensionsPersistenceAndFlush() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-dimensions-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = ClipboardStorage(directory: tempDir)
        var settings = AppSettings()
        settings.notchExpandedWidth = 620
        settings.notchExpandedHeight = 440
        storage.saveSettings(settings)
        storage.flush()

        let reloaded = storage.loadSettings()
        XCTAssertEqual(reloaded.notchExpandedWidth, 620)
        XCTAssertEqual(reloaded.notchExpandedHeight, 440)
    }
}
