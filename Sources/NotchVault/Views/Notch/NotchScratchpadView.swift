import AppKit
import NotchVaultCore
import SwiftUI

public struct NotchScratchpadView: View {
    public let notes: [ScratchpadNote]
    public let activeNoteID: UUID
    @Binding public var text: String
    public let isLight: Bool
    public let compact: Bool
    @Binding public var isFocused: Bool
    public let rephrasingNoteIDs: Set<UUID>
    public let canUndoRephrase: Bool
    public let rephraseFeedback: NoteRephraseFeedback?
    public let onSelectNote: (UUID) -> Void
    public let onAddNote: () -> Void
    public let onDeleteNote: (UUID) -> Void
    public let onRequestKeyFocus: () -> Void
    public let onRephrase: (TextRephraseStyle) -> Void
    public let onUndoRephrase: () -> Void
    public let onCopy: () -> Void
    public let onSaveToClips: () -> Void
    public let onClear: () -> Void

    @StateObject private var editorController = NoteEditorController()
    @State private var hoveredNoteID: UUID?
    @State private var activeListKind: ScratchpadListKind?

    public init(
        notes: [ScratchpadNote],
        activeNoteID: UUID,
        text: Binding<String>,
        isLight: Bool,
        compact: Bool,
        isFocused: Binding<Bool>,
        rephrasingNoteIDs: Set<UUID>,
        canUndoRephrase: Bool,
        rephraseFeedback: NoteRephraseFeedback?,
        onSelectNote: @escaping (UUID) -> Void,
        onAddNote: @escaping () -> Void,
        onDeleteNote: @escaping (UUID) -> Void,
        onRequestKeyFocus: @escaping () -> Void,
        onRephrase: @escaping (TextRephraseStyle) -> Void,
        onUndoRephrase: @escaping () -> Void,
        onCopy: @escaping () -> Void,
        onSaveToClips: @escaping () -> Void,
        onClear: @escaping () -> Void
    ) {
        self.notes = notes
        self.activeNoteID = activeNoteID
        self._text = text
        self.isLight = isLight
        self.compact = compact
        self._isFocused = isFocused
        self.rephrasingNoteIDs = rephrasingNoteIDs
        self.canUndoRephrase = canUndoRephrase
        self.rephraseFeedback = rephraseFeedback
        self.onSelectNote = onSelectNote
        self.onAddNote = onAddNote
        self.onDeleteNote = onDeleteNote
        self.onRequestKeyFocus = onRequestKeyFocus
        self.onRephrase = onRephrase
        self.onUndoRephrase = onUndoRephrase
        self.onCopy = onCopy
        self.onSaveToClips = onSaveToClips
        self.onClear = onClear
    }

    private var cardFill: Color {
        isLight ? Color.white : Color(hex: "#171D2B")
    }

    private var cardBorder: Color {
        if isFocused {
            return NotchVaultTheme.blue.opacity(isLight ? 0.55 : 0.65)
        }
        return isLight ? Color(hex: "#CBD5E1").opacity(0.75) : Color.white.opacity(0.09)
    }

    private var primaryText: Color {
        isLight ? Color(hex: "#0F172A") : Color.white.opacity(0.95)
    }

    private var secondaryText: Color {
        isLight ? Color(hex: "#64748B") : Color.white.opacity(0.55)
    }

    private var pillFill: Color {
        isLight ? Color(hex: "#E2E8F0").opacity(0.85) : Color.white.opacity(0.10)
    }

    private var tabTrackFill: Color {
        isLight ? Color(hex: "#E8EEF6").opacity(0.9) : Color.white.opacity(0.06)
    }

    private var dividerColor: Color {
        isLight ? Color(hex: "#E2E8F0") : Color.white.opacity(0.08)
    }

    private var charCount: Int {
        text.count
    }

    private var lineCount: Int {
        guard !text.isEmpty else { return 0 }
        return text.components(separatedBy: .newlines).count
    }

    private var isEmpty: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isActiveNoteRephrasing: Bool {
        rephrasingNoteIDs.contains(activeNoteID)
    }

    private var activeFeedback: NoteRephraseFeedback? {
        guard let rephraseFeedback, rephraseFeedback.noteID == activeNoteID else { return nil }
        return rephraseFeedback
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: compact ? 10 : 12, style: .continuous)
        VStack(spacing: compact ? 5 : 6) {
            notesTabStrip

            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Jot down a command, OTP, link, or quick note…")
                            .font(.system(size: compact ? 11.5 : 12.25, design: .monospaced))
                            .foregroundStyle(secondaryText.opacity(0.75))
                            .padding(.top, compact ? 8 : 10)
                            .padding(.leading, compact ? 12 : 14)
                            .allowsHitTesting(false)
                    }

