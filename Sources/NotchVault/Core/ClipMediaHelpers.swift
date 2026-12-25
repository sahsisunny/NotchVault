import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import PDFKit
import UniformTypeIdentifiers
import Vision

public struct PDFSummaryInfo: Sendable {
    public let pageCount: Int
    public let fileSize: Int64
    public let textSample: String
}

/// 100% local macOS helpers for QR codes, Vision OCR, PDF thumbnails & text,
/// Quick Look, Zip archiving, and Save dialogs.
@MainActor
public enum ClipMediaHelpers {
    private static let ciContext = CIContext()

    // MARK: - QR Code
    public static func generateQRCode(from string: String, dimension: CGFloat = 220) -> NSImage? {
        guard let data = string.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scale = max(1, dimension / output.extent.width)
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cgImage = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: dimension, height: dimension))
    }

    // MARK: - Vision OCR
    public static func extractText(from image: NSImage) async -> String? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let cgImage = bitmap.cgImage else { return nil }

        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
                let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                let joined = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                return joined.isEmpty ? nil : joined
            } catch {
                return nil
            }
        }.value
    }

    // MARK: - Image Save
    public static func saveImage(_ image: NSImage, suggestedName: String = "clip") -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(suggestedName).png"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let data = bitmap.representation(using: .png, properties: [:]) else {
            return false
        }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    // MARK: - PDF Helpers
    public static func pdfInfo(for path: String) -> (thumbnail: NSImage?, summary: PDFSummaryInfo)? {
        let url = URL(fileURLWithPath: path)
        guard let doc = PDFDocument(url: url) else { return nil }
        let attrs = (try? FileManager.default.attributesOfItem(atPath: path)) ?? [:]
        let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        let thumb = doc.page(at: 0)?.thumbnail(of: NSSize(width: 240, height: 310), for: .cropBox)
        let text = extractPDFText(doc: doc, maxPages: 4)
        return (thumb, PDFSummaryInfo(pageCount: doc.pageCount, fileSize: size, textSample: text))
    }

    public static func extractPDFText(path: String, maxPages: Int = 10) -> String? {
        guard let doc = PDFDocument(url: URL(fileURLWithPath: path)) else { return nil }
        let text = extractPDFText(doc: doc, maxPages: maxPages).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private static func extractPDFText(doc: PDFDocument, maxPages: Int) -> String {
        let count = min(doc.pageCount, maxPages)
        var chunks: [String] = []
        for idx in 0..<count {
            if let s = doc.page(at: idx)?.string, !s.isEmpty {
                chunks.append(s)
            }
        }
        return chunks.joined(separator: "\n\n")
    }

    // MARK: - File Size, Quick Look, Zip, Terminal, Save Code
    public static func fileSize(at path: String) -> Int64 {
        let attrs = (try? FileManager.default.attributesOfItem(atPath: path)) ?? [:]
        return (attrs[.size] as? NSNumber)?.int64Value ?? 0
    }

    public static func quickLook(paths: [String]) {
        guard !paths.isEmpty else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/qlmanage")
        process.arguments = ["-p"] + paths
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try? process.run()
    }

    public static func quickLook(image: NSImage) {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("notchvault-preview-\(UUID().uuidString).png")
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let data = bitmap.representation(using: .png, properties: [:]) else { return }
        do {
            try data.write(to: tempURL, options: .atomic)
            quickLook(paths: [tempURL.path])
        } catch {
            return
        }
    }

    public static func zipFiles(paths: [String]) -> URL? {
        guard !paths.isEmpty else { return nil }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        let baseName = paths.count == 1
            ? URL(fileURLWithPath: paths[0]).deletingPathExtension().lastPathComponent
            : "notchvault-archive"
        panel.nameFieldStringValue = "\(baseName).zip"
        guard panel.runModal() == .OK, let dest = panel.url else { return nil }

        try? FileManager.default.removeItem(at: dest)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        process.arguments = ["-r", "-j", dest.path] + paths
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? dest : nil
        } catch {
            return nil
        }
    }

    public static func saveTextAsFile(_ text: String, suggestedName: String = "snippet", ext: String = "txt") -> Bool {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(suggestedName).\(ext)"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        return (try? text.write(to: url, atomically: true, encoding: .utf8)) != nil
    }

    public static func runInTerminal(_ command: String) {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let scriptSource = "tell application \"Terminal\"\nactivate\ndo script \"\(escaped)\"\nend tell"
        if let script = NSAppleScript(source: scriptSource) {
            var error: NSDictionary?
            script.executeAndReturnError(&error)
        }
    }
}
