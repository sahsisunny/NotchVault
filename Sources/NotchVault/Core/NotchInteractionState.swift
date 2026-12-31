import Combine
import Foundation

/// Shared interaction & keyboard-focus bridge between `NotchPanelView` and `AppDelegate`.
@MainActor
public final class NotchInteractionState: ObservableObject {
    @Published public var isDropTargeted: Bool = false
    /// Prevents auto-collapse or shrinking while a popover, search field, or Notes editor is active.
    @Published public var isInteractionLocked: Bool = false
    /// True while an inline search field or the Notes editor inside the notch holds keyboard focus.
    @Published public var isNotchEditingText: Bool = false

    // Callbacks wired by NotchPanelView
    public var onCopyRowAtIndex: ((Int) -> Bool)?
    public var onNavigateList: ((Int) -> Bool)?
    public var onConfirmSelection: (() -> Bool)?
    public var onEscape: (() -> Bool)?
    public var shouldInterceptListNavigation: (() -> Bool)?

    // Callbacks wired by AppDelegate
    public var onRequestPanelKeyFocus: (() -> Void)?
    public var onResignPanelKeyFocus: (() -> Void)?

    public init() {}
}
