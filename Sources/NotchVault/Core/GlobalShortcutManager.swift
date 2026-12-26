import Carbon
import NotchVaultCore
import Foundation

/// Registers system-wide macOS hotkeys using Carbon `RegisterEventHotKey`.
/// Works across all applications without requiring Accessibility permissions.
@MainActor
public final class GlobalShortcutManager {
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var handlers: [UInt32: () -> Void] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private static var sharedInstance: GlobalShortcutManager?
    private static let quickPopupHotKeyID: UInt32 = 1
    private static let workspaceHotKeyID: UInt32 = 2
    private static let polishTextHotKeyID: UInt32 = 3

    public init() {
        Self.sharedInstance = self
        installEventHandler()
    }

    private func unregisterHotKeys() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        handlers.removeAll()
    }

    public func unregisterAll() {
        unregisterHotKeys()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                guard let event else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr else { return status }
                Task { @MainActor in
                    GlobalShortcutManager.sharedInstance?.handlers[hotKeyID.id]?()
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
    }

    @discardableResult
    public func register(id: UInt32, keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) -> Bool {
        Self.sharedInstance = self
        if eventHandlerRef == nil {
            installEventHandler()
        }
        if let existing = hotKeyRefs.removeValue(forKey: id) {
            UnregisterEventHotKey(existing)
        }
        handlers.removeValue(forKey: id)
        var hotKeyRef: EventHotKeyRef?
        let signature: OSType = 0x444E_5443 // "DNTC"
        let hotKeyID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard status == noErr, let hotKeyRef else {
            return false
        }
        hotKeyRefs[id] = hotKeyRef
        handlers[id] = action
        return true
    }

    @discardableResult
    public func registerShortcuts(
        quickPopup: ShortcutBinding,
        workspace: ShortcutBinding,
        polishText: ShortcutBinding,
        onQuickPopup: @escaping () -> Void,
        onWorkspace: @escaping () -> Void,
        onPolishText: @escaping () -> Void
    ) -> (quickOK: Bool, workspaceOK: Bool, polishOK: Bool) {
        unregisterHotKeys()
        Self.sharedInstance = self
        if eventHandlerRef == nil {
            installEventHandler()
        }

        let quickOK = register(
            id: Self.quickPopupHotKeyID,
            keyCode: quickPopup.keyCode,
            modifiers: quickPopup.carbonModifiers,
            action: onQuickPopup
        )

        let workspaceOK: Bool
        if workspace.conflicts(with: quickPopup) {
            workspaceOK = false
        } else {
            workspaceOK = register(
                id: Self.workspaceHotKeyID,
                keyCode: workspace.keyCode,
                modifiers: workspace.carbonModifiers,
                action: onWorkspace
            )
        }

        let polishOK: Bool
        if polishText.conflicts(with: quickPopup) || polishText.conflicts(with: workspace) {
            polishOK = false
        } else {
            polishOK = register(
                id: Self.polishTextHotKeyID,
                keyCode: polishText.keyCode,
                modifiers: polishText.carbonModifiers,
                action: onPolishText
            )
        }

        return (quickOK: quickOK, workspaceOK: workspaceOK, polishOK: polishOK)
    }
}