                    NoteTextEditor(
                        noteID: activeNoteID,
                        text: $text,
                        isLight: isLight,
                        fontSize: compact ? 11.5 : 12.25,
                        isFocused: $isFocused,
                        controller: editorController,
                        onRequestKeyFocus: onRequestKeyFocus,
                        onActiveListKindChanged: { kind in
                            if activeListKind != kind {
                                activeListKind = kind
                            }
                        }
                    )
                    .padding(.horizontal, compact ? 7 : 9)
                    .padding(.top, compact ? 7 : 9)
                    .padding(.bottom, !isEmpty ? 4 : (compact ? 7 : 9))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if !isEmpty {
                    Rectangle()
                        .fill(dividerColor)
                        .frame(height: 0.6)
                    rephraseBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(cardFill))
            .overlay(
                shape.strokeBorder(cardBorder, lineWidth: isFocused ? 1.0 : 0.75)
            )
            .shadow(
                color: Color.black.opacity(isLight ? 0.03 : 0.16),
                radius: 2,
                y: 1
            )

            footerToolbar
        }
    }

    // MARK: - Multiple Notes Strip
    private var notesTabStrip: some View {
        HStack(spacing: compact ? 4 : 5) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                        noteTabPill(note: note, index: index)
                    }
                }
                .padding(2)
            }
            .background(Capsule(style: .continuous).fill(tabTrackFill))

            Button {
                onAddNote()
                DispatchQueue.main.async {
                    onRequestKeyFocus()
                    isFocused = true
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: compact ? 10 : 10.5, weight: .bold))
                    .foregroundStyle(notes.count >= 30 ? secondaryText.opacity(0.5) : NotchVaultTheme.blue)
                    .frame(width: compact ? 22 : 24, height: compact ? 22 : 24)
                    .background(
                        Circle()
                            .fill(NotchVaultTheme.blue.opacity(isLight ? 0.11 : 0.20))
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(NotchVaultTheme.blue.opacity(isLight ? 0.24 : 0.34), lineWidth: 0.6)
                    )
            }
            .buttonStyle(.plain)
            .disabled(notes.count >= 30)
            .help("New Note")
            .accessibilityLabel("New note")
        }
        .frame(height: compact ? 23 : 25)
    }

    private func noteTabPill(note: ScratchpadNote, index: Int) -> some View {
        let isActive = note.id == activeNoteID
        let isHovered = hoveredNoteID == note.id
        let isBusy = rephrasingNoteIDs.contains(note.id)
        let title = note.isBlank ? "Note \(index + 1)" : note.displayTitle
        let showClose = notes.count > 1 && (isActive || isHovered)

        return HStack(spacing: 3.5) {
            Button {
                onSelectNote(note.id)
            } label: {
                HStack(spacing: 3.5) {
                    if isBusy {
                        ProgressView()
                            .controlSize(.mini)
                            .scaleEffect(0.65)
                            .frame(width: 9, height: 9)
                    }
                    Text(title)
                        .font(.system(size: compact ? 10 : 10.5, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(isActive ? (isLight ? NotchVaultTheme.blue : .white) : secondaryText)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)

            if showClose {
                Button {
                    onDeleteNote(note.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(isActive ? (isLight ? NotchVaultTheme.blue.opacity(0.75) : Color.white.opacity(0.72)) : secondaryText)
                        .frame(width: 13, height: 13)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Delete Note")
                .accessibilityLabel("Delete \(title)")
            }
        }
        .padding(.leading, compact ? 7.5 : 8.5)
        .padding(.trailing, showClose ? 4 : (compact ? 7.5 : 8.5))
        .frame(height: compact ? 19 : 21)
        .background(
            Capsule(style: .continuous)
                .fill(
                    isActive
                        ? (isLight ? Color.white : NotchVaultTheme.blue.opacity(0.32))
                        : (isHovered ? pillFill.opacity(0.7) : Color.clear)
                )
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    isActive
                        ? NotchVaultTheme.blue.opacity(isLight ? 0.35 : 0.55)
                        : Color.clear,
                    lineWidth: 0.65
                )
        )
        .onHover { hovering in
            hoveredNoteID = hovering ? note.id : (hoveredNoteID == note.id ? nil : hoveredNoteID)
        }
    }

    // MARK: - Inline Rephrase Options Bar (shown for written notes)
    private var rephraseBar: some View {
        HStack(spacing: compact ? 4 : 5) {
            HStack(spacing: 3) {
                if isActiveNoteRephrasing {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(NotchVaultTheme.violet)
                        .scaleEffect(0.72)
                        .frame(width: 11, height: 11)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: compact ? 9 : 9.5, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.violet)
                }
                if !compact {
                    Text("Rephrase")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(secondaryText)
                }
            }

            HStack(spacing: 3.5) {
                ForEach(TextRephraseStyle.allCases) { style in
                    Button {
                        onRephrase(style)
                    } label: {
                        Text(style.shortLabel)
                            .font(.system(size: compact ? 9.5 : 10, weight: .semibold))
                            .foregroundStyle(isActiveNoteRephrasing ? secondaryText : NotchVaultTheme.violet)
                            .padding(.horizontal, compact ? 6 : 7.5)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(NotchVaultTheme.violet.opacity(isLight ? 0.09 : 0.16))
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(
                                        NotchVaultTheme.violet.opacity(isLight ? 0.22 : 0.34),
                                        lineWidth: 0.55
                                    )
                            )
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)
                    .disabled(isActiveNoteRephrasing)
                    .help("Rephrase note (\(style.rawValue))")
                }
            }

            Spacer(minLength: 2)

            if let feedback = activeFeedback {
                Text(feedback.message)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(feedback.isError ? NotchVaultTheme.coral : NotchVaultTheme.mint)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(-1)
                    .help(feedback.message)
            }

            if canUndoRephrase && !isActiveNoteRephrasing {
                Button(action: onUndoRephrase) {
                    HStack(spacing: 2.5) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 8.5, weight: .bold))
                        Text("Undo")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(NotchVaultTheme.blue)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(NotchVaultTheme.blue.opacity(isLight ? 0.10 : 0.20))
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(.plain)
                .help("Revert note to text before rephrasing")
            }
        }
        .padding(.horizontal, compact ? 7 : 9)
        .padding(.vertical, compact ? 4 : 5)
        .background(
            NotchVaultTheme.violet.opacity(isLight ? 0.03 : 0.06)
        )
    }

    // MARK: - Formatting & Note Actions Footer
    private var footerToolbar: some View {
        HStack(spacing: compact ? 5 : 6) {
            // Bullet & Numbered List toggles
            HStack(spacing: 2) {
                formatButton(
                    systemName: "list.bullet",
                    isActive: activeListKind == .bullet,
                    helpText: "Bullet List",
                    accessibilityLabel: "Toggle bullet list"
                ) {
                    onRequestKeyFocus()
                    editorController.applyTransform(ScratchpadFormatting.toggleBullets) { updated in
                        text = updated
                    }
                }
                formatButton(
                    systemName: "list.number",
                    isActive: activeListKind == .numbered,
                    helpText: "Numbered List",
                    accessibilityLabel: "Toggle numbered list"
                ) {
                    onRequestKeyFocus()
                    editorController.applyTransform(ScratchpadFormatting.toggleNumbering) { updated in
                        text = updated
                    }
                }
            }
            .padding(2)
            .background(Capsule(style: .continuous).fill(tabTrackFill))

            Text(compact
                 ? "\(charCount)c · \(lineCount)L"
                 : "\(charCount) \(charCount == 1 ? "char" : "chars") · \(lineCount) \(lineCount == 1 ? "line" : "lines")")
                .font(.system(size: compact ? 10 : 10.5, weight: .medium))
                .foregroundStyle(secondaryText)
                .monospacedDigit()
                .lineLimit(1)

            Spacer(minLength: 4)

            HStack(spacing: compact ? 4 : 5) {
                toolbarPill(
                    title: "Copy",
                    systemName: "doc.on.doc",
                    foreground: isEmpty ? secondaryText : .white,
                    background: isEmpty ? pillFill : NotchVaultTheme.blue,
                    disabled: isEmpty,
                    action: onCopy
                )

                toolbarPill(
                    title: compact ? "Save" : "Save Clip",
                    systemName: "square.and.arrow.down",
                    foreground: isEmpty ? secondaryText : NotchVaultTheme.indigo,
                    background: isEmpty ? pillFill : NotchVaultTheme.indigo.opacity(isLight ? 0.12 : 0.22),
                    disabled: isEmpty,
                    action: onSaveToClips
                )

                toolbarPill(
                    title: compact ? nil : "Clear",
                    systemName: "trash",
                    foreground: isEmpty ? secondaryText : NotchVaultTheme.coral,
                    background: isEmpty ? pillFill : NotchVaultTheme.coral.opacity(isLight ? 0.11 : 0.18),
                    disabled: isEmpty,
                    action: onClear
                )
            }
        }
    }

    private func formatButton(
        systemName: String,
        isActive: Bool,
        helpText: String,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: compact ? 9.5 : 10.5, weight: .semibold))
                .foregroundStyle(isActive ? (isLight ? NotchVaultTheme.blue : .white) : secondaryText)
                .frame(width: compact ? 22 : 24, height: compact ? 18 : 20)
                .background(
                    Capsule(style: .continuous)
                        .fill(isActive ? (isLight ? Color.white : NotchVaultTheme.blue.opacity(0.38)) : Color.clear)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(isActive ? NotchVaultTheme.blue.opacity(isLight ? 0.3 : 0.55) : Color.clear, lineWidth: 0.55)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(helpText)
        .accessibilityLabel(accessibilityLabel)
    }

    private func toolbarPill(
        title: String?,
        systemName: String,
        foreground: Color,
        background: Color,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: title == nil ? 0 : 3.5) {
                Image(systemName: systemName)
                    .font(.system(size: compact ? 9 : 9.5, weight: .semibold))
                if let title {
                    Text(title)
                        .font(.system(size: compact ? 10 : 10.5, weight: .semibold))
                }
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, title == nil ? (compact ? 6.5 : 7.5) : (compact ? 7.5 : 9))
            .padding(.vertical, compact ? 3.5 : 4)
            .background(Capsule(style: .continuous).fill(background))
            .opacity(disabled ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(title ?? "Clear note")
        .accessibilityLabel(title ?? "Clear note")
    }
}

