import AppKit
import Foundation
import NotchVaultCore

public enum NotchSoundCategory: String, CaseIterable, Identifiable, Sendable {
    case text = "Text"
    case code = "Code & SQL"
    case data = "JSON & API"
    case url = "Links & URLs"
    case image = "Images"
    case file = "Files & PDF"
    case color = "Colors"
    case shell = "Terminal"
    case vault = "Vault Secret"
    case delete = "Delete"

    public var id: String { rawValue }

    public var soundName: String {
        switch self {
        case .text: return "Tink"
        case .code: return "Morse"
        case .data: return "Ping"
        case .url: return "Pop"
        case .image: return "Glass"
        case .file: return "Bottle"
        case .color: return "Purr"
        case .shell: return "Submarine"
        case .vault: return "Hero"
        case .delete: return "Blow"
        }
    }

    public var systemImage: String {
        switch self {
        case .text: return "doc.plaintext"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .data: return "curlybraces"
        case .url: return "link"
        case .image: return "photo"
        case .file: return "doc.fill"
        case .color: return "paintpalette"
        case .shell: return "terminal"
        case .vault: return "lock.shield.fill"
        case .delete: return "trash"
        }
    }

    public var colorHex: String {
        switch self {
        case .text: return "#64748B"
        case .code: return "#2563EB"
        case .data: return "#F59E0B"
        case .url: return "#0EA5E9"
        case .image: return "#F43F5E"
        case .file: return "#4F46E5"
        case .color: return "#7C3AED"
        case .shell: return "#10B981"
        case .vault: return "#059669"
        case .delete: return "#F43F5E"
        }
    }

    public static func from(kind: ContentKind, isVault: Bool) -> NotchSoundCategory {
        if isVault { return .vault }
        switch kind {
        case .code, .sql, .html, .css, .xml:
            return .code
        case .json, .jwt:
            return .data
        case .url:
            return .url
        case .image:
            return .image
        case .fileReference:
            return .file
        case .hexColor:
            return .color
        case .shell:
            return .shell
        default:
            return .text
        }
    }
}

/// Plays subtle, zero-latency built-in macOS system sounds mapped to each clipboard type.
@MainActor
public final class SoundEffectsManager {
    public static let shared = SoundEffectsManager()
    private var cache: [String: NSSound] = [:]

    private init() {}

    public func play(for kind: ContentKind, isVault: Bool = false, settings: AppSettings) {
        guard settings.enableCopySounds else { return }
        let category = NotchSoundCategory.from(kind: kind, isVault: isVault)
        playNamed(category.soundName, volume: settings.soundVolume)
    }

    public func playDelete(settings: AppSettings) {
        guard settings.enableCopySounds else { return }
        playNamed(NotchSoundCategory.delete.soundName, volume: settings.soundVolume)
    }

    public func preview(_ category: NotchSoundCategory, volume: Double) {
        playNamed(category.soundName, volume: volume)
    }

    private func playNamed(_ name: String, volume: Double) {
        let clampedVolume = Float(min(1.0, max(0.05, volume)))
        let base: NSSound?
        if let cached = cache[name] {
            base = cached
        } else {
            let url = URL(fileURLWithPath: "/System/Library/Sounds/\(name).aiff")
            let loaded = NSSound(contentsOf: url, byReference: true) ?? NSSound(named: NSSound.Name(name))
            if let loaded {
                cache[name] = loaded
            }
            base = loaded
        }
        guard let base else { return }
        if base.isPlaying, let copy = base.copy() as? NSSound {
            copy.volume = clampedVolume
            copy.play()
        } else {
            base.volume = clampedVolume
            base.stop()
            base.play()
        }
    }
}
