import AppKit
import Foundation
import ServiceManagement

/// Manages native macOS Launch at Login registration via `SMAppService.mainApp`.
/// Requires macOS 14+ (supported by Package.swift) and zero third-party dependencies.
@MainActor
public final class LaunchAtLoginManager: ObservableObject {
    public static let shared = LaunchAtLoginManager()

    public enum Status: Equatable, Sendable {
        case enabled
        case requiresApproval
        case notRegistered
        case notFound
        case unavailable(String)
    }

    @Published public private(set) var status: Status = .notRegistered
    @Published public private(set) var errorMessage: String?

    nonisolated(unsafe) private var activeObserver: NSObjectProtocol?

    public var isEnabled: Bool {
        status == .enabled
    }

    public var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    private init() {
        refresh()
        activeObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    deinit {
        if let activeObserver {
            NotificationCenter.default.removeObserver(activeObserver)
        }
    }

    public func refresh() {
        guard isBundledApp else {
            status = .unavailable("Launch at Login requires running from NotchVault.app (e.g. inside /Applications).")
            return
        }

        switch SMAppService.mainApp.status {
        case .enabled:
            status = .enabled
            errorMessage = nil
        case .requiresApproval:
            status = .requiresApproval
            errorMessage = nil
        case .notRegistered:
            status = .notRegistered
        case .notFound:
            status = .notFound
        @unknown default:
            status = .notRegistered
        }
    }

    public func setEnabled(_ enabled: Bool) {
        errorMessage = nil

        guard isBundledApp else {
            status = .unavailable("Move NotchVault.app to /Applications to enable Launch at Login.")
            errorMessage = "Move NotchVault.app to /Applications to enable Launch at Login."
            return
        }

        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled || SMAppService.mainApp.status == .requiresApproval {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            errorMessage = enabled
                ? "Could not enable Launch at Login. Move NotchVault.app to /Applications and try again."
                : "Could not disable Launch at Login. You can toggle it in System Settings → General → Login Items."
        }

        refresh()
    }

    public func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