// MARK: - AppKit NSTextView Wrapper (Selection-Aware Lists & Smart Return)
@MainActor
private final class NoteEditorController: ObservableObject {
    weak var textView: ScratchpadNSTextView?

    func applyTransform(
        _ transform: (String, NSRange) -> (text: String, selectedRange: NSRange),
        onCommit: (String) -> Void
    ) {
        guard let textView else { return }
        let current = textView.string
        let selection = textView.selectedRange()
        let result = transform(current, selection)
        guard result.text != current || result.selectedRange != selection else { return }
        let fullRange = NSRange(location: 0, length: (current as NSString).length)
        if textView.shouldChangeText(in: fullRange, replacementString: result.text) {
            textView.replaceCharacters(in: fullRange, with: result.text)
            textView.didChangeText()
            textView.setSelectedRange(result.selectedRange)
            onCommit(result.text)
        } else {
            textView.string = result.text
            textView.setSelectedRange(result.selectedRange)
            onCommit(result.text)
        }
        textView.window?.makeFirstResponder(textView)
        textView.notifyListKind()
    }
}

private final class ScratchpadNSTextView: NSTextView {
    var onRequestKeyFocus: (() -> Void)?
    var onFocusChange: ((Bool) -> Void)?
    var onListKindChange: ((ScratchpadListKind?) -> Void)?

