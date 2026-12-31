import AppKit
import Combine
import SwiftUI
import NotchVaultCore

@main
struct NotchVaultMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

/// Custom NSHostingView that passes mouse clicks straight through transparent areas
/// below the collapsed notch pill so apps underneath remain 100% clickable.
final class PassThroughNotchHostingView<Content: View>: NSHostingView<Content> {
    var activeRectInViewTopCenter: CGSize = CGSize(width: 280, height: 32)

    /// Computes the active notch rect anchored at the TOP-CENTER edge,
    /// correctly handling both flipped (`isFlipped == true`) and unflipped coordinate spaces.
    var activeNotchRect: NSRect {
        let activeW = min(bounds.width, activeRectInViewTopCenter.width)
        let activeH = min(bounds.height, activeRectInViewTopCenter.height)
        let minX = (bounds.width - activeW) / 2.0
        let minY = isFlipped ? 0 : (bounds.height - activeH)
        return NSRect(x: minX, y: minY, width: activeW, height: activeH)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if isPreviewingSize {
            return nil
        }
        let local = convert(point, from: superview)
        return activeNotchRect.contains(local) ? super.hitTest(point) : nil
    }
    var isPreviewingSize: Bool = false
}

/// Flipped, clipping root container that keeps `PassThroughNotchHostingView` pinned at a constant
/// `(0, 0, panelWidth, panelHeight)` frame even while the backing `NSPanel` collapses to menu-bar height.
/// This eliminates horizontal/vertical origin jumps and SwiftUI layout-centering animations on reveal.
final class NotchCanvasContainerView: NSView {
    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard bounds.contains(local) else { return nil }
        for subview in subviews.reversed() {
            if let hit = subview.hitTest(local) {
                return hit
            }
        }
        return nil
    }
}

/// Floating NSPanel that accepts keyboard input (e.g. Quick Search TextField)
/// WITHOUT activating the entire app or pulling the Workspace window forward.
final class KeyablePanel: NSPanel {
    var allowsKeyStatus: Bool = true
    override var canBecomeKey: Bool { allowsKeyStatus }
    override var canBecomeMain: Bool { false }
}

