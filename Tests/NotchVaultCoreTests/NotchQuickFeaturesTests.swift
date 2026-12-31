import Foundation
import XCTest
@testable import NotchVaultCore

final class NotchQuickFeaturesTests: XCTestCase {
    // MARK: - Burn Clip Expiry
    func testClipboardItemBackwardCompatibleDecodingWithoutExpiresAt() throws {
        let legacyJSON = """
        {
          "id": "11111111-1111-1111-1111-111111111111",
          "content": "legacy clip",
          "kind": "Plain Text",
          "timestamp": "2026-01-01T12:00:00Z",
          "isPinned": false,
          "isSensitive": false,
          "characterCount": 11,
          "isSnippet": false
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let item = try decoder.decode(ClipboardItem.self, from: Data(legacyJSON.utf8))
        XCTAssertNil(item.expiresAt)
        XCTAssertFalse(item.isBurnClip)
        XCTAssertFalse(item.isExpired())
        XCTAssertNil(item.remainingBurnSeconds())
        XCTAssertNil(item.burnCountdownLabel())
    }

    func testClipboardItemBurnClipHelpers() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let normal = ClipboardItem(content: "stay forever")
        XCTAssertFalse(normal.isBurnClip)
        XCTAssertFalse(normal.isExpired(relativeTo: now))
        XCTAssertNil(normal.remainingBurnSeconds(relativeTo: now))
        XCTAssertNil(normal.burnCountdownLabel(relativeTo: now))

        let active = ClipboardItem(content: "temp otp", expiresAt: now.addingTimeInterval(41.2))
        XCTAssertTrue(active.isBurnClip)
        XCTAssertFalse(active.isExpired(relativeTo: now))
        XCTAssertEqual(active.remainingBurnSeconds(relativeTo: now), 42)
        XCTAssertEqual(active.burnCountdownLabel(relativeTo: now), "0:42")

        let minutes = ClipboardItem(content: "temp note", expiresAt: now.addingTimeInterval(245))
        XCTAssertEqual(minutes.remainingBurnSeconds(relativeTo: now), 245)
        XCTAssertEqual(minutes.burnCountdownLabel(relativeTo: now), "4:05")

        let exactExpiry = ClipboardItem(content: "now expired", expiresAt: now)
        XCTAssertTrue(exactExpiry.isExpired(relativeTo: now))
        XCTAssertEqual(exactExpiry.remainingBurnSeconds(relativeTo: now), 0)
        XCTAssertEqual(exactExpiry.burnCountdownLabel(relativeTo: now), "0:00")

        let past = ClipboardItem(content: "long gone", expiresAt: now.addingTimeInterval(-30))
        XCTAssertTrue(past.isExpired(relativeTo: now))
        XCTAssertEqual(past.remainingBurnSeconds(relativeTo: now), 0)
        XCTAssertEqual(past.burnCountdownLabel(relativeTo: now), "0:00")
    }

    func testClipboardItemExpiresAtCodableRoundTrip() throws {
        let expiry = Date(timeIntervalSince1970: 1_800_000_000)
        let original = ClipboardItem(content: "secret code", expiresAt: expiry)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(original)
        let decoded = try decoder.decode(ClipboardItem.self, from: data)
        XCTAssertEqual(decoded.expiresAt, expiry)
        XCTAssertTrue(decoded.isBurnClip)
    }

    // MARK: - Shelf Models
    func testTrayItemCodableRoundTripAndSubtitles() throws {
        let tempFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-tray-test-\(UUID().uuidString).pdf")
        try Data("pdf-bytes".utf8).write(to: tempFile)
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let fileItem = TrayItem(
            kind: .file,
            title: "spec.pdf",
            filePath: tempFile.path,
            byteSize: 2048,
            addedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        XCTAssertTrue(fileItem.fileExists)
        XCTAssertEqual(fileItem.subtitle, ClipboardIntelligence.humanByteSize(2048))

        let missingFile = TrayItem(kind: .file, title: "gone.txt", filePath: "/nonexistent/path/gone.txt")
        XCTAssertFalse(missingFile.fileExists)
        XCTAssertEqual(missingFile.subtitle, "TXT file")

        let imageDefault = TrayItem(kind: .image, title: "Screenshot", imageFileName: "shot.png")
        XCTAssertEqual(imageDefault.subtitle, "Image")

        let imageDimensions = TrayItem(kind: .image, title: "Banner", textContent: "1920×1080", imageFileName: "banner.png")
        XCTAssertEqual(imageDimensions.subtitle, "1920×1080")

        let urlItem = TrayItem(kind: .url, title: "Docs", textContent: "https://notchvault.app/guide?tab=1")
        XCTAssertEqual(urlItem.subtitle, "notchvault.app")

        let textItem = TrayItem(kind: .text, title: "Note", textContent: "Hello world")
        XCTAssertEqual(textItem.subtitle, "11 chars")

        let singleChar = TrayItem(kind: .text, title: "Char", textContent: "A")
        XCTAssertEqual(singleChar.subtitle, "1 char")

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let decoded = try decoder.decode(TrayItem.self, from: encoder.encode(fileItem))
        XCTAssertEqual(decoded, fileItem)
    }

    func testBurnDurationAndPasteQueueEntry() {
        XCTAssertEqual(BurnDuration.allCases.map(\.rawValue), [30, 60, 300, 900])
        XCTAssertEqual(BurnDuration.allCases.map(\.shortLabel), ["30s", "1m", "5m", "15m"])
        XCTAssertEqual(BurnDuration.allCases.map(\.displayName), ["30 seconds", "1 minute", "5 minutes", "15 minutes"])
        XCTAssertEqual(BurnDuration.fiveMinutes.id, 300)

        let itemID = UUID()
        let entry = PasteQueueEntry(itemID: itemID, label: "API URL", preview: "https://example.com", kind: .url)
        XCTAssertEqual(entry.itemID, itemID)
        XCTAssertEqual(entry.kind, .url)
    }

    // MARK: - Quick Transforms Availability
    func testAvailableTransformsByContentKind() {
        let jsonItem = ClipboardItem(content: #"{"b":2,"a":1}"#, kind: .json)
        let jsonTransforms = NotchQuickTransforms.availableTransforms(for: jsonItem)
        XCTAssertTrue(jsonTransforms.contains(.formatJSON))
        XCTAssertTrue(jsonTransforms.contains(.minifyJSON))
        XCTAssertTrue(jsonTransforms.contains(.plainText))
        XCTAssertTrue(jsonTransforms.contains(.uppercase))

        let urlItem = ClipboardItem(content: "https://notchvault.app/docs?utm_source=x&tab=2", kind: .url)
        let urlTransforms = NotchQuickTransforms.availableTransforms(for: urlItem)
        XCTAssertTrue(urlTransforms.contains(.stripTracking))
        XCTAssertFalse(urlTransforms.contains(.formatJSON))

        let base64 = ClipboardIntelligence.encodeBase64("Hello NotchVault Clipboard!")
        let b64Item = ClipboardItem(content: base64, kind: .base64)
        XCTAssertTrue(NotchQuickTransforms.availableTransforms(for: b64Item).contains(.decodeBase64))

        let jwt = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJkZXZfOTk4MSIsImV4cCI6MTg5MzQ1NjAwMH0.signature_part_123"
        let jwtItem = ClipboardItem(content: jwt, kind: .jwt)
        let jwtTransforms = NotchQuickTransforms.availableTransforms(for: jwtItem)
        XCTAssertTrue(jwtTransforms.contains(.decodeJWT))
        XCTAssertFalse(jwtTransforms.contains(.decodeBase64))

        let colorItem = ClipboardItem(content: "#0A84FF", kind: .hexColor)
        let colorTransforms = NotchQuickTransforms.availableTransforms(for: colorItem)
        XCTAssertTrue(colorTransforms.contains(.colorRGB))
        XCTAssertTrue(colorTransforms.contains(.colorSwiftUI))
        XCTAssertTrue(colorTransforms.contains(.colorHex))
        XCTAssertTrue(colorTransforms.contains(.colorHSL))

        let plainItem = ClipboardItem(content: "hello world", kind: .plainText)
        let plainTransforms = NotchQuickTransforms.availableTransforms(for: plainItem)
        XCTAssertEqual(
            plainTransforms,
            [.plainText, .uppercase, .lowercase, .titleCase, .camelCase, .snakeCase]
        )

        let vaultItem = ClipboardItem(content: "sealed", kind: .plainText, isEncrypted: true, maskedPreview: "••••")
        XCTAssertEqual(NotchQuickTransforms.availableTransforms(for: vaultItem), [])

        let imageItem = ClipboardItem(content: "", kind: .image, imageFileName: "pic.png")
        XCTAssertEqual(NotchQuickTransforms.availableTransforms(for: imageItem), [])

        let fileItem = ClipboardItem(content: "/tmp/file.txt", kind: .fileReference, filePaths: ["/tmp/file.txt"])
        XCTAssertEqual(NotchQuickTransforms.availableTransforms(for: fileItem), [])

        let emptyItem = ClipboardItem(content: "   \n  ", kind: .plainText)
        XCTAssertEqual(NotchQuickTransforms.availableTransforms(for: emptyItem), [])
    }

    // MARK: - Quick Transforms Apply
    func testApplySmartTransforms() {
        let formatted = NotchQuickTransforms.apply(.formatJSON, to: #"{"b":2,"a":1}"#)
        XCTAssertNotNil(formatted)
        XCTAssertTrue(formatted?.contains("\n") == true)

        let minified = NotchQuickTransforms.apply(.minifyJSON, to: formatted ?? "")
        XCTAssertEqual(minified, #"{"a":1,"b":2}"#)

        let encoded = ClipboardIntelligence.encodeBase64("Hello NotchVault!")
        XCTAssertEqual(NotchQuickTransforms.apply(.decodeBase64, to: encoded), "Hello NotchVault!")

        let jwt = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJkZXZfOTk4MSIsImV4cCI6MTg5MzQ1NjAwMH0.signature_part_123"
        let jwtPayload = NotchQuickTransforms.apply(.decodeJWT, to: jwt)
        XCTAssertNotNil(jwtPayload)
        XCTAssertTrue(jwtPayload?.contains("dev_9981") == true)

        let trackedURL = "https://notchvault.app/docs?utm_source=twitter&tab=info&fbclid=abc123"
        XCTAssertEqual(
            NotchQuickTransforms.apply(.stripTracking, to: trackedURL),
            "https://notchvault.app/docs?tab=info"
        )
        XCTAssertNil(NotchQuickTransforms.apply(.stripTracking, to: "not a url"))

        let sql = NotchQuickTransforms.apply(.formatSQL, to: "SELECT id, name FROM users WHERE active = 1 AND role = 'admin'")
        XCTAssertNotNil(sql)
        XCTAssertTrue(sql?.contains("\nFROM") == true)
        XCTAssertTrue(sql?.contains("\nWHERE") == true)
        XCTAssertNil(NotchQuickTransforms.apply(.formatSQL, to: "just plain text"))

        let convertedTS = NotchQuickTransforms.apply(.convertTimestamp, to: "1735100000")
        XCTAssertNotNil(convertedTS)
        XCTAssertTrue(convertedTS?.contains("ISO:") == true)
        XCTAssertNil(NotchQuickTransforms.apply(.convertTimestamp, to: "42"))
        XCTAssertNotNil(NotchQuickTransforms.shortTimestampDate("1735100000"))
        XCTAssertNil(NotchQuickTransforms.shortTimestampDate("invalid"))
    }

    func testApplyPlainTextNormalization() {
        let html = "  <div><p>Hello&nbsp;<strong>world</strong>!</p><script>alert(1)</script><p>Line&nbsp;2</p></div>  "
        let cleanedHTML = NotchQuickTransforms.apply(.plainText, to: html)
        XCTAssertEqual(cleanedHTML, "Hello world!\nLine 2")

        let messy = "  first line   \r\nsecond\u{00A0}line\t \rthird line  \n"
        XCTAssertEqual(NotchQuickTransforms.apply(.plainText, to: messy), "first line\nsecond line\nthird line")
    }

    func testApplyColorAndTextCaseTransforms() {
        XCTAssertEqual(NotchQuickTransforms.apply(.colorRGB, to: "#0A84FF"), "rgb(10, 132, 255)")
        XCTAssertEqual(NotchQuickTransforms.apply(.colorSwiftUI, to: "#0A84FF"), "Color(red: 0.04, green: 0.52, blue: 1.00)")
        XCTAssertEqual(NotchQuickTransforms.apply(.colorHex, to: "rgb(10, 132, 255)"), "#0A84FF")
        XCTAssertEqual(NotchQuickTransforms.apply(.colorHSL, to: "#0A84FF"), "hsl(210, 100%, 52%)")

        XCTAssertEqual(NotchQuickTransforms.apply(.uppercase, to: "hello world"), "HELLO WORLD")
        XCTAssertEqual(NotchQuickTransforms.apply(.lowercase, to: "HELLO WORLD"), "hello world")
        XCTAssertEqual(NotchQuickTransforms.apply(.titleCase, to: "hello notch vault"), "Hello Notch Vault")
        XCTAssertEqual(NotchQuickTransforms.apply(.camelCase, to: "hello notch vault"), "helloNotchVault")
        XCTAssertEqual(NotchQuickTransforms.apply(.snakeCase, to: "hello notch vault"), "hello_notch_vault")

        XCTAssertEqual(NotchQuickTransforms.formatCountdown(seconds: 42), "0:42")
        XCTAssertEqual(NotchQuickTransforms.formatCountdown(seconds: 65), "1:05")
        XCTAssertEqual(NotchQuickTransforms.formatCountdown(seconds: -3), "0:00")
    }

    // MARK: - Storage Persistence
    func testStorageTrayScratchpadAndWipeAllData() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-storage-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = ClipboardStorage(directory: tempDir)
        XCTAssertEqual(storage.loadTray(), [])
        XCTAssertEqual(storage.loadScratchpad(), "")

        let addedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let trayItems = [
            TrayItem(kind: .text, title: "Quick note", textContent: "Remember to deploy", addedAt: addedAt),
            TrayItem(kind: .url, title: "Docs", textContent: "https://notchvault.app", addedAt: addedAt)
        ]
        storage.saveTray(trayItems)
        XCTAssertEqual(storage.loadTray(), trayItems)

        let note = "Scratchpad line 1\nScratchpad line 2 🚀"
        storage.saveScratchpad(note)
        XCTAssertEqual(storage.loadScratchpad(), note)

        // Corrupt tray.json should back up and return empty array.
        let trayURL = tempDir.appendingPathComponent("tray.json")
        try Data("{corrupt json".utf8).write(to: trayURL)
        XCTAssertEqual(storage.loadTray(), [])
        let entriesAfterCorrupt = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertTrue(entriesAfterCorrupt.contains { $0.hasPrefix("tray.corrupt-") })

        // wipeAllData clears tray, scratchpad, and backups.
        storage.saveTray(trayItems)
        storage.saveScratchpad(note)
        _ = storage.loadScratchpad()
        try storage.wipeAllData()
        XCTAssertEqual(storage.loadTray(), [])
        XCTAssertEqual(storage.loadScratchpad(), "")
    }

    func testMultiNotesStorageMigrationAndCorruptionRecovery() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchvault-notes-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = ClipboardStorage(directory: tempDir)

        // Fresh install returns a single empty note.
        let initial = storage.loadNotes()
        XCTAssertEqual(initial.count, 1)
        XCTAssertTrue(initial[0].isBlank)
        XCTAssertEqual(initial[0].displayTitle, "Untitled")

        // Legacy scratchpad.txt migrates automatically when notes.json does not exist.
        storage.saveScratchpad("• Legacy note\nSecond line")
        storage.flush()
        let migrated = storage.loadNotes()
        XCTAssertEqual(migrated.count, 1)
        XCTAssertEqual(migrated[0].content, "• Legacy note\nSecond line")
        XCTAssertEqual(migrated[0].displayTitle, "Legacy note")

        // Multiple notes round-trip through notes.json and take precedence over legacy scratchpad.txt.
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let savedNotes = [
            ScratchpadNote(content: "1. First checklist item that is quite long", createdAt: now, updatedAt: now),
            ScratchpadNote(content: "API keys rotation", createdAt: now, updatedAt: now)
        ]
        storage.saveNotes(savedNotes)
        storage.flush()
        let loaded = storage.loadNotes()
        XCTAssertEqual(loaded, savedNotes)
        XCTAssertEqual(loaded[0].displayTitle, "First checklist i…")
        XCTAssertEqual(loaded[1].displayTitle, "API keys rotation")

        // Corrupt notes.json backs up the bad file and falls back to legacy scratchpad.txt.
        let notesURL = tempDir.appendingPathComponent("notes.json")
        try Data("{corrupt".utf8).write(to: notesURL)
        let recovered = storage.loadNotes()
        XCTAssertEqual(recovered.count, 1)
        XCTAssertEqual(recovered[0].content, "• Legacy note\nSecond line")
        let entries = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertTrue(entries.contains { $0.hasPrefix("notes.corrupt-") })

        // wipeAllData removes notes.json and legacy scratchpad.txt.
        try storage.wipeAllData()
        let afterWipe = storage.loadNotes()
        XCTAssertEqual(afterWipe.count, 1)
        XCTAssertTrue(afterWipe[0].isBlank)
    }

    func testScratchpadFormattingBulletsNumberingAndSmartReturn() {
        // Empty note inserts starter bullet / number and positions caret after prefix.
        let emptyBullet = ScratchpadFormatting.toggleBullets(in: "", selectedRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(emptyBullet.text, "• ")
        XCTAssertEqual(emptyBullet.selectedRange, NSRange(location: 2, length: 0))

        let emptyNum = ScratchpadFormatting.toggleNumbering(in: "", selectedRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(emptyNum.text, "1. ")
        XCTAssertEqual(emptyNum.selectedRange, NSRange(location: 3, length: 0))

        // Multi-line bullet toggle on, convert to numbered, toggle off.
        let plain = "Alpha\nBeta\nGamma"
        let full = NSRange(location: 0, length: (plain as NSString).length)
        let bulleted = ScratchpadFormatting.toggleBullets(in: plain, selectedRange: full)
        XCTAssertEqual(bulleted.text, "• Alpha\n• Beta\n• Gamma")
        XCTAssertEqual(ScratchpadFormatting.currentLineListKind(in: bulleted.text, selectedRange: NSRange(location: 2, length: 0)), .bullet)

        let numbered = ScratchpadFormatting.toggleNumbering(in: bulleted.text, selectedRange: bulleted.selectedRange)
        XCTAssertEqual(numbered.text, "1. Alpha\n2. Beta\n3. Gamma")
        XCTAssertEqual(ScratchpadFormatting.currentLineListKind(in: numbered.text, selectedRange: NSRange(location: 10, length: 0)), .numbered)

        let unnumbered = ScratchpadFormatting.toggleNumbering(in: numbered.text, selectedRange: numbered.selectedRange)
        XCTAssertEqual(unnumbered.text, plain)
        XCTAssertNil(ScratchpadFormatting.currentLineListKind(in: unnumbered.text, selectedRange: NSRange(location: 0, length: 0)))

        // Trailing blank line after newline inserts list prefix properly.
        let trailing = "First\n"
        let trailingLen = (trailing as NSString).length
        let trailingBullet = ScratchpadFormatting.toggleBullets(in: trailing, selectedRange: NSRange(location: trailingLen, length: 0))
        XCTAssertEqual(trailingBullet.text, "First\n• ")

        // Smart return continues bullet and exits empty bullet.
        let bulletLine = "• Buy milk"
        let nextBullet = ScratchpadFormatting.handleReturn(in: bulletLine, caretLocation: (bulletLine as NSString).length)
        XCTAssertEqual(nextBullet?.text, "• Buy milk\n• ")
        let exitedBullet = ScratchpadFormatting.handleReturn(in: "• ", caretLocation: 2)
        XCTAssertEqual(exitedBullet?.text, "")
        XCTAssertEqual(exitedBullet?.selectedRange, NSRange(location: 0, length: 0))

        // Smart return increments numbered list and renumbers following contiguous items.
        let numberedList = "1. One\n2. Two"
        let inserted = ScratchpadFormatting.handleReturn(in: numberedList, caretLocation: ("1. One" as NSString).length)
        XCTAssertEqual(inserted?.text, "1. One\n2. \n3. Two")

        // Single-line numbering after a numbered line continues sequence.
        let cont = "1. One\nTwo"
        let contStart = ("1. One\n" as NSString).length
        let contResult = ScratchpadFormatting.toggleNumbering(in: cont, selectedRange: NSRange(location: contStart, length: 0))
        XCTAssertEqual(contResult.text, "1. One\n2. Two")

        // Unicode / emoji UTF-16 range safety.
        let unicode = "🚀 लॉन्च\nनमस्ते"
        let unicodeRes = ScratchpadFormatting.toggleBullets(in: unicode, selectedRange: NSRange(location: 0, length: (unicode as NSString).length))
        XCTAssertEqual(unicodeRes.text, "• 🚀 लॉन्च\n• नमस्ते")
    }
}