    override func mouseDown(with event: NSEvent) {
        onRequestKeyFocus?()
        super.mouseDown(with: event)
        if window?.firstResponder !== self {
            window?.makeFirstResponder(self)
        }
    }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became {
            onFocusChange?(true)
            notifyListKind()
        }
        return became
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned {
            onFocusChange?(false)
        }
        return resigned
    }

    func notifyListKind() {
        let kind = ScratchpadFormatting.currentLineListKind(in: string, selectedRange: selectedRange())
        onListKindChange?(kind)
    }
}

private struct NoteTextEditor: NSViewRepresentable {
    let noteID: UUID
    @Binding var text: String
    let isLight: Bool
    let fontSize: CGFloat
    @Binding var isFocused: Bool
    let controller: NoteEditorController
    let onRequestKeyFocus: () -> Void
    let onActiveListKindChanged: (ScratchpadListKind?) -> Void

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NoteTextEditor
        var lastNoteID: UUID?
        var isUpdatingProgrammatically = false

        init(parent: NoteTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdatingProgrammatically, let textView = notification.object as? ScratchpadNSTextView else { return }
            let updated = textView.string
            if parent.text != updated {
                parent.text = updated
            }
            textView.notifyListKind()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? ScratchpadNSTextView else { return }
            textView.notifyListKind()
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard commandSelector == #selector(NSResponder.insertNewline(_:)),
                  let editor = textView as? ScratchpadNSTextView,
                  editor.selectedRange().length == 0 else {
                return false
            }
            let current = editor.string
            let caret = editor.selectedRange().location
            guard let result = ScratchpadFormatting.handleReturn(in: current, caretLocation: caret) else {
                return false
            }
            let fullRange = NSRange(location: 0, length: (current as NSString).length)
            isUpdatingProgrammatically = true
            defer { isUpdatingProgrammatically = false }
            if editor.shouldChangeText(in: fullRange, replacementString: result.text) {
                editor.replaceCharacters(in: fullRange, with: result.text)
                editor.didChangeText()
            } else {
                editor.string = result.text
            }
            editor.setSelectedRange(result.selectedRange)
            parent.text = result.text
            editor.notifyListKind()
            return true
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay

        let textView = ScratchpadNSTextView()
        textView.delegate = context.coordinator
        textView.drawsBackground = false
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.allowsUndo = true
        textView.usesFindBar = false
        textView.textContainerInset = NSSize(width: 0, height: 1)
        textView.textContainer?.lineFragmentPadding = 5
        textView.textContainer?.widthTracksTextView = true
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.minSize = NSSize(width: 0, height: 0)

        textView.font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        let textColor = isLight ? NSColor(srgbRed: 15/255, green: 23/255, blue: 42/255, alpha: 1) : NSColor.white.withAlphaComponent(0.95)
        textView.textColor = textColor
        textView.insertionPointColor = textColor
        textView.string = text

        context.coordinator.lastNoteID = noteID
        controller.textView = textView

        wireCallbacks(on: textView, coordinator: context.coordinator)
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? ScratchpadNSTextView else { return }
        controller.textView = textView
        wireCallbacks(on: textView, coordinator: context.coordinator)

        textView.font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        let textColor = isLight ? NSColor(srgbRed: 15/255, green: 23/255, blue: 42/255, alpha: 1) : NSColor.white.withAlphaComponent(0.95)
        textView.textColor = textColor
        textView.insertionPointColor = textColor

        let noteChanged = context.coordinator.lastNoteID != noteID
        if noteChanged || textView.string != text {
            context.coordinator.isUpdatingProgrammatically = true
            let previousSelection = textView.selectedRange()
            textView.string = text
            let newLength = (text as NSString).length
            if noteChanged {
                context.coordinator.lastNoteID = noteID
                textView.undoManager?.removeAllActions()
                textView.setSelectedRange(NSRange(location: newLength, length: 0))
            } else {
                let clampedLoc = min(previousSelection.location, newLength)
                let clampedLen = min(previousSelection.length, newLength - clampedLoc)
                textView.setSelectedRange(NSRange(location: clampedLoc, length: clampedLen))
            }
            context.coordinator.isUpdatingProgrammatically = false
            textView.notifyListKind()
        }

        if isFocused {
            if let window = textView.window, window.firstResponder !== textView {
                DispatchQueue.main.async {
                    guard textView.window?.firstResponder !== textView else { return }
                    onRequestKeyFocus()
                    textView.window?.makeFirstResponder(textView)
                }
            }
        } else if let window = textView.window, window.firstResponder === textView {
            DispatchQueue.main.async {
                if !isFocused, textView.window?.firstResponder === textView {
                    textView.window?.makeFirstResponder(nil)
                }
            }
        }
    }

    private func wireCallbacks(on textView: ScratchpadNSTextView, coordinator: Coordinator) {
        textView.onRequestKeyFocus = { [weak coordinator] in
            coordinator?.parent.onRequestKeyFocus()
        }
        textView.onFocusChange = { [weak coordinator] focused in
            DispatchQueue.main.async {
                guard let coordinator else { return }
                if coordinator.parent.isFocused != focused {
                    coordinator.parent.isFocused = focused
                }
            }
        }
        textView.onListKindChange = { [weak coordinator] kind in
            DispatchQueue.main.async {
                coordinator?.parent.onActiveListKindChanged(kind)
            }
        }
    }
}