/// Nonisolated helpers so Swift 6 does not insert `@MainActor` executor trap assertions
/// into AppKit `NSEvent` / `GlobalObserverHandler` blocks.
private enum EventMonitorHelper {
    static func addGlobalClickMonitor(_ handler: @escaping @Sendable (NSPoint) -> Void) -> Any? {
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
            let point = NSEvent.mouseLocation
            DispatchQueue.main.async {
                handler(point)
            }
        }
    }

    static func addLocalClickMonitor(_ handler: @escaping @Sendable (NSPoint, Int) -> Void) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { event in
            let point = NSEvent.mouseLocation
            let windowNumber = event.windowNumber
            DispatchQueue.main.async {
                handler(point, windowNumber)
            }
            return event
        }
    }

    static func addLocalKeyDownMonitor(_ handler: @escaping @MainActor (UInt16, NSEvent.ModifierFlags) -> Bool) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard Thread.isMainThread else { return event }
            let keyCode = event.keyCode
            let rawFlags = event.modifierFlags.rawValue
            let handled = MainActor.assumeIsolated {
                handler(keyCode, NSEvent.ModifierFlags(rawValue: rawFlags))
            }
            return handled ? nil : event
        }
    }

    static func addGlobalMouseMoveMonitor(_ handler: @escaping @Sendable (NSPoint) -> Void) -> Any? {
        NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]) { _ in
            let point = NSEvent.mouseLocation
            DispatchQueue.main.async {
                handler(point)
            }
        }
    }

    static func addLocalMouseMoveMonitor(_ handler: @escaping @Sendable (NSPoint) -> Void) -> Any? {
        NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged]) { event in
            let point = NSEvent.mouseLocation
            DispatchQueue.main.async {
                handler(point)
            }
            return event
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let store = ClipboardStore()
    private let notchHoverState = NotchHoverState()
    private let notchInteraction = NotchInteractionState()
    private let shortcuts = GlobalShortcutManager()
    private var cancellables = Set<AnyCancellable>()
    private var workspaceWindow: NSWindow?
    private var notchPanel: KeyablePanel?
    private var notchHostingView: PassThroughNotchHostingView<NotchPanelView>?
    private var quickPopupPanel: KeyablePanel?
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?
    private var fileMainMenu: NSMenu?
    private var viewMainMenu: NSMenu?
    private var appearanceMainSubmenu: NSMenu?
    private var polishMainMenuItem: NSMenuItem?
    private var monitoringMainMenuItem: NSMenuItem?
    private var notchMainMenuItem: NSMenuItem?

    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var globalMouseMoveMonitor: Any?
    private var localMouseMoveMonitor: Any?
    private var localKeyMonitor: Any?
    private var defaultNotificationObservers: [NSObjectProtocol] = []
    private var workspaceNotificationObservers: [NSObjectProtocol] = []
    private var titlebarAligner: TitlebarSeparatorAligner?
    private var wakeRefreshTask: Task<Void, Never>?
    private var workspaceActivationTask: Task<Void, Never>?
    private var notchPanelShrinkTask: Task<Void, Never>?
    private var isNotchShellExpanded = false
    private var isNotchPanelUsingFullCanvas = false
    private var lastNotchGeometry: NotchGeometry?
    private var lastQuickPopupOpenDate: Date = .distantPast

    private let panelWidth: CGFloat = 720
    private let panelHeight: CGFloat = 580

    private static let commandDigitRowMap: [UInt16: Int] = [
        18: 0, // 1
        19: 1, // 2
        20: 2, // 3
        21: 3, // 4
        23: 4, // 5
        22: 5, // 6
        26: 6, // 7
        28: 7, // 8
        25: 8  // 9
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Apply the new NotchVault icon to the Dock, App Switcher, dialogs, and About panel
        if let appIcon = NotchVaultAppIcon.nsImage {
            NSApp.applicationIconImage = appIcon
        }
        // Launch silently in the MacBook notch & menu bar — keep running in background until explicitly quit
        NSApp.setActivationPolicy(.accessory)
        ProcessInfo.processInfo.disableAutomaticTermination("Keep NotchVault monitoring clipboard in the background")
        ProcessInfo.processInfo.disableSuddenTermination()
        setupMainMenu()
        setupMenuBar()
        setupNotchPanel()
        setupWorkspaceWindow()
        setupGlobalShortcuts()
        setupOutsideClickMonitors()
        observeSettingsAndScreens()

        if !store.settings.hasCompletedOnboarding {
            openWorkspace()
        }

        UpdateManager.shared.configureBackgroundChecks(
            autoCheckEnabled: { [weak self] in self?.store.settings.autoCheckUpdates ?? false },
            autoInstallEnabled: { [weak self] in self?.store.settings.autoInstallUpdates ?? false },
            onUpdateFound: { [weak self] release in
                self?.store.showToast("Update available: NotchVault \(release.tagName)")
            }
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag || workspaceWindow?.isMiniaturized == true {
            openWorkspace()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        UpdateManager.shared.stopBackgroundChecks()
        wakeRefreshTask?.cancel()
        wakeRefreshTask = nil
        workspaceActivationTask?.cancel()
        workspaceActivationTask = nil
        notchPanelShrinkTask?.cancel()
        notchPanelShrinkTask = nil
        titlebarAligner?.invalidate()
        titlebarAligner = nil
        store.stopMonitoring()
        store.flushPendingScratchpadSave()
        store.storage.flush()
        store.onShortcutsChanged = nil
        store.onWillShowLiveNotchEvent = nil
        notchInteraction.onRequestPanelKeyFocus = nil
        notchInteraction.onResignPanelKeyFocus = nil
        shortcuts.unregisterAll()
        if let m = globalClickMonitor { NSEvent.removeMonitor(m) }
        if let m = localClickMonitor { NSEvent.removeMonitor(m) }
        if let m = globalMouseMoveMonitor { NSEvent.removeMonitor(m) }
        if let m = localMouseMoveMonitor { NSEvent.removeMonitor(m) }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m) }
        for token in defaultNotificationObservers {
            NotificationCenter.default.removeObserver(token)
        }
        defaultNotificationObservers.removeAll()
        for token in workspaceNotificationObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        workspaceNotificationObservers.removeAll()
    }

    private func setupOutsideClickMonitors() {
        let handleOutsideClick: @Sendable (NSPoint, Int?) -> Void = { [weak self] screenPoint, clickedWindowNumber in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if self.store.isPreviewingNotchSize {
                        if !self.isClickInsideNotchDimensionsCard(screenPoint: screenPoint, clickedWindowNumber: clickedWindowNumber) {
                            self.store.endNotchSizePreview()
                        }
                    } else if self.store.isNotchExpanded,
                              !self.notchInteraction.isInteractionLocked,
                              !self.isWindowOwnedByNotchPanel(clickedWindowNumber),
                              let panel = self.notchPanel,
                              let hosting = self.notchHostingView {
                        let windowPoint = panel.convertPoint(fromScreen: screenPoint)
                        let viewPoint = hosting.convert(windowPoint, from: nil)
                        if !hosting.activeNotchRect.contains(viewPoint) {
                            let isInstant = self.store.settings.reduceMotionOverride || self.store.settings.notchOpenAnimationStyle == .none
                            if isInstant {
                                self.store.isNotchExpanded = false
                            } else {
                                withAnimation(NotchVaultMotion.notchMorph) {
                                    self.store.isNotchExpanded = false
                                }
                            }
                        }
                    }
                    if let popup = self.quickPopupPanel, popup.isVisible {
                        if Date().timeIntervalSince(self.lastQuickPopupOpenDate) > 0.30,
                           !popup.frame.contains(screenPoint) {
                            popup.orderOut(nil)
                        }
                    }
                    // Dismiss any open modal sheet when the user clicks the parent window outside it
                    // (skip confirmation alerts and clicks inside child popovers/menus/panels).
                    if let clickedWindowNumber,
                       let parent = self.workspaceWindow,
                       let sheet = parent.attachedSheet,
                       clickedWindowNumber == parent.windowNumber
                           || (clickedWindowNumber != sheet.windowNumber
                               && NSApp.window(withWindowNumber: clickedWindowNumber)?.sheetParent === parent),
                       sheet.isVisible,
                       sheet.attachedSheet == nil,
                       sheet.sheets.isEmpty,
                       !sheet.className.localizedCaseInsensitiveContains("alert"),
                       !sheet.className.localizedCaseInsensitiveContains("savepanel"),
                       !sheet.className.localizedCaseInsensitiveContains("openpanel"),
                       !sheet.frame.contains(screenPoint) {
                        parent.endSheet(sheet, returnCode: .cancel)
                    }
                }
            }
        }

        globalClickMonitor = EventMonitorHelper.addGlobalClickMonitor { point in
            handleOutsideClick(point, nil)
        }
        localClickMonitor = EventMonitorHelper.addLocalClickMonitor { point, windowNumber in
            handleOutsideClick(point, windowNumber)
        }
        globalMouseMoveMonitor = EventMonitorHelper.addGlobalMouseMoveMonitor { [weak self] point in
            MainActor.assumeIsolated {
                self?.evaluateNotchHover(at: point)
            }
        }
        localMouseMoveMonitor = EventMonitorHelper.addLocalMouseMoveMonitor { [weak self] point in
            MainActor.assumeIsolated {
                self?.evaluateNotchHover(at: point)
            }
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === workspaceWindow else { return }
        if NSApp.activationPolicy() != .regular {
            ensureRegularActivationPolicy()
            NSApp.activate()
        }
    }

    private func isClickInsideNotchDimensionsCard(screenPoint: NSPoint, clickedWindowNumber: Int?) -> Bool {
        guard let clickedWindowNumber,
              let anchorView = store.notchDimensionsAnchorView,
              let window = anchorView.window,
              window.isVisible,
              window.windowNumber == clickedWindowNumber,
              !anchorView.isHiddenOrHasHiddenAncestor else {
            return false
        }
        let windowPoint = window.convertPoint(fromScreen: screenPoint)
        let visibleRectInWindow = anchorView.convert(anchorView.visibleRect, to: nil)
        return visibleRectInWindow.contains(windowPoint)
    }

    func windowDidMiniaturize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === workspaceWindow else { return }
        store.endNotchSizePreview()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        store.endNotchSizePreview()
        workspaceActivationTask?.cancel()
        workspaceActivationTask = nil
        sender.orderOut(nil)
        // Return to accessory mode so notch & Quick Search never pull up an app window
        NSApp.setActivationPolicy(.accessory)
        return false
    }

    // MARK: - Application Main Menu Bar
    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // 1. NotchVault (App menu)
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "NotchVault")
        appMenu.addItem(makeActionItem(title: "About NotchVault", action: #selector(openAboutFromMenu)))
        appMenu.addItem(makeActionItem(title: "Check for Updates…", action: #selector(checkForUpdatesFromMenu)))
        appMenu.addItem(.separator())
        appMenu.addItem(makeActionItem(title: "Settings…", action: #selector(openSettingsFromMenu), keyEquivalent: ","))
        appMenu.addItem(.separator())

        let servicesItem = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        let servicesMenu = NSMenu(title: "Services")
        servicesItem.submenu = servicesMenu
        appMenu.addItem(servicesItem)
        NSApp.servicesMenu = servicesMenu
        appMenu.addItem(.separator())

        let hideItem = NSMenuItem(title: "Hide NotchVault", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(hideItem)
        let hideOthersItem = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)
        appMenu.addItem(NSMenuItem(title: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: ""))
        appMenu.addItem(.separator())
        appMenu.addItem(makeActionItem(title: "Quit NotchVault", action: #selector(quitApp), keyEquivalent: "q"))
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // 2. File menu
        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        fileMenu.delegate = self
        fileMenu.addItem(makeActionItem(title: "Open Workspace", action: #selector(openWorkspace)))
        fileMenu.addItem(makeActionItem(title: "Quick Search", action: #selector(toggleQuickPopup)))
        let polishItem = makeActionItem(
            title: "Polish Clipboard (\(store.settings.textPolishLanguage.shortCode))",
            action: #selector(polishClipboardFromHotkey)
        )
        fileMenu.addItem(polishItem)
        fileMenu.addItem(.separator())
        let monitoringItem = makeActionItem(
            title: store.settings.isMonitoringPaused ? "Resume Monitoring" : "Pause Monitoring",
            action: #selector(toggleMonitoring)
        )
        fileMenu.addItem(monitoringItem)
        fileMenu.addItem(makeActionItem(title: "Auto-Organize Collections", action: #selector(autoOrganizeFromMenu)))
        fileMenu.addItem(makeActionItem(title: "Export History…", action: #selector(exportHistoryFromMenu)))
        fileMenu.addItem(.separator())
        fileMenu.addItem(NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // 3. Edit menu (standard responder chain for TextFields/editors)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Delete", action: #selector(NSText.delete(_:)), keyEquivalent: ""))
        editMenu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // 4. View menu
        let viewMenuItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        viewMenu.delegate = self
        let notchItem = makeActionItem(title: "Notch Shelf", action: #selector(toggleNotch))
        notchItem.state = store.settings.showNotchPill ? .on : .off
        viewMenu.addItem(notchItem)

        let appearanceSubmenu = NSMenu(title: "Appearance")
        appearanceSubmenu.delegate = self
        for mode in AppearanceMode.allCases {
            let modeItem = makeActionItem(title: mode.rawValue, action: #selector(selectAppearanceFromMenu(_:)))
            modeItem.representedObject = mode.rawValue
            modeItem.state = store.settings.appearanceMode == mode ? .on : .off
            appearanceSubmenu.addItem(modeItem)
        }
        let appearanceRoot = NSMenuItem(title: "Appearance", action: nil, keyEquivalent: "")
        appearanceRoot.submenu = appearanceSubmenu
        viewMenu.addItem(appearanceRoot)
        viewMenu.addItem(.separator())

        let fullScreenItem = NSMenuItem(
            title: "Enter Full Screen",
            action: #selector(NSWindow.toggleFullScreen(_:)),
            keyEquivalent: "f"
        )
        fullScreenItem.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fullScreenItem)
        viewMenuItem.submenu = viewMenu
        mainMenu.addItem(viewMenuItem)

        // 5. Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        windowMenu.addItem(NSMenuItem(title: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: ""))
        windowMenu.addItem(.separator())
        windowMenu.addItem(makeActionItem(title: "NotchVault Workspace", action: #selector(openWorkspace)))
        windowMenu.addItem(.separator())
        windowMenu.addItem(NSMenuItem(title: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: ""))
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)
        NSApp.windowsMenu = windowMenu

        // 6. Help menu
        let helpMenuItem = NSMenuItem()
        let helpMenu = NSMenu(title: "Help")
        helpMenu.addItem(makeActionItem(title: "NotchVault Website", action: #selector(openWebsiteFromMenu)))
        helpMenu.addItem(makeActionItem(title: "GitHub Repository", action: #selector(openRepoFromMenu)))
        helpMenu.addItem(makeActionItem(title: "Release Notes", action: #selector(openReleasesFromMenu)))
        helpMenuItem.submenu = helpMenu
        mainMenu.addItem(helpMenuItem)
        NSApp.helpMenu = helpMenu

        NSApp.mainMenu = mainMenu
        self.fileMainMenu = fileMenu
        self.viewMainMenu = viewMenu
        self.appearanceMainSubmenu = appearanceSubmenu
        self.polishMainMenuItem = polishItem
        self.monitoringMainMenuItem = monitoringItem
        self.notchMainMenuItem = notchItem
    }

    private func makeActionItem(
        title: String,
        action: Selector,
        keyEquivalent: String = "",
        modifiers: NSEvent.ModifierFlags = [.command]
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        if !keyEquivalent.isEmpty {
            item.keyEquivalentModifierMask = modifiers
        }
        return item
    }

    // MARK: - Menu Bar
    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateMenuBarIcon()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusMenu = menu
        statusItem?.menu = menu
    }

    private func updateMenuBarIcon() {
        guard let button = statusItem?.button else { return }
        if let customIcon = NotchVaultAppIcon.menuBarImage(size: 18) {
            button.image = customIcon
        } else {
            let symbol = store.settings.isMonitoringPaused ? "doc.on.clipboard" : "doc.on.clipboard.fill"
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "NotchVault")
        }
        button.appearsDisabled = store.settings.isMonitoringPaused
        button.toolTip = store.settings.isMonitoringPaused ? "NotchVault (Paused)" : "NotchVault"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === fileMainMenu {
            polishMainMenuItem?.title = "Polish Clipboard (\(store.settings.textPolishLanguage.shortCode))"
            monitoringMainMenuItem?.title = store.settings.isMonitoringPaused ? "Resume Monitoring" : "Pause Monitoring"
            return
        }
        if menu === viewMainMenu {
            notchMainMenuItem?.state = store.settings.showNotchPill ? .on : .off
            return
        }
        if menu === appearanceMainSubmenu {
            for item in menu.items {
                if let raw = item.representedObject as? String, let mode = AppearanceMode(rawValue: raw) {
                    item.state = store.settings.appearanceMode == mode ? .on : .off
                }
            }
            return
        }
        guard menu === statusMenu else { return }

        menu.removeAllItems()
        let regularCount = store.items.filter { !$0.isVaultSecret }.count
        let vaultCount = store.items.filter(\.isVaultSecret).count
        let statusText = store.settings.isMonitoringPaused
            ? "Paused · \(regularCount) clips"
            : (vaultCount > 0 ? "Monitoring · \(regularCount) clips · \(vaultCount) vaulted" : "Monitoring · \(regularCount) clips")

        // Header status line
        let header = NSMenuItem(title: statusText, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        // Primary actions with real native right-aligned shortcuts
        let quickItem = makeMenuItem(
            title: "Quick Search",
            symbol: "magnifyingglass",
            action: #selector(toggleQuickPopup),
            keyEquivalent: "v",
            modifiers: [.command, .shift]
        )
        menu.addItem(quickItem)

        let workspaceItem = makeMenuItem(
            title: "Open Workspace",
            symbol: "macwindow",
            action: #selector(openWorkspace),
            keyEquivalent: " ",
            modifiers: [.command, .shift]
        )
        menu.addItem(workspaceItem)

        let polishItem = makeMenuItem(
            title: "Polish Clipboard (\(store.settings.textPolishLanguage.resolved().shortCode))",
            symbol: "character.bubble",
            action: #selector(polishClipboardFromHotkey),
            keyEquivalent: "p",
            modifiers: [.command, .shift]
        )
        menu.addItem(polishItem)

        // Recent quick-copy list (top 5 non-vault clips)
        let recent = Array(store.items.filter { !$0.isVaultSecret }.prefix(5))
        if !recent.isEmpty {
            menu.addItem(.separator())
            let recentHeader = NSMenuItem(title: "Recent Clips", action: nil, keyEquivalent: "")
            recentHeader.isEnabled = false
            menu.addItem(recentHeader)

            for clip in recent {
                let raw = clip.displayTitle
                let shortTitle = raw.count > 34 ? String(raw.prefix(34)) + "…" : raw
                let row = makeMenuItem(
                    title: shortTitle,
                    symbol: clip.kind.systemImage,
                    action: #selector(copyRecentFromMenu(_:))
                )
                row.representedObject = clip.id.uuidString
                menu.addItem(row)
            }
        }

        menu.addItem(.separator())

        // Live toggles
        let monitoringItem = makeMenuItem(
            title: store.settings.isMonitoringPaused ? "Resume Monitoring" : "Pause Monitoring",
            symbol: store.settings.isMonitoringPaused ? "play.circle" : "pause.circle",
            action: #selector(toggleMonitoring)
        )
        menu.addItem(monitoringItem)

        let notchItem = makeMenuItem(
            title: "Notch Shelf",
            symbol: "macbook.gen2",
            action: #selector(toggleNotch)
        )
        notchItem.state = store.settings.showNotchPill ? .on : .off
        menu.addItem(notchItem)

        // Clean Appearance submenu with live checkmarks
        let appearanceSubmenu = NSMenu()
        for mode in AppearanceMode.allCases {
            let modeItem = makeMenuItem(
                title: mode.rawValue,
                symbol: mode.systemImage,
                action: #selector(selectAppearanceFromMenu(_:))
            )
            modeItem.representedObject = mode.rawValue
            modeItem.state = store.settings.appearanceMode == mode ? .on : .off
            appearanceSubmenu.addItem(modeItem)
        }
        let appearanceRoot = makeMenuItem(title: "Appearance", symbol: "circle.lefthalf.filled", action: nil)
        appearanceRoot.submenu = appearanceSubmenu
        menu.addItem(appearanceRoot)

        menu.addItem(.separator())

        let updateItem = makeMenuItem(
            title: "Check for Updates…",
            symbol: "arrow.triangle.2.circlepath",
            action: #selector(checkForUpdatesFromMenu)
        )
        menu.addItem(updateItem)

        let aboutItem = makeMenuItem(
            title: "About NotchVault",
            symbol: "info.circle",
            action: #selector(openAboutFromMenu)
        )
        menu.addItem(aboutItem)

        let settingsItem = makeMenuItem(
            title: "Settings…",
            symbol: "gearshape",
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ",",
            modifiers: [.command]
        )
        menu.addItem(settingsItem)

        let quitItem = makeMenuItem(
            title: "Quit NotchVault",
            symbol: "power",
            action: #selector(quitApp),
            keyEquivalent: "q",
            modifiers: [.command]
        )
        menu.addItem(quitItem)
    }

    private func makeMenuItem(
        title: String,
        symbol: String,
        action: Selector?,
        keyEquivalent: String = "",
        modifiers: NSEvent.ModifierFlags = []
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        if !keyEquivalent.isEmpty {
            item.keyEquivalentModifierMask = modifiers
        }
        if let img = NSImage(systemSymbolName: symbol, accessibilityDescription: title) {
            img.isTemplate = true
            item.image = img
        }
        return item
    }

    // MARK: - Floating Pass-Through Notch Panel
    private func preferredNotchScreen() -> NSScreen? {
        NSScreen.main ?? NSScreen.screens.first
    }

    private func isWindowOwnedByNotchPanel(_ windowNumber: Int?) -> Bool {
        guard let windowNumber,
              windowNumber != 0,
              let panel = notchPanel,
              let clickedWindow = NSApp.window(withWindowNumber: windowNumber) else {
            return false
        }
        var current: NSWindow? = clickedWindow
        while let candidate = current {
            if candidate === panel {
                return true
            }
            current = candidate.parent ?? candidate.sheetParent
        }
        return false
    }

    private func makeNotchRootView(geometry: NotchGeometry) -> NotchPanelView {
        NotchPanelView(
            store: store,
            hoverState: notchHoverState,
            interaction: notchInteraction,
            geometry: geometry,
            onOpenWorkspace: { [weak self] in self?.openWorkspace() },
            onOpenQuickPopup: { [weak self] in self?.toggleQuickPopup() },
            onActiveRectChanged: { [weak self] rect, shellExpanded in
                self?.handleNotchActiveRectChanged(rect.size, shellExpanded: shellExpanded)
            }
        )
    }

    private var needsFullNotchCanvas: Bool {
        store.isNotchExpanded
            || store.isPreviewingNotchSize
            || store.liveNotchEvent != nil
            || store.polishBanner != nil
            || notchHoverState.isPointerInside
            || isNotchShellExpanded
            || notchInteraction.isDropTargeted
            || notchInteraction.isInteractionLocked
    }

    private func collapsedNotchSize(for geometry: NotchGeometry) -> CGSize {
        CGSize(width: NotchPanelView.collapsedBaseWidth(for: geometry), height: geometry.notchHeight)
    }

    private func handleNotchActiveRectChanged(_ size: CGSize, shellExpanded: Bool) {
        isNotchShellExpanded = shellExpanded
        notchHostingView?.activeRectInViewTopCenter = size
        if needsFullNotchCanvas {
            notchPanelShrinkTask?.cancel()
            notchPanelShrinkTask = nil
            setNotchPanelCanvasMode(full: true)
            // If the shelf just closed while the cursor is parked outside the collapsed pill,
            // drop the stale hover state asynchronously so the panel shrinks even without mouse movement.
            if !store.isNotchExpanded && !shellExpanded && notchHoverState.isPointerInside,
               let rect = activeNotchScreenRect(),
               !rect.contains(NSEvent.mouseLocation) {
                Task { @MainActor [weak self] in
                    guard let self,
                          !self.store.isNotchExpanded,
                          !self.isNotchShellExpanded,
                          let currentRect = self.activeNotchScreenRect(),
                          !currentRect.contains(NSEvent.mouseLocation) else { return }
                    self.notchHoverState.isPointerInside = false
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
        } else {
            scheduleNotchPanelShrinkIfIdle()
        }
    }

    private func activeNotchScreenRect() -> NSRect? {
        guard store.settings.showNotchPill,
              let panel = notchPanel,
              panel.isVisible,
              let hosting = notchHostingView else {
            return nil
        }
        let rectInWindow = hosting.convert(hosting.activeNotchRect, to: nil)
        return panel.convertToScreen(rectInWindow)
    }

    private func setNotchPanelCanvasMode(full: Bool) {
        guard isNotchPanelUsingFullCanvas != full else { return }
        isNotchPanelUsingFullCanvas = full
        repositionNotchPanel()
    }

    private func scheduleNotchPanelShrinkIfIdle() {
        guard !needsFullNotchCanvas, isNotchPanelUsingFullCanvas else { return }
        notchPanelShrinkTask?.cancel()
        notchPanelShrinkTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled, let self, !self.needsFullNotchCanvas else { return }
            self.setNotchPanelCanvasMode(full: false)
        }
    }

    private func evaluateNotchHover(at screenPoint: NSPoint) {
        guard let activeScreenRect = activeNotchScreenRect() else {
            if notchHoverState.isPointerInside {
                notchHoverState.isPointerInside = false
                scheduleNotchPanelShrinkIfIdle()
            }
            return
        }

        let inside = activeScreenRect.contains(screenPoint)
        guard inside != notchHoverState.isPointerInside else { return }

        if inside {
            notchPanelShrinkTask?.cancel()
            notchPanelShrinkTask = nil
            setNotchPanelCanvasMode(full: true)
            notchHoverState.isPointerInside = true
        } else {
            notchHoverState.isPointerInside = false
            scheduleNotchPanelShrinkIfIdle()
        }
    }

    private func setupNotchPanel() {
        let geometry = NotchGeometry.detect(for: preferredNotchScreen())
        lastNotchGeometry = geometry
        let collapsedSize = collapsedNotchSize(for: geometry)
        let hosting = PassThroughNotchHostingView(rootView: makeNotchRootView(geometry: geometry))
        hosting.activeRectInViewTopCenter = collapsedSize
        hosting.sizingOptions = []
        hosting.autoresizingMask = []
        hosting.frame = NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight)

        let container = NotchCanvasContainerView(
            frame: NSRect(x: 0, y: 0, width: panelWidth, height: geometry.notchHeight)
        )
        container.clipsToBounds = true
        container.wantsLayer = true
        container.layer?.masksToBounds = true
        container.addSubview(hosting)

        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: geometry.notchHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.allowsKeyStatus = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.sharingType = currentSharingType
        panel.contentView = container

        self.notchPanel = panel
        self.notchHostingView = hosting
        notchInteraction.onRequestPanelKeyFocus = { [weak self] in
            guard let self, let panel = self.notchPanel, self.store.isNotchExpanded else { return }
            panel.allowsKeyStatus = true
            panel.makeKey()
        }
        notchInteraction.onResignPanelKeyFocus = { [weak self] in
            guard let self, let panel = self.notchPanel else { return }
            panel.makeFirstResponder(nil)
            if panel.isKeyWindow {
                panel.resignKey()
            }
            panel.allowsKeyStatus = self.store.isNotchExpanded
        }
        isNotchPanelUsingFullCanvas = false
        repositionNotchPanel()

        if store.settings.showNotchPill {
            panel.orderFrontRegardless()
        }
    }

    private func repositionNotchPanel() {
        guard let panel = notchPanel, let screen = preferredNotchScreen() else { return }
        let frame = screen.frame
        let geometry = lastNotchGeometry ?? NotchGeometry.detect(for: screen)
        // Keep panel width and x-origin constant at all times; only height grows below the menu bar
        // so the hosting view's SwiftUI coordinate system never shifts horizontally on capture/hover/open.
        let targetSize = CGSize(
            width: panelWidth,
            height: isNotchPanelUsingFullCanvas ? panelHeight : geometry.notchHeight
        )
        let x = frame.midX - (panelWidth / 2)
        // Flush with the exact top edge of the physical MacBook screen (0pt gap)
        let y = frame.maxY - targetSize.height
        let targetFrame = NSRect(x: x, y: y, width: targetSize.width, height: targetSize.height)
        let expectedHostingFrame = NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight)
        if panel.frame != targetFrame || notchHostingView?.frame != expectedHostingFrame {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if notchHostingView?.frame != expectedHostingFrame {
                notchHostingView?.frame = expectedHostingFrame
            }
            if panel.frame != targetFrame {
                panel.setFrame(targetFrame, display: true)
            }
            CATransaction.commit()
        }
    }

    private func refreshNotchPanel(ensureFront: Bool = false) {
        guard let panel = notchPanel, let screen = preferredNotchScreen() else { return }
        let updated = NotchGeometry.detect(for: screen)
        if updated != lastNotchGeometry {
            lastNotchGeometry = updated
            notchHostingView?.rootView = makeNotchRootView(geometry: updated)
            if !store.isNotchExpanded {
                notchHostingView?.activeRectInViewTopCenter = collapsedNotchSize(for: updated)
            }
        }
        if needsFullNotchCanvas {
            notchPanelShrinkTask?.cancel()
            notchPanelShrinkTask = nil
            isNotchPanelUsingFullCanvas = true
        } else {
            isNotchPanelUsingFullCanvas = false
        }
        repositionNotchPanel()
        evaluateNotchHover(at: NSEvent.mouseLocation)
        if store.settings.showNotchPill && (ensureFront || !panel.isVisible) {
            panel.orderFrontRegardless()
        }
    }

    // MARK: - Native macOS Workspace Window
    private func setupWorkspaceWindow() {
        let controller = NSHostingController(rootView: WorkspaceView(store: store))
        let window = NSWindow(contentViewController: controller)
        window.setContentSize(NSSize(width: 1120, height: 700))
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.title = "NotchVault"
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .line
        window.delegate = self
        window.sharingType = currentSharingType
        window.appearance = resolvedAppearance(for: store.settings.appearanceMode)
        window.center()
        self.workspaceWindow = window
        self.titlebarAligner = TitlebarSeparatorAligner(window: window)
    }

    // MARK: - Global Carbon Hotkeys
    private func setupGlobalShortcuts() {
        store.onShortcutsChanged = { [weak self] quick, workspace, polish in
            self?.applyGlobalShortcuts(quickPopup: quick, workspace: workspace, polishText: polish)
        }
        store.onWillShowLiveNotchEvent = { [weak self] in
            guard let self else { return }
            self.notchPanelShrinkTask?.cancel()
            self.notchPanelShrinkTask = nil
            self.setNotchPanelCanvasMode(full: true)
        }
        applyGlobalShortcuts(
            quickPopup: store.settings.quickPopupShortcut,
            workspace: store.settings.workspaceShortcut,
            polishText: store.settings.polishTextShortcut
        )

        // Local keyboard monitor for Quick Popup Esc and expanded Notch Shelf navigation / shortcuts
        localKeyMonitor = EventMonitorHelper.addLocalKeyDownMonitor { [weak self] keyCode, flags in
            guard let self else { return false }
            let cleanFlags = flags.intersection([.command, .option, .control, .shift])

            if keyCode == 53 {
                if let popup = self.quickPopupPanel, popup.isVisible {
                    popup.orderOut(nil)
                    return true
                }
                if self.store.isPreviewingNotchSize, self.workspaceWindow?.attachedSheet == nil {
                    self.store.endNotchSizePreview()
                    return true
                }
                if self.store.isNotchExpanded, self.workspaceWindow?.isKeyWindow != true {
                    if self.notchInteraction.onEscape?() == true {
                        return true
                    }
                    let isInstant = self.store.settings.reduceMotionOverride || self.store.settings.notchOpenAnimationStyle == .none
                    if isInstant {
                        self.store.isNotchExpanded = false
                    } else {
                        withAnimation(NotchVaultMotion.notchMorph) {
                            self.store.isNotchExpanded = false
                        }
                    }
                    return true
                }
                return false
            }

            guard self.store.isNotchExpanded,
                  self.workspaceWindow?.isKeyWindow != true,
                  self.quickPopupPanel?.isVisible != true else {
                return false
            }

            if cleanFlags == .command, let rowIndex = Self.commandDigitRowMap[keyCode] {
                return self.notchInteraction.onCopyRowAtIndex?(rowIndex) ?? false
            }

            if cleanFlags.intersection([.command, .option, .control]).isEmpty,
               self.notchInteraction.shouldInterceptListNavigation?() == true {
                switch keyCode {
                case 126: // Up arrow
                    return self.notchInteraction.onNavigateList?(-1) ?? false
                case 125: // Down arrow
                    return self.notchInteraction.onNavigateList?(1) ?? false
                case 36: // Return
                    return self.notchInteraction.onConfirmSelection?() ?? false
                default:
                    break
                }
            }

            return false
        }
    }

    private func applyGlobalShortcuts(
        quickPopup: ShortcutBinding,
        workspace: ShortcutBinding,
        polishText: ShortcutBinding
    ) {
        let pasteQueueShortcut = GlobalShortcutManager.defaultPasteQueueShortcut
        let result = shortcuts.registerShortcuts(
            quickPopup: quickPopup,
            workspace: workspace,
            polishText: polishText,
            pasteQueue: pasteQueueShortcut,
            onQuickPopup: { [weak self] in self?.toggleQuickPopup() },
            onWorkspace: { [weak self] in self?.openWorkspace() },
            onPolishText: { [weak self] in self?.polishClipboardFromHotkey() },
            onPasteQueue: { [weak self] in self?.store.copyNextFromPasteQueue() }
        )

        var failures: [String] = []
        if !result.quickOK {
            failures.append("Quick Search (\(quickPopup.displayString))")
        }
        if !result.workspaceOK {
            failures.append(
                workspace.conflicts(with: quickPopup)
                    ? "Workspace (\(workspace.displayString) duplicates Quick Search)"
                    : "Workspace (\(workspace.displayString))"
            )
        }
        if !result.polishOK {
            if polishText.conflicts(with: quickPopup) || polishText.conflicts(with: workspace) {
                failures.append("Polish Clipboard (\(polishText.displayString) duplicates another shortcut)")
            } else {
                failures.append("Polish Clipboard (\(polishText.displayString))")
            }
        }
        if !shortcuts.lastPasteQueueRegistrationOK {
            if pasteQueueShortcut.conflicts(with: quickPopup)
                || pasteQueueShortcut.conflicts(with: workspace)
                || pasteQueueShortcut.conflicts(with: polishText) {
                failures.append("Paste Queue (\(pasteQueueShortcut.displayString) duplicates another shortcut)")
            } else {
                failures.append("Paste Queue (\(pasteQueueShortcut.displayString))")
            }
        }
        if !failures.isEmpty {
            store.reportError("Could not register shortcut: \(failures.joined(separator: ", ")).")
        }
    }

    private func observeSettingsAndScreens() {
        applyAppearance(store.settings.appearanceMode)
        applyScreenSharingProtection(store.settings.hideFromScreenSharing)

        store.$isPreviewingNotchSize
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] previewing in
                guard let self else { return }
                self.notchHostingView?.isPreviewingSize = previewing
                if previewing {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.setNotchPanelCanvasMode(full: true)
                } else {
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
            .store(in: &cancellables)

        store.$isNotchExpanded
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] expanded in
                guard let self else { return }
                self.notchPanel?.allowsKeyStatus = expanded
                if expanded {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.setNotchPanelCanvasMode(full: true)
                } else {
                    if self.store.isPreviewingNotchSize {
                        self.store.isPreviewingNotchSize = false
                    }
                    self.notchInteraction.isInteractionLocked = false
                    self.notchInteraction.isNotchEditingText = false
                    if let panel = self.notchPanel {
                        panel.makeFirstResponder(nil)
                        if panel.isKeyWindow {
                            panel.resignKey()
                        }
                    }
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
            .store(in: &cancellables)

        notchInteraction.$isDropTargeted
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] targeted in
                guard let self else { return }
                if targeted {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.setNotchPanelCanvasMode(full: true)
                } else {
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
            .store(in: &cancellables)

        notchInteraction.$isInteractionLocked
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] locked in
                guard let self else { return }
                if locked {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.setNotchPanelCanvasMode(full: true)
                } else {
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
            .store(in: &cancellables)

        store.$liveNotchEvent
            .receive(on: RunLoop.main)
            .sink { [weak self] event in
                guard let self else { return }
                if event != nil {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.setNotchPanelCanvasMode(full: true)
                } else {
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
            .store(in: &cancellables)

        store.$polishBanner
            .receive(on: RunLoop.main)
            .sink { [weak self] banner in
                guard let self else { return }
                if banner != nil {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.setNotchPanelCanvasMode(full: true)
                } else {
                    self.scheduleNotchPanelShrinkIfIdle()
                }
            }
            .store(in: &cancellables)

        store.$settings
            .map(\.isMonitoringPaused)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMenuBarIcon()
            }
            .store(in: &cancellables)

        store.$settings
            .map(\.appearanceMode)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] mode in
                self?.applyAppearance(mode)
            }
            .store(in: &cancellables)

        store.$settings
            .map(\.hideFromScreenSharing)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] hide in
                self?.applyScreenSharingProtection(hide)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSWindow.willBeginSheetNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.applyScreenSharingProtection(self.store.settings.hideFromScreenSharing)
                    self.applyAppearance(self.store.settings.appearanceMode)
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.applyScreenSharingProtection(self.store.settings.hideFromScreenSharing)
            }
            .store(in: &cancellables)

        store.$settings
            .map(\.showNotchPill)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] show in
                guard let self, let panel = self.notchPanel else { return }
                if show {
                    self.refreshNotchPanel(ensureFront: true)
                } else {
                    self.notchPanelShrinkTask?.cancel()
                    self.notchPanelShrinkTask = nil
                    self.notchHoverState.isPointerInside = false
                    panel.orderOut(nil)
                }
            }
            .store(in: &cancellables)

        let screenToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNotchPanel()
            }
        }
        defaultNotificationObservers.append(screenToken)

        let resignActiveToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.store.endNotchSizePreview()
            }
        }
        defaultNotificationObservers.append(resignActiveToken)

        let workspaceCenter = NSWorkspace.shared.notificationCenter

        let wakeToken = workspaceCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.store.startMonitoring()
                self.refreshNotchPanel(ensureFront: true)
                self.wakeRefreshTask?.cancel()
                self.wakeRefreshTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(500))
                    guard !Task.isCancelled else { return }
                    self?.refreshNotchPanel(ensureFront: true)
                }
            }
        }
        workspaceNotificationObservers.append(wakeToken)

        let sessionToken = workspaceCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.store.startMonitoring()
                self.refreshNotchPanel(ensureFront: true)
            }
        }
        workspaceNotificationObservers.append(sessionToken)

        let spaceToken = workspaceCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNotchPanel()
            }
        }
        workspaceNotificationObservers.append(spaceToken)
    }

    // MARK: - Actions
    @discardableResult
    private func ensureRegularActivationPolicy() -> Bool {
        let wasAccessory = NSApp.activationPolicy() != .regular
        if wasAccessory {
            NSApp.setActivationPolicy(.regular)
            if let appIcon = NotchVaultAppIcon.nsImage {
                NSApp.applicationIconImage = appIcon
            }
        }
        return wasAccessory
    }

    @objc func openWorkspace() {
        let wasAccessory = ensureRegularActivationPolicy()
        if let window = workspaceWindow {
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate()
        titlebarAligner?.scheduleSync()

        // macOS 14+ transitions .accessory -> .regular asynchronously in WindowServer;
        // re-assert activation once the run loop yields so NotchVault reliably owns the menu bar.
        workspaceActivationTask?.cancel()
        if wasAccessory || !NSApp.isActive || !NSRunningApplication.current.ownsMenuBar {
            workspaceActivationTask = Task { @MainActor [weak self] in
                for delayMs in [0, 80] {
                    if delayMs == 0 {
                        await Task.yield()
                    } else {
                        try? await Task.sleep(for: .milliseconds(delayMs))
                    }
                    guard !Task.isCancelled,
                          let self,
                          let window = self.workspaceWindow,
                          window.isVisible else { return }
                    if NSApp.activationPolicy() != .regular {
                        self.ensureRegularActivationPolicy()
                    }
                    if !NSApp.isActive || !NSRunningApplication.current.ownsMenuBar {
                        NSApp.activate()
                        window.makeKeyAndOrderFront(nil)
                    }
                    self.titlebarAligner?.scheduleSync()
                }
            }
        }
    }

    @objc func polishClipboardFromHotkey() {
        store.polishCurrentClipboard()
    }

    @objc func toggleQuickPopup() {
        if let panel = quickPopupPanel, panel.isVisible {
            panel.orderOut(nil)
            return
        }
        if quickPopupPanel == nil {
            let hosting = NSHostingView(
                rootView: QuickPopupView(store: store) { [weak self] in
                    self?.quickPopupPanel?.orderOut(nil)
                }
            )
            let panel = KeyablePanel(
                contentRect: NSRect(x: 0, y: 0, width: QuickPopupView.popupWidth, height: QuickPopupView.popupHeight),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.sharingType = currentSharingType
            panel.appearance = resolvedAppearance(for: store.settings.appearanceMode)
            panel.contentView = hosting
            self.quickPopupPanel = panel
        }
        let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        if let screen = targetScreen {
            let f = screen.visibleFrame
            quickPopupPanel?.setFrameOrigin(NSPoint(
                x: f.midX - (QuickPopupView.popupWidth / 2),
                y: f.midY - (QuickPopupView.popupHeight / 2) + 40
            ))
        }
        // Record open timestamp so the opening click in Notch / Menu Bar can't immediately dismiss the panel
        lastQuickPopupOpenDate = Date()
        store.selectedItemID = store.filteredItems.first?.id
        // Raise & focus only the Quick Popup panel — never activate the full Workspace window
        quickPopupPanel?.orderFrontRegardless()
        quickPopupPanel?.makeKey()
    }

    @objc func toggleMonitoring() {
        store.toggleMonitoring()
    }

    private var currentSharingType: NSWindow.SharingType {
        store.settings.hideFromScreenSharing ? .none : .readOnly
    }

    private func applyScreenSharingProtection(_ hide: Bool) {
        let sharingType: NSWindow.SharingType = hide ? .none : .readOnly
        var visited = Set<ObjectIdentifier>()
        for window in [workspaceWindow, notchPanel, quickPopupPanel].compactMap({ $0 }) {
            applySharingType(sharingType, recursivelyTo: window, visited: &visited)
        }
    }

    private func applySharingType(
        _ sharingType: NSWindow.SharingType,
        recursivelyTo window: NSWindow,
        visited: inout Set<ObjectIdentifier>
    ) {
        let id = ObjectIdentifier(window)
        guard visited.insert(id).inserted else { return }
        if window.sharingType != sharingType {
            window.sharingType = sharingType
        }
        for sheet in window.sheets {
            applySharingType(sharingType, recursivelyTo: sheet, visited: &visited)
        }
        for child in window.childWindows ?? [] {
            applySharingType(sharingType, recursivelyTo: child, visited: &visited)
        }
    }

    private func resolvedAppearance(for mode: AppearanceMode) -> NSAppearance? {
        switch mode {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    private func applyAppearance(_ mode: AppearanceMode) {
        let appearance = resolvedAppearance(for: mode)
        NSApp.appearance = appearance
        for window in NSApp.windows {
            window.appearance = appearance
            window.contentView?.needsDisplay = true
            for sheet in window.sheets {
                sheet.appearance = appearance
                sheet.contentView?.needsDisplay = true
            }
        }
    }

    @objc func selectAppearanceFromMenu(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = AppearanceMode(rawValue: raw) {
            store.updateSettings { $0.appearanceMode = mode }
        }
    }

    @objc func copyRecentFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = UUID(uuidString: raw),
              let item = store.items.first(where: { $0.id == id }) else { return }
        store.copyItem(item)
    }

    @objc func checkForUpdatesFromMenu() {
        store.requestedAboutNavigation = true
        openWorkspace()
        UpdateManager.shared.checkForUpdates(userInitiated: true, autoInstall: false)
    }

    @objc func openAboutFromMenu() {
        store.requestedAboutNavigation = true
        openWorkspace()
    }

    @objc func openSettingsFromMenu() {
        store.requestedSettingsNavigation = true
        openWorkspace()
    }

    @objc func toggleNotch() {
        store.updateSettings { $0.showNotchPill.toggle() }
    }

    @objc func autoOrganizeFromMenu() {
        store.runAutoOrganizeWithFeedback()
    }

    @objc func exportHistoryFromMenu() {
        openWorkspace()
        store.exportHistory()
    }

    @objc func openWebsiteFromMenu() {
        if let url = URL(string: "https://notchvault.sunnysahsi.com") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func openRepoFromMenu() {
        if let url = URL(string: "https://github.com/sahsisunny/NotchVault") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func openReleasesFromMenu() {
        if let url = URL(string: "https://github.com/sahsisunny/NotchVault/releases") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func quitApp() {
        NSApp.terminate(nil)
    }
}

/// Compensates for a macOS 27.4 AppKit alignment bug where the detail column's
/// `NSTitlebarBackgroundView` extends ~2–3 pt past the `NSSplitView` vertical divider
/// into the sidebar column. Clips only the overhang using a non-invasive `CALayer` mask.
@MainActor
private final class TitlebarSeparatorAligner {
    private weak var window: NSWindow?
    private weak var observedTitlebarBG: NSView?
    private var observedViewIDs = Set<ObjectIdentifier>()
    private var windowObservers: [NSObjectProtocol] = []
    private var viewObservers: [NSObjectProtocol] = []
    private let maskLayer = CALayer()
    private var lastTrim: CGFloat = -1
    private var lastSize: CGSize = .zero
    private var syncScheduled = false

    init(window: NSWindow) {
        self.window = window
        maskLayer.backgroundColor = NSColor.black.cgColor

        let center = NotificationCenter.default
        let names: [NSNotification.Name] = [
            NSWindow.didResizeNotification,
            NSWindow.didBecomeKeyNotification,
            NSWindow.didResignKeyNotification,
            NSWindow.didBecomeMainNotification,
            NSWindow.didResignMainNotification
        ]
        for name in names {
            let token = center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.align()
                }
            }
            windowObservers.append(token)
        }
        scheduleSync()
    }

    func scheduleSync() {
        guard !syncScheduled else { return }
        syncScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.syncScheduled = false
            self?.align()
        }
    }

    func align() {
        guard let window, let themeFrame = window.contentView?.superview, let contentView = window.contentView else {
            return
        }
        guard let splitView = findPrimarySplitView(in: contentView) else { return }
        let wrappers = splitView.subviews.filter { String(describing: type(of: $0)).contains("_NSSplitViewItemViewWrapper") }
        guard wrappers.count >= 2 else { return }

        let sorted = wrappers.sorted { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }
        let sidebarWrapper = sorted[0]
        let detailWrapper = sorted[sorted.count - 1]

        let titlebarBGs = findViews(in: themeFrame) { String(describing: type(of: $0)) == "NSTitlebarBackgroundView" && !$0.isHidden }
        guard let detailBG = titlebarBGs.max(by: { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }) else {
            return
        }

        // Observe frame changes on the split view, column wrappers, and detail titlebar background
        // so dragging the sidebar divider or toggling sidebar keeps alignment locked live.
        observeViewIfNeeded(splitView)
        observeViewIfNeeded(sidebarWrapper)
        observeViewIfNeeded(detailWrapper)
        observeViewIfNeeded(detailBG)
        observedTitlebarBG = detailBG

        let sidebarRect = sidebarWrapper.convert(sidebarWrapper.bounds, to: nil)
        let detailRect = detailWrapper.convert(detailWrapper.bounds, to: nil)
        let bgRect = detailBG.convert(detailBG.bounds, to: nil)

        let sidebarVisible = !sidebarWrapper.isHiddenOrHasHiddenAncestor && sidebarRect.width > 1 && detailRect.minX > sidebarRect.maxX - 1
        guard sidebarVisible else {
            clearMask(on: detailBG)
            return
        }

        // Align the left edge of the detail titlebar background to the right edge of the 1pt divider.
        let trim = max(0, detailRect.minX - bgRect.minX)
        guard trim > 0.1 else {
            clearMask(on: detailBG)
            return
        }

        let size = detailBG.bounds.size
        detailBG.wantsLayer = true
        guard let layer = detailBG.layer else { return }
        if layer.mask !== maskLayer || abs(lastTrim - trim) > 0.05 || lastSize != size {
            lastTrim = trim
            lastSize = size
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            maskLayer.frame = CGRect(x: trim, y: 0, width: max(0, size.width - trim), height: size.height)
            layer.mask = maskLayer
            CATransaction.commit()
        }
    }

    private func clearMask(on view: NSView) {
        if view.layer?.mask === maskLayer {
            view.layer?.mask = nil
        }
        lastTrim = 0
        lastSize = view.bounds.size
    }

    private func observeViewIfNeeded(_ view: NSView) {
        let id = ObjectIdentifier(view)
        guard !observedViewIDs.contains(id) else { return }
        observedViewIDs.insert(id)
        view.postsFrameChangedNotifications = true
        let token = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: view,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.align()
            }
        }
        viewObservers.append(token)
    }

    private func findPrimarySplitView(in root: NSView) -> NSSplitView? {
        if let sv = root as? NSSplitView,
           sv.subviews.contains(where: { String(describing: type(of: $0)).contains("_NSSplitViewItemViewWrapper") }) {
            return sv
        }
        for sub in root.subviews {
            if let found = findPrimarySplitView(in: sub) { return found }
        }
        return nil
    }

    private func findViews(in root: NSView, matching predicate: (NSView) -> Bool) -> [NSView] {
        var result: [NSView] = []
        if predicate(root) {
            result.append(root)
        }
        for sub in root.subviews {
            result.append(contentsOf: findViews(in: sub, matching: predicate))
        }
        return result
    }

    func invalidate() {
        let center = NotificationCenter.default
        for token in windowObservers { center.removeObserver(token) }
        for token in viewObservers { center.removeObserver(token) }
        windowObservers.removeAll()
        viewObservers.removeAll()
        observedViewIDs.removeAll()
        if let bg = observedTitlebarBG {
            clearMask(on: bg)
        }
        observedTitlebarBG = nil
    }
}
