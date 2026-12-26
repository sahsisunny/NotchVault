import AppKit
import SwiftUI
import UniformTypeIdentifiers
import NotchVaultCore

/// Rich type-aware inspector matching the native macOS card aesthetic:
/// - Clean header with icon badge, title, source/time, subtle icon tags, and quiet icon-only controls
/// - Dedicated preview card per item type (all 10 types)
/// - Type-specific primary quick actions
/// - Pastel-bordered on-device Apple Intelligence card (disabled for Vault secrets)
/// - Bottom metadata & privacy strip
public struct ClipInspectorView: View {
    @ObservedObject var store: ClipboardStore
    let item: ClipboardItem
    var previousItem: ClipboardItem?
    var onRevealVaultItem: ((ClipboardItem) -> Void)?
    var onMoveVaultToHistory: ((ClipboardItem) -> Void)?
    var revealedPlaintext: String?

    @State private var aiInsight: AppleIntelligenceInsight?
    @State private var aiInsightItemID: UUID?
    @State private var runningAIItemID: UUID?
    @State private var runningAIAction: AppleIntelligenceAction?
    @State private var aiRequestToken: UUID = UUID()
    @State private var askAIQuestion: String = ""
    @FocusState private var askAIFocused: Bool
    @State private var showQRPopover: Bool = false
    @State private var jsonViewMode: JSONViewMode = .pretty
    @State private var modelSheetPayload: GeneratedModelPayload?
    @State private var showDiffSheet: Bool = false
    @State private var ocrText: String?
    @State private var isExtractingOCR: Bool = false
    @State private var pdfThumb: NSImage?
    @State private var pdfSummary: PDFSummaryInfo?
    @State private var validationMessage: String?
    @State private var isEditingVaultTitle: Bool = false
    @State private var draftVaultTitle: String = ""
    @FocusState private var vaultTitleFocused: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum JSONViewMode: String, CaseIterable {
        case pretty = "Pretty"
        case tree = "Tree"
    }

    private var isLight: Bool { colorScheme == .light }

    private var cardBackground: Color {
        NotchVaultTheme.card(isLight: isLight)
    }

    private var cardBorder: Color {
        NotchVaultTheme.cardBorder(isLight: isLight)
    }

    private var aiGradient: LinearGradient {
        NotchVaultTheme.aiGradient
    }

    private var isPDFItem: Bool {
        item.kind == .fileReference && item.filePaths?.count == 1 && ClipboardIntelligence.isPDFPath(item.filePaths![0])
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerRow

                primaryActionToolbar

                previewCard

                if !item.isVaultSecret {
                    primaryQuickActions
                    appleIntelligenceCard
                } else {
                    vaultEncryptionCard
                }

                footerMetaStrip
            }
            .padding(24)
            .id(item.id)
            .vanishOnDelete(
                isDeleting: store.deletingItemIDs.contains(item.id),
                style: store.settings.deleteAnimationStyle,
                reduceMotion: reduceMotion || store.settings.reduceMotionOverride,
                subtle: true,
                accentColor: item.isVaultSecret ? NotchVaultTheme.mint : item.kind.badgeColor,
                seed: item.id.hashValue
            )
        }
        .background(NotchVaultTheme.canvas(isLight: isLight))
        .onChange(of: item.id) { _, _ in
            ocrText = nil
            validationMessage = nil
            pdfThumb = nil
            pdfSummary = nil
            isEditingVaultTitle = false
            draftVaultTitle = ""
            askAIQuestion = ""
            askAIFocused = false
            if runningAIItemID != item.id {
                runningAIItemID = nil
                runningAIAction = nil
                aiRequestToken = UUID()
            }
            loadPDFIfNeeded()
        }
        .onChange(of: item.kind) { _, _ in
            validationMessage = nil
        }
        .onAppear {
            loadPDFIfNeeded()
        }
        .sheet(item: $modelSheetPayload) { payload in
            GeneratedModelSheet(
                title: payload.title,
                code: payload.code,
                onCopy: {
                    store.copyToClipboard(payload.code, label: "Copied \(payload.title)")
                },
                onSaved: { message in
                    store.showToast(message)
                }
            )
        }
        .sheet(isPresented: $showDiffSheet) {
            ClipDiffSheet(
                currentTitle: item.displayTitle,
                currentText: item.content,
                previousTitle: previousItem?.displayTitle ?? "Previous Clip",
                previousText: previousItem?.content ?? ""
            )
        }
    }

    // MARK: - Header Row (Exact Mockup Style)
    private var headerRow: some View {
        HStack(alignment: .top, spacing: 12) {
            headerIconBadge

            VStack(alignment: .leading, spacing: 4) {
                if item.isVaultSecret && isEditingVaultTitle {
                    HStack(spacing: 6) {
                        TextField("Secret title (e.g. Anthropic API Key)", text: $draftVaultTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 16, weight: .bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(cardBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(NotchVaultTheme.blue, lineWidth: 1.4))
                            .focused($vaultTitleFocused)
                            .onSubmit {
                                commitVaultTitleEdit()
                            }
                            .onKeyPress(.escape) {
                                isEditingVaultTitle = false
                                return .handled
                            }

                        Button {
                            commitVaultTitleEdit()
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(NotchVaultTheme.blue))
                        }
                        .buttonStyle(.plain)
                        .disabled(draftVaultTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .help("Save title (↵)")
                        .accessibilityLabel("Save secret title")
                        .accessibilityHint("Saves the updated title and refreshes the detected provider icon.")

                        Button {
                            isEditingVaultTitle = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(cardBackground))
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(cardBorder, lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                        .help("Cancel (Esc)")
                        .accessibilityLabel("Cancel renaming")
                        .accessibilityHint("Discards title changes.")
                    }
                } else {
                    HStack(spacing: 7) {
                        Text(headerTitle)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if item.isVaultSecret {
                            Button {
                                draftVaultTitle = item.snippetTitle ?? ""
                                isEditingVaultTitle = true
                                vaultTitleFocused = true
                            } label: {
                                Image(systemName: "pencil")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 22, height: 22)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.08))
                                    )
                            }
                            .buttonStyle(.plain)
                            .help("Rename secret (auto-detects brand icon)")
                            .accessibilityLabel("Rename secret")
                            .accessibilityHint("Edit the secret title and auto-detect its provider icon.")
                        }
                    }
                }

                HStack(spacing: 5) {
                    if let sourceSymbol = ClipboardSourceResolver.symbolName(for: item) {
                        Image(systemName: sourceSymbol)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(NotchVaultTheme.cyan)
                    }
                    if let app = item.sourceApp {
                        Text(app)
                    }
                    Text("·")
                    Text(item.relativeTimeLabel())
                }
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

                let isAutoTagging = store.categorizingItemIDs.contains(item.id)
                if !item.allTags.isEmpty || isAutoTagging {
                    HStack(spacing: 6) {
                        ForEach(item.allTags.prefix(4), id: \.self) { tag in
                            HStack(spacing: 3.5) {
                                Image(systemName: tagIcon(for: tag))
                                    .font(.system(size: 9, weight: .semibold))
                                Text(tag)
                                    .font(.system(size: 10.5, weight: .medium))
                            }
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isLight ? Color.black.opacity(0.055) : Color.white.opacity(0.08))
                            )
                        }
                        if isAutoTagging {
                            HStack(spacing: 4) {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(NotchVaultTheme.violet)
                                Text("Tagging…")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(NotchVaultTheme.violet)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(NotchVaultTheme.violet.opacity(isLight ? 0.10 : 0.18))
                            )
                            .transition(.opacity)
                            .accessibilityLabel("Tagging with Apple Intelligence")
                        }
                    }
                    .padding(.top, 3)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isAutoTagging)
                }
            }

            Spacer(minLength: 8)
        }
    }

    // MARK: - Universal Action Toolbar (Primary Copy Left · Pin / Vault / Delete Right)
    private var primaryActionToolbar: some View {
        let primaryLabel: String = {
            if item.isVaultSecret { return "Copy (30s)" }
            switch item.kind {
            case .image: return "Copy Image"
            case .hexColor: return "Copy HEX"
            default: return "Copy"
            }
        }()

        return HStack(spacing: 8) {
            // Solid Royal-Blue Primary Copy Action
            Button {
                if item.isVaultSecret {
                    store.copySecretWithAutoClear(item, seconds: 30)
                } else if item.kind == .hexColor, let c = ClipboardIntelligence.parseColor(item.content) {
                    store.copyToClipboard(c.hex, label: "Copied \(c.hex)")
                } else {
                    store.copyItem(item)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12, weight: .semibold))
                    Text(primaryLabel)
                        .font(.system(size: 12.5, weight: .semibold))
                    if !item.isVaultSecret {
                        Text("⌘C")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(NotchVaultTheme.blue)
                )
                .shadow(color: NotchVaultTheme.blue.opacity(isLight ? 0.25 : 0.35), radius: 5, y: 1.5)
            }
            .buttonStyle(.plain)
            .help(item.isVaultSecret ? "Copy secret with 30s auto-clear" : "Copy to clipboard (⌘C)")
            .accessibilityLabel(primaryLabel)
            .accessibilityHint(item.isVaultSecret ? "Copies secret and clears the clipboard after 30 seconds." : "Copies this clip to the clipboard.")

            Spacer(minLength: 8)

            // Secondary Action Cluster
            if !item.isVaultSecret {
                toolbarActionButton(
                    item.isPinned ? "Unpin" : "Pin",
                    icon: item.isPinned ? "pin.fill" : "pin",
                    tint: item.isPinned ? NotchVaultTheme.amber : nil,
                    accessibilityHint: item.isPinned ? "Removes pin from this clip." : "Pins this clip for quick access."
                ) {
                    store.togglePin(item)
                }
            }

            if item.isVaultSecret {
                toolbarActionButton(
                    revealedPlaintext != nil ? "Hide Secret" : "Reveal (Touch ID)",
                    icon: revealedPlaintext != nil ? "eye.slash" : "touchid",
                    tint: revealedPlaintext != nil ? NotchVaultTheme.mint : nil,
                    accessibilityLabel: revealedPlaintext != nil ? "Hide Secret" : "Reveal Secret with Touch ID",
                    accessibilityHint: revealedPlaintext != nil ? "Masks the secret value immediately." : "Authenticates to temporarily reveal the secret value."
                ) {
                    onRevealVaultItem?(item)
                }
                toolbarActionButton(
                    "Move to History",
                    icon: "arrow.uturn.backward",
                    accessibilityHint: "Decrypts this item and moves it back to clipboard history."
                ) {
                    onMoveVaultToHistory?(item)
                }
            } else if item.kind != .image && item.kind != .fileReference {
                toolbarActionButton(
                    "Move to Vault",
                    icon: "lock",
                    accessibilityHint: "Encrypts this item in the local Keychain-backed Vault."
                ) {
                    store.moveItemToVault(item)
                }
            }

            Button {
                store.deleteItem(item)
            } label: {
                HStack(spacing: 5.5) {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5, weight: .medium))
                    Text("Delete")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(NotchVaultTheme.coral)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(NotchVaultTheme.coral.opacity(isLight ? 0.08 : 0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(NotchVaultTheme.coral.opacity(isLight ? 0.28 : 0.36), lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)
            .disabled(store.deletingItemIDs.contains(item.id))
            .help("Delete item (⌘⌫)")
            .accessibilityLabel("Delete")
            .accessibilityHint("Deletes this clip.")
        }
    }

    private func toolbarActionButton(
        _ title: String,
        icon: String,
        tint: Color? = nil,
        accessibilityLabel: String? = nil,
        accessibilityHint: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5.5) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(tint ?? .secondary)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tint ?? .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill((tint.map { $0.opacity(isLight ? 0.09 : 0.16) }) ?? cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder((tint?.opacity(0.32)) ?? cardBorder, lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(isLight ? 0.025 : 0.14), radius: 2, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityHint(accessibilityHint ?? "")
    }

    private func commitVaultTitleEdit() {
        let cleaned = draftVaultTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        store.updateItemTitle(item, title: cleaned)
        isEditingVaultTitle = false
    }

    @ViewBuilder
    private var headerIconBadge: some View {
        let tint: Color = item.isVaultSecret ? NotchVaultTheme.mint : (isPDFItem ? Color(hex: "#FF3B30") : item.kind.badgeColor)
        let symbol: String = item.isVaultSecret ? "lock.shield.fill" : (isPDFItem ? "doc.richtext.fill" : item.kind.systemImage)

        if item.isVaultSecret {
            VaultProviderIconView(
                title: isEditingVaultTitle ? draftVaultTitle : (item.snippetTitle ?? headerTitle),
                maskedPreview: item.maskedPreview,
                kindLabel: item.allTags.first,
                size: 42
            )
            .animation(.easeOut(duration: 0.16), value: isEditingVaultTitle ? draftVaultTitle : headerTitle)
        } else if item.kind == .hexColor, let c = ClipboardIntelligence.parseColor(item.content) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(hex: c.hex))
                .frame(width: 42, height: 42)
                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(cardBorder, lineWidth: 0.8))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 42, height: 42)
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
    }

    private var headerTitle: String {
        if item.isVaultSecret {
            return item.snippetTitle ?? item.sensitiveReason ?? "Vault Secret"
        }
        if isPDFItem, let p = item.filePaths?.first {
            return URL(fileURLWithPath: p).lastPathComponent
        }
        if let title = item.snippetTitle, !title.isEmpty {
            return title
        }
        if item.kind == .url { return "URL" }
        if item.kind == .hexColor { return item.content.uppercased() }
        return item.kind.rawValue
    }

    // MARK: - Type-Specific Preview Card
    @ViewBuilder
    private var previewCard: some View {
        if item.isVaultSecret {
            vaultPreviewCard
        } else {
            switch item.kind {
            case .url:
                urlPreviewCard
            case .json:
                jsonPreviewCard
            case .shell:
                terminalPreviewCard
            case .code, .sql, .html, .css, .xml:
                codePreviewCard
            case .image:
                imagePreviewCard
            case .fileReference:
                if isPDFItem {
                    pdfPreviewCard
                } else {
                    genericFilesPreviewCard
                }
            case .hexColor:
                colorPreviewCard
            case .jwt:
                jwtPreviewCard
            case .base64:
                base64PreviewCard
            case .uuid:
                uuidPreviewCard
            case .timestamp:
                timestampPreviewCard
            default:
                plainTextPreviewCard
            }
        }
    }

    // 1. URL / Link
    private var urlPreviewCard: some View {
        let rawURL = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let domain = ClipboardIntelligence.urlDomain(rawURL) ?? "web"
        let cleanDomain = domain.hasPrefix("www.") ? String(domain.dropFirst(4)) : domain
        let title = ClipboardIntelligence.urlHumanTitle(rawURL)
        let isHTTPS = rawURL.lowercased().hasPrefix("https://")
        let queryCount = ClipboardIntelligence.urlQueryItems(rawURL).count

        return cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(NotchVaultTheme.blue.opacity(0.12))
                            .frame(width: 36, height: 36)
                        Text(String(cleanDomain.prefix(1)).uppercased())
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(NotchVaultTheme.blue)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(cleanDomain)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Text(rawURL)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        store.copyToClipboard(rawURL, label: "Copied URL")
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy URL")
                    .accessibilityLabel("Copy URL")
                    .accessibilityHint("Copies the full URL to the clipboard.")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(cardBorder, lineWidth: 0.6)
                )

                HStack(spacing: 8) {
                    metaBadge(
                        isHTTPS ? "HTTPS Secure Connection" : "HTTP Connection",
                        icon: isHTTPS ? "lock.fill" : "exclamationmark.triangle",
                        tint: isHTTPS ? NotchVaultTheme.mint : NotchVaultTheme.amber
                    )
                    if queryCount > 0 {
                        metaBadge("\(queryCount) query param\(queryCount == 1 ? "" : "s")", icon: "line.3.horizontal.decrease.circle", tint: .secondary)
                    }
                }
            }
        }
    }

    // 2. Code & Snippets
    private var codePreviewCard: some View {
        cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    metaBadge((item.language ?? item.kind.shortLabel).uppercased(), icon: "chevron.left.forwardslash.chevron.right", tint: item.kind.badgeColor)
                    Spacer()
                    Text("\(item.lineCount) lines · \(item.characterCount) chars")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                ScrollView([.vertical, .horizontal]) {
                    SyntaxCodeView(
                        text: item.content,
                        kind: item.kind,
                        showLineNumbers: item.lineCount > 2,
                        wrapLines: true,
                        fontSize: 12.5
                    )
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 290)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.32))
                )
            }
        }
    }

    // 3. JSON / API Data (with Collapsible Tree View!)
    private var jsonPreviewCard: some View {
        cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    metaBadge("JSON", icon: "curlybraces", tint: item.kind.badgeColor)
                    if let msg = validationMessage {
                        metaBadge(msg, icon: msg.contains("Valid") ? "checkmark.circle.fill" : "xmark.circle.fill", tint: msg.contains("Valid") ? NotchVaultTheme.mint : NotchVaultTheme.coral)
                    }
                    Spacer()
                    Picker("", selection: $jsonViewMode) {
                        ForEach(JSONViewMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 130)
                    .controlSize(.small)
                    .accessibilityLabel("JSON View Mode")
                }

                ScrollView {
                    if jsonViewMode == .tree,
                       let data = item.content.data(using: .utf8),
                       let obj = try? JSONSerialization.jsonObject(with: data) {
                        JSONTreeView(root: obj)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        let display = (try? ClipboardIntelligence.formatJSON(item.content)) ?? item.content
                        SyntaxCodeView(text: display, kind: .json, showLineNumbers: true, wrapLines: true, fontSize: 12.5)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxHeight: 290)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.32))
                )
            }
        }
    }

    // 4. Terminal / Commands
    private var terminalPreviewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("$")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(NotchVaultTheme.mint)
                SyntaxCodeView(text: item.content, kind: .shell, showLineNumbers: false, wrapLines: true, fontSize: 13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    store.copyItem(item)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .buttonStyle(.plain)
                .help("Copy command")
                .accessibilityLabel("Copy command")
                .accessibilityHint("Copies the shell command to the clipboard.")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: "#141820"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7)
        )
    }

    // 5. Image / Screenshot
    private var imagePreviewCard: some View {
        let imgURL = item.imageFileName.map { store.storage.imageURL(for: $0) }
        let fileSizeStr = imgURL.map { ClipboardIntelligence.humanByteSize(ClipMediaHelpers.fileSize(at: $0.path)) }

        return cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                if let img = store.loadImage(for: item) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(cardBorder, lineWidth: 0.6))
                }

                HStack(spacing: 8) {
                    if let w = item.imageWidth, let h = item.imageHeight {
                        metaBadge("\(w) × \(h) px", icon: "aspectratio", tint: .secondary)
                    }
                    if let fileSizeStr {
                        metaBadge(fileSizeStr, icon: "internaldrive", tint: .secondary)
                    }
                }

                if let ocrText {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Extracted Text (OCR)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Copy Text") { store.copyToClipboard(ocrText, label: "Copied OCR text") }
                                .font(.caption2.weight(.semibold))
                                .buttonStyle(.plain)
                                .foregroundStyle(NotchVaultTheme.blue)
                        }
                        Text(ocrText)
                            .font(.system(size: 11.5, design: .monospaced))
                            .textSelection(.enabled)
                            .lineLimit(6)
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
    }

    // 6. PDF / Document
    private var pdfPreviewCard: some View {
        let path = item.filePaths?.first ?? ""
        let size = pdfSummary?.fileSize ?? ClipMediaHelpers.fileSize(at: path)

        return cardContainer {
            HStack(alignment: .top, spacing: 16) {
                if let thumb = pdfThumb {
                    Image(nsImage: thumb)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 116, height: 152)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(cardBorder, lineWidth: 0.8))
                        .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
                } else {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                        .resizable()
                        .frame(width: 72, height: 72)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(URL(fileURLWithPath: path).lastPathComponent)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(2)
                    Text(path)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    HStack(spacing: 6) {
                        metaBadge("PDF", icon: "doc.richtext", tint: Color(hex: "#FF3B30"))
                        if let pages = pdfSummary?.pageCount {
                            metaBadge("\(pages) page\(pages == 1 ? "" : "s")", icon: "book.pages", tint: .secondary)
                        }
                        metaBadge(ClipboardIntelligence.humanByteSize(size), icon: "internaldrive", tint: .secondary)
                    }
                    if let sample = pdfSummary?.textSample, !sample.isEmpty {
                        Text(sample)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(4)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    // 7. Generic File(s)
    private var genericFilesPreviewCard: some View {
        let paths = item.filePaths ?? []
        return cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    // Stacked icons when multiple files
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(paths.prefix(3).enumerated().reversed()), id: \.offset) { idx, p in
                            Image(nsImage: NSWorkspace.shared.icon(forFile: p))
                                .resizable()
                                .frame(width: 40, height: 40)
                                .offset(x: CGFloat(idx * 8), y: CGFloat(idx * 4))
                        }
                    }
                    .frame(width: paths.count > 1 ? 60 : 42, height: paths.count > 1 ? 50 : 42, alignment: .topLeading)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(paths.count == 1 ? URL(fileURLWithPath: paths[0]).lastPathComponent : "\(paths.count) Files")
                            .font(.system(size: 14, weight: .semibold))
                        let totalSize = paths.reduce(Int64(0)) { $0 + ClipMediaHelpers.fileSize(at: $1) }
                        let ext = paths.first.map { URL(fileURLWithPath: $0).pathExtension.uppercased() } ?? ""
                        HStack(spacing: 6) {
                            if !ext.isEmpty && paths.count == 1 {
                                metaBadge(ext, icon: "doc", tint: NotchVaultTheme.indigo)
                            }
                            metaBadge(ClipboardIntelligence.humanByteSize(totalSize), icon: "internaldrive", tint: .secondary)
                        }
                    }
                    Spacer()
                }

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    ForEach(paths.prefix(6), id: \.self) { p in
                        HStack(spacing: 8) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: p))
                                .resizable()
                                .frame(width: 18, height: 18)
                            Text(URL(fileURLWithPath: p).lastPathComponent)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            Text(ClipboardIntelligence.humanByteSize(ClipMediaHelpers.fileSize(at: p)))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    // 8. Plain Text / Notes
    private var plainTextPreviewCard: some View {
        let words = ClipboardIntelligence.wordCount(item.content)
        return cardContainer {
            VStack(alignment: .leading, spacing: 10) {
                ScrollView {
                    Text(item.content)
                        .font(.system(size: 13.5, design: item.kind == .jwt || item.kind == .uuid || item.kind == .base64 ? .monospaced : .default))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .lineSpacing(3)
                }
                .frame(maxHeight: 260)

                HStack(spacing: 8) {
                    metaBadge("\(words) word\(words == 1 ? "" : "s")", icon: "text.word.spacing", tint: .secondary)
                    metaBadge("\(item.characterCount) chars", icon: "character", tint: .secondary)
                    metaBadge("\(item.lineCount) line\(item.lineCount == 1 ? "" : "s")", icon: "text.alignleft", tint: .secondary)
                }
            }
        }
    }

    // 9. Color (HEX / RGB)
    private var colorPreviewCard: some View {
        cardContainer {
            if let c = ClipboardIntelligence.parseColor(item.content) {
                VStack(alignment: .leading, spacing: 14) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(hex: c.hex))
                        .frame(height: 118)
                        .overlay(
                            VStack(spacing: 2) {
                                Text("Aa")
                                    .font(.system(size: 30, weight: .bold))
                                Text(c.hex)
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            }
                            .foregroundStyle(c.prefersWhiteText ? Color.white : Color(hex: "#111827"))
                        )
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(cardBorder, lineWidth: 0.7))

                    HStack(spacing: 8) {
                        metaBadge(
                            "WCAG \(c.wcagGrade) (\(String(format: "%.1f", c.bestContrastRatio)):1)",
                            icon: "checkmark.seal.fill",
                            tint: c.bestContrastRatio >= 4.5 ? NotchVaultTheme.mint : NotchVaultTheme.amber
                        )
                        metaBadge(
                            "White \(String(format: "%.1f", c.contrastAgainstWhite)):1",
                            icon: "circle.fill",
                            tint: .secondary
                        )
                        metaBadge(
                            "Black \(String(format: "%.1f", c.contrastAgainstBlack)):1",
                            icon: "circle",
                            tint: .secondary
                        )
                    }
                }
            }
        }
    }

    // 10. Secret / Vault Item
    private var vaultPreviewCard: some View {
        cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    metaBadge(item.allTags.first ?? "Secret", icon: "key.fill", tint: NotchVaultTheme.mint)
                    metaBadge("AES-256-GCM · Keychain", icon: "lock.shield.fill", tint: .secondary)
                    Spacer()
                }
                Text(revealedPlaintext ?? (item.maskedPreview ?? "••••••••••••••••"))
                    .id("\(item.id)-\(revealedPlaintext != nil)")
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(revealedPlaintext != nil ? .primary : .secondary)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                    )
                Text(revealedPlaintext != nil ? "Visible temporarily — auto-hides after 15s." : "Value masked for privacy. Use Touch ID / password to reveal.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // 11. JWT Token
    private var jwtPreviewCard: some View {
        let rawToken = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let decoded = ClipboardIntelligence.decodeJWT(rawToken)
        let segmentCount = rawToken.split(separator: ".").count

        return cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                // Header status row
                HStack(spacing: 8) {
                    metaBadge("JWT", icon: "key.viewfinder", tint: item.kind.badgeColor)
                    if let decoded {
                        if let _ = decoded.expirationDate {
                            metaBadge(
                                decoded.isExpired ? "Expired" : "Valid",
                                icon: decoded.isExpired ? "exclamationmark.circle.fill" : "checkmark.circle.fill",
                                tint: decoded.isExpired ? NotchVaultTheme.coral : NotchVaultTheme.mint
                            )
                        } else {
                            metaBadge("No exp", icon: "minus.circle", tint: .secondary)
                        }
                    } else {
                        metaBadge("Invalid JWT", icon: "xmark.circle.fill", tint: NotchVaultTheme.coral)
                    }
                    Spacer()
                    Text("\(segmentCount) segment\(segmentCount == 1 ? "" : "s")")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                // Explicit unverified-signature warning banner
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.amber)
                    Text("Decoding does not verify signature — never transmit externally")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(isLight ? Color(hex: "#92400E") : Color(hex: "#FCD34D"))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8.5)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(NotchVaultTheme.amber.opacity(isLight ? 0.10 : 0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(NotchVaultTheme.amber.opacity(isLight ? 0.34 : 0.36), lineWidth: 0.75)
                )

                if let decoded {
                    // Metadata claims row (exp, iat, sub)
                    if decoded.expirationDate != nil || decoded.issuedAtDate != nil || (decoded.subject.map { !$0.isEmpty } ?? false) {
                        HStack(spacing: 8) {
                            if let exp = decoded.expirationDate {
                                metaBadge(
                                    "exp: \(exp.formatted(date: .abbreviated, time: .shortened))",
                                    icon: "calendar.badge.clock",
                                    tint: decoded.isExpired ? NotchVaultTheme.coral : .secondary
                                )
                            }
                            if let iat = decoded.issuedAtDate {
                                metaBadge(
                                    "iat: \(iat.formatted(date: .abbreviated, time: .shortened))",
                                    icon: "clock",
                                    tint: .secondary
                                )
                            }
                            if let sub = decoded.subject, !sub.isEmpty {
                                metaBadge("sub: \(sub)", icon: "person.text.rectangle", tint: .secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    // Header JSON
                    jwtSectionBox(
                        title: "HEADER",
                        json: decoded.headerJSON,
                        maxHeight: 120,
                        copyHelp: "Copy Header JSON",
                        copyLabel: "Copy JWT header",
                        copyAction: {
                            store.copyToClipboard(decoded.headerJSON, label: "Copied JWT header")
                        }
                    )

                    // Payload JSON
                    jwtSectionBox(
                        title: "PAYLOAD",
                        json: decoded.payloadJSON,
                        maxHeight: 200,
                        copyHelp: "Copy Payload JSON",
                        copyLabel: "Copy JWT payload",
                        copyAction: {
                            store.copyToClipboard(decoded.payloadJSON, label: "Copied JWT payload")
                        }
                    )
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Unable to decode JWT. Expected three dot-separated Base64URL segments.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(NotchVaultTheme.coral)

                        ScrollView {
                            Text(rawToken)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(maxHeight: 110)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(cardBorder, lineWidth: 0.6)
                        )
                    }
                }
            }
        }
    }

    private func jwtSectionBox(
        title: String,
        json: String,
        maxHeight: CGFloat,
        copyHelp: String,
        copyLabel: String,
        copyAction: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
                Spacer()
                Button(action: copyAction) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(copyHelp)
                .accessibilityLabel(copyLabel)
                .accessibilityHint("Copies the decoded JSON section to the clipboard.")
            }

            ScrollView([.vertical, .horizontal]) {
                SyntaxCodeView(
                    text: json,
                    kind: .json,
                    showLineNumbers: false,
                    wrapLines: true,
                    fontSize: 12
                )
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: maxHeight)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.32))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.6)
            )
        }
    }

    // 12. Base64
    private var base64PreviewCard: some View {
        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let inspection = inspectBase64(trimmed)

        return cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    metaBadge("BASE64", icon: "lock.doc", tint: item.kind.badgeColor)
                    if let msg = validationMessage {
                        metaBadge(
                            msg,
                            icon: msg.hasPrefix("Valid") ? "checkmark.circle.fill" : "xmark.circle.fill",
                            tint: msg.hasPrefix("Valid") ? NotchVaultTheme.mint : NotchVaultTheme.coral
                        )
                    } else if inspection.canDisplayDecoded {
                        metaBadge(
                            inspection.isStrict ? "Valid Base64" : "Decoded UTF-8",
                            icon: "checkmark.circle.fill",
                            tint: NotchVaultTheme.mint
                        )
                    } else {
                        metaBadge("Invalid Base64", icon: "xmark.circle.fill", tint: NotchVaultTheme.coral)
                    }
                    Spacer()
                    Text("\(trimmed.count) chars")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                if let decoded = inspection.decoded, inspection.canDisplayDecoded {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("DECODED UTF-8")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .tracking(0.6)
                            Spacer()
                            Button {
                                store.copyToClipboard(decoded, label: "Copied decoded Base64")
                            } label: {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Copy decoded text")
                            .accessibilityLabel("Copy decoded Base64 text")
                            .accessibilityHint("Copies the decoded UTF-8 text to the clipboard.")
                        }

                        ScrollView {
                            Text(decoded)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                                .lineSpacing(2.5)
                        }
                        .frame(maxHeight: 210)
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.32))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(cardBorder, lineWidth: 0.6)
                        )
                    }

                    HStack(spacing: 8) {
                        metaBadge("\(decoded.utf8.count) decoded bytes", icon: "doc.text", tint: .secondary)
                        if !inspection.isStrict {
                            if trimmed.contains(where: { $0.isWhitespace }) {
                                metaBadge("Contains whitespace", icon: "info.circle", tint: NotchVaultTheme.amber)
                            } else if trimmed.count < 16 {
                                metaBadge("Short (<16 chars)", icon: "info.circle", tint: .secondary)
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(NotchVaultTheme.coral)
                            Text(inspection.errorSummary)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(NotchVaultTheme.coral)
                        }

                        ScrollView {
                            Text(trimmed)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(maxHeight: 110)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(cardBorder, lineWidth: 0.6)
                        )
                    }
                }
            }
        }
    }

    private struct Base64Inspection {
        let isStrict: Bool
        let decoded: String?
        let canDisplayDecoded: Bool
        let validationText: String
        let errorSummary: String
    }

    private func inspectBase64(_ trimmed: String) -> Base64Inspection {
        let isStrict = ClipboardIntelligence.isBase64(trimmed)
        let decoded = ClipboardIntelligence.decodeBase64(trimmed)
        let hasAllowedAlphabet = !trimmed.isEmpty && trimmed.range(of: "^[A-Za-z0-9+/=\\s]+$", options: .regularExpression) != nil
        let stripped = trimmed.filter { !$0.isWhitespace }
        let hasValidPadding = !stripped.isEmpty
            && stripped.count % 4 == 0
            && stripped.range(of: "^[A-Za-z0-9+/]+={0,2}$", options: .regularExpression) != nil
        let isPrintable = decoded?.unicodeScalars.allSatisfy {
            ($0.value >= 32 && $0.value != 0x7F) || $0 == "\n" || $0 == "\t" || $0 == "\r"
        } ?? false

        if isStrict, let decoded {
            return Base64Inspection(
                isStrict: true,
                decoded: decoded,
                canDisplayDecoded: true,
                validationText: "Valid Base64",
                errorSummary: ""
            )
        }
        if trimmed.isEmpty {
            return Base64Inspection(
                isStrict: false,
                decoded: nil,
                canDisplayDecoded: false,
                validationText: "Invalid: Empty input",
                errorSummary: "Content is empty — nothing to decode."
            )
        }
        if !hasAllowedAlphabet || !hasValidPadding {
            return Base64Inspection(
                isStrict: false,
                decoded: decoded,
                canDisplayDecoded: false,
                validationText: "Invalid: Non-Base64 chars or padding",
                errorSummary: "Not valid Base64 — contains unexpected characters or invalid length/padding."
            )
        }
        guard let decoded else {
            return Base64Inspection(
                isStrict: false,
                decoded: nil,
                canDisplayDecoded: false,
                validationText: "Invalid: Not valid UTF-8 Base64",
                errorSummary: "Unable to decode Base64 payload as valid UTF-8 text."
            )
        }
        if !isPrintable {
            return Base64Inspection(
                isStrict: false,
                decoded: decoded,
                canDisplayDecoded: false,
                validationText: "Invalid: Non-printable bytes",
                errorSummary: "Decoded payload contains non-printable control bytes rather than readable text."
            )
        }
        if trimmed.contains(where: { $0.isWhitespace }) {
            return Base64Inspection(
                isStrict: false,
                decoded: decoded,
                canDisplayDecoded: true,
                validationText: "Valid Base64 (contains whitespace)",
                errorSummary: ""
            )
        }
        return Base64Inspection(
            isStrict: false,
            decoded: decoded,
            canDisplayDecoded: true,
            validationText: "Valid Base64 (short, <16 chars)",
            errorSummary: ""
        )
    }

    // 13. UUID
    private var uuidPreviewCard: some View {
        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let isValid = ClipboardIntelligence.isUUID(trimmed)
        let parsed = UUID(uuidString: trimmed)
        let caseLabel: String = {
            if trimmed == trimmed.lowercased() { return "Lowercase" }
            if trimmed == trimmed.uppercased() { return "Uppercase" }
            return "Mixed Case"
        }()

        return cardContainer {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    metaBadge(
                        isValid ? "Valid UUID" : "Invalid UUID",
                        icon: isValid ? "checkmark.circle.fill" : "xmark.circle.fill",
                        tint: isValid ? NotchVaultTheme.mint : NotchVaultTheme.coral
                    )
                    if let parsed {
                        metaBadge(
                            uuidVersionLabel(for: parsed),
                            icon: "number.square",
                            tint: item.kind.badgeColor
                        )
                        metaBadge(caseLabel, icon: "textformat", tint: .secondary)
                    }
                    if let msg = validationMessage {
                        metaBadge(
                            msg,
                            icon: msg.hasPrefix("Valid") ? "checkmark.seal.fill" : "exclamationmark.circle.fill",
                            tint: msg.hasPrefix("Valid") ? NotchVaultTheme.mint : NotchVaultTheme.coral
                        )
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    Text(trimmed)
                        .font(.system(size: 14.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button {
                        store.copyToClipboard(trimmed, label: "Copied UUID")
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy UUID")
                    .accessibilityLabel("Copy UUID")
                    .accessibilityHint("Copies the UUID to the clipboard.")
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(cardBorder, lineWidth: 0.6)
                )

                if !isValid {
                    Text("Expected canonical UUID format: 8-4-4-4-12 hexadecimal digits.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func uuidVersionLabel(for uuid: UUID) -> String {
        let canonical = uuid.uuidString
        if canonical == "00000000-0000-0000-0000-000000000000" {
            return "Nil UUID"
        }
        let parts = canonical.split(separator: "-")
        guard parts.count == 5, let versionChar = parts[2].first else {
            return "Unknown"
        }
        return "v\(versionChar)"
    }

    // 14. Unix Timestamp
    private var timestampPreviewCard: some View {
        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let info = ClipboardIntelligence.timestampDate(trimmed).flatMap {
            $0.date.timeIntervalSince1970.isFinite ? $0 : nil
        }

        return cardContainer {
            if let info {
                let snapshot = timestampSnapshot(for: info.date)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        metaBadge(
                            info.isMilliseconds ? "Milliseconds" : "Seconds",
                            icon: "clock.fill",
                            tint: item.kind.badgeColor
                        )
                        metaBadge(snapshot.tzIdentifier, icon: "globe", tint: .secondary)
                        metaBadge(snapshot.relative, icon: "clock.arrow.circlepath", tint: .secondary)
                        Spacer(minLength: 0)
                    }

                    VStack(spacing: 8) {
                        timestampValueRow(
                            label: "Local",
                            value: "\(snapshot.local) (\(snapshot.tzIdentifier))",
                            monospaced: false,
                            copyHelp: "Copy local date",
                            copyLabel: "Copy local date"
                        ) {
                            store.copyToClipboard("\(snapshot.local) (\(snapshot.tzIdentifier))", label: "Copied readable date")
                        }
                        Divider().opacity(0.5)
                        timestampValueRow(
                            label: "UTC ISO",
                            value: snapshot.isoUTC,
                            monospaced: true,
                            copyHelp: "Copy ISO 8601 timestamp",
                            copyLabel: "Copy ISO 8601 timestamp"
                        ) {
                            store.copyToClipboard(snapshot.isoUTC, label: "Copied ISO 8601 timestamp")
                        }
                        Divider().opacity(0.5)
                        timestampValueRow(
                            label: "Unix",
                            value: trimmed,
                            monospaced: true,
                            copyHelp: "Copy Unix timestamp",
                            copyLabel: "Copy Unix timestamp"
                        ) {
                            store.copyToClipboard(trimmed, label: "Copied Unix timestamp")
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(cardBorder, lineWidth: 0.6)
                    )
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    metaBadge("Invalid Timestamp", icon: "xmark.circle.fill", tint: NotchVaultTheme.coral)
                    Text("Unable to parse a numeric Unix timestamp in seconds or milliseconds.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(NotchVaultTheme.coral)
                    Text(trimmed)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isLight ? Color.black.opacity(0.035) : Color.black.opacity(0.28))
                        )
                }
            }
        }
    }

    private func timestampValueRow(
        label: String,
        value: String,
        monospaced: Bool,
        copyHelp: String,
        copyLabel: String,
        onCopy: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .leading)
            Text(value)
                .font(.system(size: 12.5, design: monospaced ? .monospaced : .default))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .lineLimit(2)
            Spacer(minLength: 4)
            Button(action: onCopy) {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(copyHelp)
            .accessibilityLabel(copyLabel)
            .accessibilityHint("Copies this formatted timestamp to the clipboard.")
        }
    }

    private func timestampSnapshot(for date: Date) -> (local: String, tzIdentifier: String, isoUTC: String, relative: String) {
        let tz = TimeZone.current
        let localFormatter = DateFormatter()
        localFormatter.dateStyle = .long
        localFormatter.timeStyle = .medium
        localFormatter.timeZone = tz

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime]
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)

        let relativeFormatter = RelativeDateTimeFormatter()
        relativeFormatter.unitsStyle = .full

        return (
            local: localFormatter.string(from: date),
            tzIdentifier: tz.identifier,
            isoUTC: isoFormatter.string(from: date),
            relative: relativeFormatter.localizedString(for: date, relativeTo: Date())
        )
    }

    // MARK: - Type-Specific Quick Actions Bar (Non-Vault Items; Vault Actions Live in Toolbar Above)
    @ViewBuilder
    private var primaryQuickActions: some View {
        switch item.kind {
            case .url:
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        quickActionButton("Open in Browser", icon: "globe") {
                            if let url = URL(string: item.content.trimmingCharacters(in: .whitespacesAndNewlines)) {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        quickActionButton("Clean URL", icon: "sparkles") {
                            if let clean = ClipboardIntelligence.stripURLTracking(item.content) {
                                store.copyToClipboard(clean, label: "Copied clean URL")
                            }
                        }
                        quickActionButton("Copy Markdown", icon: "doc.plaintext") {
                            if let md = ClipboardIntelligence.markdownLink(item.content) {
                                store.copyToClipboard(md, label: "Copied Markdown link")
                            }
                        }
                    }
                    HStack(spacing: 10) {
                        quickActionButton("Copy Domain", icon: "network") {
                            if let domain = ClipboardIntelligence.urlDomain(item.content) {
                                store.copyToClipboard(domain, label: "Copied domain")
                            } else {
                                store.showToast("No domain found")
                            }
                        }
                        quickActionButton("Strip Query", icon: "scissors") {
                            if let stripped = ClipboardIntelligence.stripURLQuery(item.content) {
                                store.copyToClipboard(stripped, label: "Copied URL without query")
                            } else {
                                store.showToast("Could not strip query")
                            }
                        }
                        quickActionButton("QR Code", icon: "qrcode") {
                            showQRPopover.toggle()
                        }
                        .popover(isPresented: $showQRPopover, arrowEdge: .bottom) {
                            VStack(spacing: 10) {
                                if let qr = ClipMediaHelpers.generateQRCode(from: item.content) {
                                    Image(nsImage: qr)
                                        .interpolation(.none)
                                        .resizable()
                                        .frame(width: 190, height: 190)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .accessibilityLabel("QR code for \(ClipboardIntelligence.urlDomain(item.content) ?? "URL")")
                                }
                                Text(ClipboardIntelligence.urlDomain(item.content) ?? "QR Code")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(14)
                        }
                    }
                }

            case .jwt:
                let rawToken = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
                let decoded = ClipboardIntelligence.decodeJWT(rawToken)
                HStack(spacing: 10) {
                    quickActionButton("Copy Header", icon: "doc.text") {
                        if let header = decoded?.headerJSON {
                            store.copyToClipboard(header, label: "Copied JWT header")
                        } else {
                            store.showToast("Invalid JWT — cannot copy header")
                        }
                    }
                    .disabled(decoded == nil)
                    .opacity(decoded == nil ? 0.5 : 1)

                    quickActionButton("Copy Payload", icon: "curlybraces") {
                        if let payload = decoded?.payloadJSON {
                            store.copyToClipboard(payload, label: "Copied JWT payload")
                        } else {
                            store.showToast("Invalid JWT — cannot copy payload")
                        }
                    }
                    .disabled(decoded == nil)
                    .opacity(decoded == nil ? 0.5 : 1)

                    quickActionButton("Copy Raw", icon: "doc.on.doc") {
                        store.copyToClipboard(rawToken, label: "Copied raw JWT")
                    }
                    changeTypeMenuButton
                }

            case .base64:
                let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
                HStack(spacing: 10) {
                    quickActionButton("Decode Base64", icon: "lock.open") {
                        let inspection = inspectBase64(trimmed)
                        if let decoded = inspection.decoded, inspection.canDisplayDecoded {
                            store.copyToClipboard(decoded, label: "Copied decoded Base64")
                        } else {
                            validationMessage = inspection.validationText
                            store.showToast("Invalid Base64")
                        }
                    }
                    quickActionButton("Encode Base64", icon: "lock") {
                        let encoded = ClipboardIntelligence.encodeBase64(item.content)
                        store.copyToClipboard(encoded, label: "Copied Base64 encoded")
                    }
                    quickActionButton("Validate", icon: "checkmark.shield") {
                        let inspection = inspectBase64(trimmed)
                        validationMessage = inspection.validationText
                        store.showToast(inspection.validationText)
                    }
                    changeTypeMenuButton
                }

            case .uuid:
                let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        quickActionButton("Validate UUID", icon: "checkmark.shield") {
                            let valid = ClipboardIntelligence.isUUID(trimmed)
                            let msg = valid ? "Valid UUID" : "Invalid UUID"
                            validationMessage = msg
                            store.showToast(msg)
                        }
                        quickActionButton("Generate New UUID", icon: "plus.square.on.square") {
                            let newUUID = ClipboardIntelligence.generateUUID()
                            store.copyToClipboard(newUUID, label: "Copied new UUID")
                        }
                    }
                    HStack(spacing: 10) {
                        quickActionButton("Uppercase", icon: "textformat.size.larger") {
                            store.copyToClipboard(trimmed.uppercased(), label: "Copied uppercase UUID")
                        }
                        quickActionButton("Lowercase", icon: "textformat.size.smaller") {
                            store.copyToClipboard(trimmed.lowercased(), label: "Copied lowercase UUID")
                        }
                        changeTypeMenuButton
                    }
                }

            case .timestamp:
                let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
                let info = ClipboardIntelligence.timestampDate(trimmed).flatMap {
                    $0.date.timeIntervalSince1970.isFinite ? $0 : nil
                }
                HStack(spacing: 10) {
                    quickActionButton("Copy Readable", icon: "calendar.badge.clock") {
                        if let info {
                            let snapshot = timestampSnapshot(for: info.date)
                            store.copyToClipboard("\(snapshot.local) (\(snapshot.tzIdentifier))", label: "Copied readable date")
                        } else {
                            store.showToast("Invalid timestamp")
                        }
                    }
                    .disabled(info == nil)
                    .opacity(info == nil ? 0.5 : 1)

                    quickActionButton("Copy ISO 8601", icon: "clock") {
                        if let info {
                            let snapshot = timestampSnapshot(for: info.date)
                            store.copyToClipboard(snapshot.isoUTC, label: "Copied ISO 8601 timestamp")
                        } else {
                            store.showToast("Invalid timestamp")
                        }
                    }
                    .disabled(info == nil)
                    .opacity(info == nil ? 0.5 : 1)

                    quickActionButton("Copy Unix", icon: "number") {
                        store.copyToClipboard(trimmed, label: "Copied Unix timestamp")
                    }
                    changeTypeMenuButton
                }

            case .json:
                HStack(spacing: 10) {
                    quickActionButton("Prettify", icon: "text.alignleft") {
                        if let pretty = try? ClipboardIntelligence.formatJSON(item.content) {
                            store.copyToClipboard(pretty, label: "Copied pretty JSON")
                        }
                    }
                    quickActionButton("Minify", icon: "arrow.down.right.and.arrow.up.left") {
                        if let min = try? ClipboardIntelligence.minifyJSON(item.content) {
                            store.copyToClipboard(min, label: "Copied minified JSON")
                        }
                    }
                    quickActionButton("Validate", icon: "checkmark.shield") {
                        if let err = ClipboardIntelligence.jsonValidationError(item.content) {
                            validationMessage = "Invalid: \(err)"
                        } else {
                            validationMessage = "Valid JSON"
                            store.showToast("Valid JSON")
                        }
                    }
                    quickActionMenu("To Model", icon: "chevron.left.forwardslash.chevron.right", entries: [
                        ActionMenuEntry(title: "To Swift Codable", systemImage: "swift") {
                            if let code = ClipboardIntelligence.jsonToSwiftStruct(item.content) {
                                modelSheetPayload = GeneratedModelPayload(title: "Swift Model", code: code)
                            } else {
                                store.showToast("Could not generate Swift model from this JSON")
                            }
                        },
                        ActionMenuEntry(title: "To TypeScript Interface", systemImage: "curlybraces") {
                            if let code = ClipboardIntelligence.jsonToTypeScript(item.content) {
                                modelSheetPayload = GeneratedModelPayload(title: "TypeScript Interface", code: code)
                            } else {
                                store.showToast("Could not generate TypeScript interface from this JSON")
                            }
                        }
                    ])
                }

            case .shell:
                HStack(spacing: 10) {
                    quickActionButton("Run in Terminal", icon: "terminal") {
                        ClipMediaHelpers.runInTerminal(item.content)
                        store.showToast("Opened in Terminal")
                    }
                    quickActionButton(item.isPinned ? "Unpin Snippet" : "Save Snippet", icon: item.isPinned ? "bookmark.fill" : "bookmark") {
                        store.togglePin(item)
                    }
                    quickActionButton("Save as .sh…", icon: "square.and.arrow.down") {
                        if ClipMediaHelpers.saveTextAsFile(item.content, suggestedName: "command", ext: "sh") {
                            store.showToast("Saved shell script")
                        }
                    }
                    changeTypeMenuButton
                }

            case .code, .sql, .html, .css, .xml:
                HStack(spacing: 10) {
                    quickActionButton("Format Code", icon: "wand.and.stars") {
                        let formatted = item.kind == .sql
                            ? ClipboardIntelligence.formatSQL(item.content)
                            : ClipboardIntelligence.formatCodeBasic(item.content)
                        store.copyToClipboard(formatted, label: "Copied formatted code")
                    }
                    quickActionButton("Save as File…", icon: "square.and.arrow.down") {
                        let ext = item.language ?? item.kind.shortLabel.lowercased()
                        if ClipMediaHelpers.saveTextAsFile(item.content, suggestedName: "snippet", ext: ext) {
                            store.showToast("Saved snippet file")
                        }
                    }
                    quickActionButton("Compare Diff", icon: "rectangle.split.2x1") {
                        showDiffSheet = true
                    }
                    .disabled(previousItem == nil)
                    changeTypeMenuButton
                }

            case .image:
                HStack(spacing: 10) {
                    quickActionButton("Quick Look", icon: "eye") {
                        if let img = store.loadImage(for: item) {
                            ClipMediaHelpers.quickLook(image: img)
                        }
                    }
                    quickActionButton(isExtractingOCR ? "Scanning…" : "Extract Text", icon: "text.viewfinder") {
                        runOCR()
                    }
                    .disabled(isExtractingOCR)
                    quickActionButton("Save Image", icon: "square.and.arrow.down") {
                        saveImage()
                    }
                }

            case .fileReference:
                let paths = item.filePaths ?? []
                let urls = paths.map { URL(fileURLWithPath: $0) }
                if isPDFItem, let p = paths.first {
                    HStack(spacing: 10) {
                        quickActionButton("Quick Look", icon: "eye") { ClipMediaHelpers.quickLook(paths: [p]) }
                        quickActionButton("Open in App", icon: "arrow.up.forward.app") { NSWorkspace.shared.open(URL(fileURLWithPath: p)) }
                        quickActionButton("Reveal in Finder", icon: "folder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p)]) }
                        quickActionButton("Extract Text", icon: "doc.text") {
                            if let txt = ClipMediaHelpers.extractPDFText(path: p) {
                                store.copyToClipboard(txt, label: "Copied PDF text")
                            } else {
                                store.showToast("No extractable text in PDF")
                            }
                        }
                    }
                } else {
                    HStack(spacing: 10) {
                        quickActionButton("Quick Look", icon: "eye") { ClipMediaHelpers.quickLook(paths: paths) }
                        quickActionButton("Reveal in Finder", icon: "folder") { NSWorkspace.shared.activateFileViewerSelecting(urls) }
                        quickActionButton("Copy Path", icon: "link") { store.copyToClipboard(paths.joined(separator: "\n"), label: "Copied path(s)") }
                        quickActionButton("Zip Archive", icon: "archivebox") {
                            if ClipMediaHelpers.zipFiles(paths: paths) != nil {
                                store.showToast("Created zip archive")
                            }
                        }
                    }
                }

            case .hexColor:
                if let c = ClipboardIntelligence.parseColor(item.content) {
                    HStack(spacing: 10) {
                        quickActionButton("Copy RGB", icon: "circle.hexagongrid") { store.copyToClipboard(c.rgbString, label: "Copied RGB") }
                        quickActionButton("Copy HSL", icon: "dial.medium") { store.copyToClipboard(c.hslString, label: "Copied HSL") }
                        quickActionButton("Copy SwiftUI", icon: "swift") { store.copyToClipboard(c.swiftUIString, label: "Copied SwiftUI Color") }
                        quickActionButton("Copy CSS", icon: "chevron.left.forwardslash.chevron.right") { store.copyToClipboard(c.cssString, label: "Copied CSS variable") }
                    }
                }

            default:
                HStack(spacing: 10) {
                    quickActionButton("Plain Text", icon: "doc.plaintext") {
                        store.copyToClipboard(item.content.trimmingCharacters(in: .whitespacesAndNewlines), label: "Copied plain text")
                    }
                    quickActionMenu("Change Case", icon: "textformat.size", entries: TextCaseMode.allCases.map { mode in
                        ActionMenuEntry(title: mode.rawValue, systemImage: nil) {
                            let transformed = ClipboardIntelligence.transformCase(item.content, to: mode)
                            store.updateItemContent(item, content: transformed, label: "Converted to \(mode.rawValue)")
                        }
                    })
                    quickActionButton("Save as File…", icon: "square.and.arrow.down") {
                        if ClipMediaHelpers.saveTextAsFile(item.content, suggestedName: "note", ext: "txt") {
                            store.showToast("Saved text file")
                        }
                    }
                    changeTypeMenuButton
                }
        }
    }

    // MARK: - Visual Encryption Pipeline Card (Shown Only for Vault Secrets — Zero AI)
    private var vaultEncryptionCard: some View {
        let maskedSample = item.maskedPreview ?? "ghp••••••••••••"
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.mint)
                Text("How Encryption Works")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(NotchVaultTheme.mint)
                        .frame(width: 6, height: 6)
                    Text("This Mac Only")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(isLight ? Color(hex: "#047857") : Color(hex: "#6EE7B7"))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(NotchVaultTheme.mint.opacity(isLight ? 0.12 : 0.18), in: Capsule())
            }

            // 4-step horizontal visual flow matching SecretVault.swift
            HStack(spacing: 6) {
                encryptionStepTile(
                    step: "1",
                    title: "Detect & Mask",
                    detail: String(maskedSample.prefix(9)),
                    icon: "viewfinder",
                    color: NotchVaultTheme.blue
                )
                encryptionArrow
                encryptionStepTile(
                    step: "2",
                    title: "Keychain Key",
                    detail: "256-bit Symmetric",
                    icon: "key.fill",
                    color: NotchVaultTheme.indigo
                )
                encryptionArrow
                encryptionStepTile(
                    step: "3",
                    title: "AES-256-GCM",
                    detail: "Nonce + Cipher + Tag",
                    icon: "lock.fill",
                    color: NotchVaultTheme.mint
                )
                encryptionArrow
                encryptionStepTile(
                    step: "4",
                    title: "Local Vault",
                    detail: "Base64 · Offline Only",
                    icon: "internaldrive.fill",
                    color: Color(hex: "#64748B")
                )
            }

            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(NotchVaultTheme.mint)
                Text("Zero plaintext written to disk · Keychain stays locked when your Mac sleeps · Reveals require Touch ID or password.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isLight ? NotchVaultTheme.mint.opacity(0.05) : NotchVaultTheme.mint.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(NotchVaultTheme.mint.opacity(isLight ? 0.28 : 0.26), lineWidth: 1.0)
        )
    }

    private func encryptionStepTile(step: String, title: String, detail: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(color.opacity(isLight ? 0.13 : 0.22))
                        .frame(width: 26, height: 26)
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(color)
                }
                Spacer()
                Text(step)
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(detail)
                    .font(.system(size: 10, design: step == "1" ? .monospaced : .default))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(cardBorder, lineWidth: 0.7)
        )
    }

    private var encryptionArrow: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(NotchVaultTheme.mint.opacity(0.7))
    }

    private var changeTypeMenuButton: some View {
        quickActionMenu("Change Type", icon: "gearshape", entries: ContentKind.allCases.map { kind in
            ActionMenuEntry(title: kind.rawValue, systemImage: kind.systemImage, isChecked: item.kind == kind) {
                store.updateItemKind(item, to: kind)
            }
        })
    }

    private func quickActionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            quickActionLabel(title, icon: icon)
        }
        .buttonStyle(.plain)
    }

    private func quickActionMenu(_ title: String, icon: String, entries: [ActionMenuEntry]) -> some View {
        NativeActionMenuButton(
            title: title,
            icon: icon,
            cardBackground: cardBackground,
            cardBorder: cardBorder,
            isLight: isLight,
            entries: entries
        )
    }

    private func quickActionLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity)
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(cardBorder, lineWidth: 0.7)
        )
        .shadow(color: Color.black.opacity(isLight ? 0.03 : 0.16), radius: 2, y: 1)
    }

    // MARK: - Pastel-Bordered Apple Intelligence Card (Exact Mockup Style!)
    private var appleIntelligenceCard: some View {
        let actions = AppleIntelligenceAction.actions(for: item)
        let isRunningCurrentItem = (runningAIItemID == item.id && runningAIAction != nil)
        let currentInsight = (!isRunningCurrentItem && aiInsightItemID == item.id) ? aiInsight : nil

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: item.isVaultSecret ? "lock.shield.fill" : "apple.intelligence")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(item.isVaultSecret ? AnyShapeStyle(NotchVaultTheme.mint) : AnyShapeStyle(aiGradient))
                Text("Apple Intelligence")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Spacer()
                if isRunningCurrentItem {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(NotchVaultTheme.violet)
                        Text("Thinking…")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(NotchVaultTheme.violet)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(NotchVaultTheme.violet.opacity(isLight ? 0.10 : 0.18))
                    )
                    .transition(.opacity)
                } else if item.isVaultSecret {
                    Text("Disabled · Zero AI processing")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if item.isVaultSecret {
                Text("Encrypted Vault items are never sent to Apple Intelligence or any classifier.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(actions) { action in
                            let isThisRunning = isRunningCurrentItem && runningAIAction == action
                            Button {
                                runAI(action)
                            } label: {
                                HStack(spacing: 5) {
                                    if isThisRunning {
                                        ProgressView()
                                            .controlSize(.mini)
                                            .tint(NotchVaultTheme.violet)
                                    } else {
                                        Image(systemName: action.systemImage)
                                            .font(.system(size: 11.5))
                                    }
                                    Text(action == .polishIndianEnglish ? "Polish (\(store.settings.textPolishLanguage.resolved().shortCode))" : action.rawValue)
                                        .font(.system(size: 12, weight: .medium))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(isThisRunning ? NotchVaultTheme.violet : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6.5)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(isThisRunning ? NotchVaultTheme.violet.opacity(isLight ? 0.11 : 0.20) : cardBackground)
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(
                                            isThisRunning
                                                ? AnyShapeStyle(aiGradient.opacity(0.8))
                                                : AnyShapeStyle(cardBorder),
                                            lineWidth: isThisRunning ? 1.1 : 0.7
                                        )
                                )
                                .opacity(isRunningCurrentItem && !isThisRunning ? 0.55 : 1.0)
                            }
                            .buttonStyle(.plain)
                            .disabled(isRunningCurrentItem)
                        }
                    }
                    .padding(.vertical, 1)
                }

                // Inline "Ask AI" prompt bar grounded on the current clip
                askAIInputBar(isRunningCurrentItem: isRunningCurrentItem)

                if isRunningCurrentItem, let activeAction = runningAIAction {
                    AppleIntelligenceLoadingCard(
                        actionTitle: activeAction.rawValue,
                        cardBackground: cardBackground,
                        isLight: isLight,
                        reduceMotion: reduceMotion || store.settings.reduceMotionOverride
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                } else if let insight = currentInsight {
                    let suggestedCollection: ClipboardCollection? = {
                        guard insight.action == .classify, let colName = insight.suggestedCollectionName else { return nil }
                        return store.collections.first(where: { $0.name.caseInsensitiveCompare(colName) == .orderedSame })
                    }()
                    AppleIntelligenceResponseCard(
                        insight: insight,
                        item: item,
                        suggestedCollection: suggestedCollection,
                        cardBackground: cardBackground,
                        cardBorder: cardBorder,
                        isLight: isLight,
                        onCopy: { cleanText in
                            store.copyToClipboard(cleanText, label: "Copied AI output")
                        },
                        onApplyTitle: { cleanText in
                            store.updateSnippet(item, title: cleanText, content: item.content)
                        },
                        onMoveToCollection: { col in
                            store.assignItem(item, to: col.id)
                        },
                        onApplyContent: { cleanText in
                            let isSwiftModel = (insight.action == .generateModel)
                            let isTSModel = isSwiftModel && cleanText.contains("export interface ")
                            store.updateItemContent(
                                item,
                                content: cleanText,
                                label: "Applied \(insight.action.rawValue)",
                                suggestedKind: isSwiftModel ? .code : nil,
                                suggestedLanguage: isSwiftModel ? (isTSModel ? "typescript" : "swift") : nil,
                                recordOriginalForPolish: insight.action == .polishIndianEnglish
                            )
                            validationMessage = nil
                            withAnimation(reduceMotion ? nil : NotchVaultMotion.crisp) {
                                aiInsight = nil
                            }
                        },
                        onDismiss: {
                            withAnimation(reduceMotion ? nil : NotchVaultMotion.crisp) {
                                aiInsight = nil
                            }
                        }
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isLight ? Color.white.opacity(0.72) : Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    item.isVaultSecret
                        ? AnyShapeStyle(cardBorder)
                        : AnyShapeStyle(aiGradient.opacity(isLight ? 0.55 : 0.48)),
                    lineWidth: item.isVaultSecret ? 0.7 : 1.15
                )
        )
        .animation(reduceMotion ? nil : NotchVaultMotion.crisp, value: aiInsight)
        .animation(reduceMotion ? nil : NotchVaultMotion.crisp, value: runningAIAction)
    }

    // MARK: - Bottom Metadata & Privacy Strip
    private var footerMetaStrip: some View {
        let sizeText: String = {
            if item.kind == .image, let file = item.imageFileName {
                return ClipboardIntelligence.humanByteSize(ClipMediaHelpers.fileSize(at: store.storage.imageURL(for: file).path))
            }
            if item.kind == .fileReference, let paths = item.filePaths {
                let bytes = paths.reduce(Int64(0)) { $0 + ClipMediaHelpers.fileSize(at: $1) }
                return ClipboardIntelligence.humanByteSize(bytes)
            }
            if item.isVaultSecret { return "Encrypted" }
            return "\(item.characterCount) chars"
        }()

        return HStack(spacing: 8) {
            Text("Size: \(sizeText)")
            Text("·")
            Text("Added: \(item.timestamp.formatted(date: .abbreviated, time: .shortened))")
            Text("·")
            Text(item.isVaultSecret ? "Privacy: AES-256-GCM (Keychain)" : "Privacy: On-Device")
            Spacer()
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.top, 2)
    }

    // MARK: - Helpers
    private func cardContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(isLight ? 0.035 : 0.22), radius: 6, y: 2)
    }

    private func metaBadge(_ label: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .semibold))
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(tint == .secondary ? Color.secondary : tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(tint == .secondary ? Color.primary.opacity(0.06) : tint.opacity(0.13))
        )
    }

    private func tagIcon(for tag: String) -> String {
        let lower = tag.lowercased()
        if lower.contains("link") || lower.contains("url") { return "link" }
        if lower.contains("api") || lower.contains("web") { return "globe" }
        if lower.contains("swift") || lower.contains("python") || lower.contains("script") { return "chevron.left.forwardslash.chevron.right" }
        if lower.contains("key") || lower.contains("token") || lower.contains("password") { return "key.fill" }
        if lower.contains("encrypt") { return "lock.fill" }
        if lower.contains("pdf") || lower.contains("doc") { return "doc.text" }
        if lower.contains("image") || lower.contains("screen") { return "photo" }
        if lower.contains("mobile") { return "iphone" }
        if lower.contains("handoff") { return "laptopcomputer.and.iphone" }
        return "tag.fill"
    }

    private func loadPDFIfNeeded() {
        guard isPDFItem, let p = item.filePaths?.first else { return }
        if let info = ClipMediaHelpers.pdfInfo(for: p) {
            pdfThumb = info.thumbnail
            pdfSummary = info.summary
        }
    }

    private func saveImage() {
        guard let img = store.loadImage(for: item) else { return }
        if ClipMediaHelpers.saveImage(img, suggestedName: "notchvault-image") {
            store.showToast("Saved image")
        }
    }

    private func runOCR() {
        guard let img = store.loadImage(for: item) else { return }
        isExtractingOCR = true
        Task {
            let text = await ClipMediaHelpers.extractText(from: img)
            await MainActor.run {
                isExtractingOCR = false
                if let text {
                    ocrText = text
                    store.copyToClipboard(text, label: "Extracted & copied OCR text")
                } else {
                    store.showToast("No readable text found in image")
                }
            }
        }
    }

    private func askAIInputBar(isRunningCurrentItem: Bool) -> some View {
        let trimmed = askAIQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        let canSend = !trimmed.isEmpty && !isRunningCurrentItem
        let isThisRunning = isRunningCurrentItem && runningAIAction == .askAI

        return HStack(spacing: 8) {
            Image(systemName: "bubble.left.and.text.bubble.right")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(askAIFocused || !trimmed.isEmpty ? NotchVaultTheme.violet : .secondary)

            TextField("Ask AI anything about this clip…", text: $askAIQuestion)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(.primary)
                .focused($askAIFocused)
                .disabled(isRunningCurrentItem)
                .onSubmit {
                    guard canSend else { return }
                    submitAskAI()
                }

            if !askAIQuestion.isEmpty && !isRunningCurrentItem {
                Button {
                    askAIQuestion = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear question")
            }

            Button {
                submitAskAI()
            } label: {
                Group {
                    if isThisRunning {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(canSend ? Color.white : Color.secondary.opacity(0.6))
                    }
                }
                .frame(width: 24, height: 24)
                .background(
                    Circle()
                        .fill(
                            canSend || isThisRunning
                                ? AnyShapeStyle(aiGradient)
                                : AnyShapeStyle(Color.primary.opacity(isLight ? 0.07 : 0.10))
                        )
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .help("Ask Apple Intelligence about this clip (Return)")
            .accessibilityLabel("Send question to Apple Intelligence")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    askAIFocused
                        ? AnyShapeStyle(aiGradient.opacity(0.75))
                        : AnyShapeStyle(cardBorder),
                    lineWidth: askAIFocused ? 1.15 : 0.75
                )
        )
    }

    private func submitAskAI() {
        let q = askAIQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        askAIQuestion = ""
        askAIFocused = false
        runAI(.askAI, question: q)
    }

    private func runAI(_ action: AppleIntelligenceAction, question: String? = nil) {
        let targetID = item.id
        let token = UUID()
        aiRequestToken = token
        aiInsightItemID = targetID
        aiInsight = nil
        runningAIItemID = targetID
        runningAIAction = action

        Task {
            var context: String? = nil
            if item.kind == .image, let img = store.loadImage(for: item) {
                if let existing = ocrText {
                    context = existing
                } else {
                    let extracted = await ClipMediaHelpers.extractText(from: img)
                    context = extracted
                    if let extracted {
                        await MainActor.run {
                            if aiRequestToken == token { ocrText = extracted }
                        }
                    }
                }
            } else if isPDFItem, let p = item.filePaths?.first {
                context = pdfSummary?.textSample ?? ClipMediaHelpers.extractPDFText(path: p)
            }
            let result = await AppleIntelligenceService.shared.run(
                action,
                for: item,
                collections: store.visibleCollections,
                enabled: store.settings.enableAppleIntelligence,
                extractedContext: context,
                customQuestion: question,
                polishLanguage: store.settings.textPolishLanguage
            )
            await MainActor.run {
                guard aiRequestToken == token else { return }
                aiInsight = result
                aiInsightItemID = targetID
                runningAIItemID = nil
                runningAIAction = nil
            }
        }
    }
}

private struct AppleIntelligenceLoadingCard: View {
    let actionTitle: String
    let cardBackground: Color
    let isLight: Bool
    let reduceMotion: Bool

    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                ProgressView()
                    .controlSize(.small)
                    .tint(NotchVaultTheme.violet)
                Text("Running \(actionTitle) with Apple Intelligence…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text("On-Device")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(NotchVaultTheme.violet)
            }

            VStack(alignment: .leading, spacing: 6) {
                skeletonBar(widthFraction: 0.92)
                skeletonBar(widthFraction: 0.74)
                skeletonBar(widthFraction: 0.48)
            }
            .opacity(reduceMotion ? 0.55 : (pulse ? 0.90 : 0.40))
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 0.85).repeatForever(autoreverses: true),
                value: pulse
            )
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground.opacity(0.85), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(NotchVaultTheme.violet.opacity(isLight ? 0.18 : 0.28), lineWidth: 0.7)
        )
        .onAppear {
            pulse = !reduceMotion
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Running \(actionTitle) with Apple Intelligence on device")
    }

    private func skeletonBar(widthFraction: CGFloat) -> some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(NotchVaultTheme.violet.opacity(isLight ? 0.14 : 0.22))
                .frame(width: max(40, geo.size.width * widthFraction), height: 7)
        }
        .frame(height: 7)
    }
}

private enum AIResponseBlock: Identifiable {
    case prose(id: Int, text: String)
    case code(id: Int, language: String, content: String)

    var id: Int {
        switch self {
        case .prose(let id, _), .code(let id, _, _): return id
        }
    }
}

private struct AppleIntelligenceResponseCard: View {
    let insight: AppleIntelligenceInsight
    let item: ClipboardItem
    let suggestedCollection: ClipboardCollection?
    let cardBackground: Color
    let cardBorder: Color
    let isLight: Bool
    let onCopy: (String) -> Void
    let onApplyTitle: (String) -> Void
    let onMoveToCollection: (ClipboardCollection) -> Void
    let onApplyContent: (String) -> Void
    let onDismiss: () -> Void

    @State private var didCopy = false

    private var blocks: [AIResponseBlock] {
        Self.parseBlocks(insight.text)
    }

    private var singleCodeBlockContent: String? {
        let codeBlocks = blocks.compactMap { block -> String? in
            if case .code(_, _, let content) = block { return content }
            return nil
        }
        return codeBlocks.count == 1 ? codeBlocks[0] : nil
    }

    private var cleanOutput: String {
        if insight.action == .askAI, let code = singleCodeBlockContent {
            return code
        }
        return Self.stripOuterCodeFence(insight.text)
    }

    private var applyOutput: String {
        singleCodeBlockContent ?? cleanOutput
    }

    private var hasCodeBlock: Bool {
        blocks.contains {
            if case .code = $0 { return true }
            return false
        }
    }

    private var showApplyButton: Bool {
        guard !insight.isError, item.kind != .image && item.kind != .fileReference else { return false }
        if insight.action == .askAI {
            return hasCodeBlock
        }
        return insight.action.isReplaceableResult
    }

    private var codeSurface: Color {
        isLight ? Color(hex: "#F4F7FC") : Color(hex: "#0B0F17")
    }

    private var headerSurface: Color {
        isLight ? Color(hex: "#F4F7FC") : Color.white.opacity(0.035)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: insight.action.systemImage)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(NotchVaultTheme.violet)
                Text(insight.action.rawValue)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.primary)

                HStack(spacing: 4) {
                    Image(systemName: insight.isError ? "exclamationmark.triangle.fill" : (insight.usedOnDeviceModel ? "apple.intelligence" : "cpu"))
                        .font(.system(size: 9.5, weight: .semibold))
                    Text(insight.isError ? "Unavailable" : (insight.usedOnDeviceModel ? "On-Device Model" : "Local Rule"))
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(insight.isError ? NotchVaultTheme.amber : (insight.usedOnDeviceModel ? NotchVaultTheme.violet : .secondary))
                .padding(.horizontal, 7.5)
                .padding(.vertical, 2.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(
                            insight.isError
                                ? NotchVaultTheme.amber.opacity(isLight ? 0.12 : 0.20)
                                : (insight.usedOnDeviceModel
                                    ? NotchVaultTheme.violet.opacity(isLight ? 0.10 : 0.18)
                                    : Color.primary.opacity(isLight ? 0.055 : 0.09))
                        )
                )

                Spacer(minLength: 8)

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 21, height: 21)
                        .background(
                            Circle()
                                .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .help("Dismiss response")
                .accessibilityLabel("Dismiss response")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8.5)
            .background(headerSurface)

            Rectangle()
                .fill(cardBorder.opacity(0.75))
                .frame(height: 0.7)

            // Response Content
            VStack(alignment: .leading, spacing: 10) {
                if let question = insight.question, !question.isEmpty {
                    HStack(alignment: .top, spacing: 7) {
                        Text("Q")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(NotchVaultTheme.violet)
                            .frame(width: 18, height: 18)
                            .background(
                                Circle()
                                    .fill(NotchVaultTheme.violet.opacity(isLight ? 0.12 : 0.22))
                            )
                        Text(question)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7.5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isLight ? Color.black.opacity(0.03) : Color.white.opacity(0.04))
                    )
                }

                ForEach(blocks) { block in
                    switch block {
                    case .prose(_, let text):
                        Text(text)
                            .font(.system(size: 12.5))
                            .lineSpacing(3)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    case .code(_, let language, let content):
                        codeBlockView(language: language, content: content)
                    }
                }
            }
            .padding(12)

            Rectangle()
                .fill(cardBorder.opacity(0.75))
                .frame(height: 0.7)

            // Distinct Secondary / Primary Footer Actions
            HStack(spacing: 8) {
                Button {
                    onCopy(cleanOutput)
                    didCopy = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        didCopy = false
                    }
                } label: {
                    HStack(spacing: 5.5) {
                        Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(didCopy ? NotchVaultTheme.mint : .secondary)
                        Text(didCopy ? "Copied" : "Copy")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(didCopy ? NotchVaultTheme.mint : .primary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 29)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(didCopy ? NotchVaultTheme.mint.opacity(0.45) : cardBorder, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)

                if insight.action == .smartTitle {
                    primaryActionButton("Apply Title", icon: "tag") {
                        onApplyTitle(cleanOutput.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'"))))
                    }
                }

                if let col = suggestedCollection {
                    primaryActionButton("Move to \(col.name)", icon: "folder") {
                        onMoveToCollection(col)
                    }
                }

                if showApplyButton {
                    primaryActionButton("Apply", icon: "arrow.down.doc") {
                        onApplyContent(applyOutput)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9.5)
            .background(headerSurface.opacity(0.7))
        }
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(cardBorder, lineWidth: 0.8)
        )
    }

    private func codeBlockView(language: String, content: String) -> some View {
        let lines = max(1, content.components(separatedBy: .newlines).count)
        let displayLang = language.isEmpty ? (insight.action == .generateModel ? "swift" : "code") : language
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(displayLang)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(lines) \(lines == 1 ? "line" : "lines")")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(isLight ? Color.black.opacity(0.035) : Color.white.opacity(0.04))

            Rectangle()
                .fill(cardBorder.opacity(0.65))
                .frame(height: 0.6)

            ScrollView(.horizontal, showsIndicators: true) {
                let syntaxKind: ContentKind = displayLang.lowercased() == "json" ? .json : .code
                SyntaxCodeView(text: content, kind: syntaxKind, showLineNumbers: true, wrapLines: false, fontSize: 12)
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(codeSurface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(cardBorder.opacity(0.85), lineWidth: 0.7)
        )
    }

    private func primaryActionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5.5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 13)
            .frame(height: 29)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(NotchVaultTheme.blue)
            )
            .shadow(color: NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.34), radius: 4, y: 1.5)
        }
        .buttonStyle(.plain)
    }

    private static func stripOuterCodeFence(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("```") else { return trimmed }
        var lines = trimmed.components(separatedBy: .newlines)
        lines.removeFirst()
        if let last = lines.last, last.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("```") {
            lines.removeLast()
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .newlines)
    }

    private static func parseBlocks(_ raw: String) -> [AIResponseBlock] {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.contains("```") {
            // Highlight bare Swift/TypeScript structs or valid JSON returned without fences
            if trimmed.hasPrefix("struct ") || trimmed.hasPrefix("export interface ") || trimmed.hasPrefix("public struct ") {
                let lang = trimmed.hasPrefix("export ") ? "typescript" : "swift"
                return [.code(id: 0, language: lang, content: trimmed)]
            }
            if ClipboardIntelligence.isValidJSON(trimmed) {
                return [.code(id: 0, language: "json", content: trimmed)]
            }
            return [.prose(id: 0, text: trimmed)]
        }

        var result: [AIResponseBlock] = []
        var buffer: [String] = []
        var inCode = false
        var codeLang = ""

        func flushProse() {
            let text = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                result.append(.prose(id: result.count, text: text))
            }
            buffer.removeAll()
        }

        func flushCode() {
            let text = buffer.joined(separator: "\n").trimmingCharacters(in: .newlines)
            if !text.isEmpty {
                result.append(.code(id: result.count, language: codeLang, content: text))
            }
            buffer.removeAll()
            codeLang = ""
        }

        for line in trimmed.components(separatedBy: .newlines) {
            let stripped = line.trimmingCharacters(in: .whitespaces)
            if stripped.hasPrefix("```") {
                if inCode {
                    flushCode()
                    inCode = false
                } else {
                    flushProse()
                    codeLang = String(stripped.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    inCode = true
                }
            } else {
                buffer.append(line)
            }
        }
        if inCode {
            flushCode()
        } else {
            flushProse()
        }
        return result.isEmpty ? [.prose(id: 0, text: trimmed)] : result
    }
}

// MARK: - Collapsible JSON Tree View

private struct JSONTreeView: View {
    let root: Any

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            JSONTreeNode(key: "root", value: root, initiallyExpanded: true)
        }
        .font(.system(size: 12, design: .monospaced))
    }
}

private struct JSONTreeNode: View {
    let key: String
    let value: Any
    @State var expanded: Bool

    init(key: String, value: Any, initiallyExpanded: Bool = false) {
        self.key = key
        self.value = value
        _expanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        if let dict = value as? [String: Any] {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(dict.keys.sorted(), id: \.self) { k in
                        JSONTreeNode(key: k, value: dict[k]!)
                    }
                }
                .padding(.leading, 8)
            } label: {
                Text("\(key) ")
                    .foregroundStyle(NotchVaultTheme.blue)
                + Text("{\(dict.count)}")
                    .foregroundStyle(.secondary)
            }
        } else if let arr = value as? [Any] {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(arr.enumerated()), id: \.offset) { idx, elem in
                        JSONTreeNode(key: "[\(idx)]", value: elem)
                    }
                }
                .padding(.leading, 8)
            } label: {
                Text("\(key) ")
                    .foregroundStyle(NotchVaultTheme.blue)
                + Text("[\(arr.count)]")
                    .foregroundStyle(.secondary)
            }
        } else {
            HStack(spacing: 6) {
                Text("\(key):")
                    .foregroundStyle(NotchVaultTheme.blue)
                Text(formattedScalar)
                    .foregroundStyle(scalarColor)
                    .textSelection(.enabled)
            }
        }
    }

    private var formattedScalar: String {
        if value is NSNull { return "null" }
        if let num = value as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() { return num.boolValue ? "true" : "false" }
            return num.stringValue
        }
        return "\"\(value)\""
    }

    private var scalarColor: Color {
        if value is NSNull { return .secondary }
        if let num = value as? NSNumber {
            return CFGetTypeID(num) == CFBooleanGetTypeID() ? NotchVaultTheme.amber : NotchVaultTheme.indigo
        }
        return NotchVaultTheme.mint
    }
}

// MARK: - Generated Swift / TypeScript Model Sheet

private struct GeneratedModelPayload: Identifiable {
    let id = UUID()
    let title: String
    let code: String
}

private struct GeneratedModelSheet: View {
    let title: String
    let code: String
    let onCopy: () -> Void
    var onSaved: ((String) -> Void)? = nil

    @State private var didCopy = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }
    private var isSwift: Bool { title.localizedCaseInsensitiveContains("swift") }
    private var fileExtension: String { isSwift ? "swift" : "ts" }
    private var languageLabel: String { isSwift ? "Swift" : "TypeScript" }
    private var fileName: String { "RootModel.\(fileExtension)" }
    private var accentColor: Color { isSwift ? Color(hex: "#F97316") : NotchVaultTheme.blue }
    private var cardBackground: Color { NotchVaultTheme.card(isLight: isLight) }
    private var cardBorder: Color { NotchVaultTheme.cardBorder(isLight: isLight) }

    private var lineCount: Int {
        max(1, code.components(separatedBy: .newlines).count)
    }

    private var typeCount: Int {
        let token = isSwift ? "struct " : "export interface "
        return max(1, code.components(separatedBy: token).count - 1)
    }

    private var typeSummary: String {
        let noun = isSwift ? (typeCount == 1 ? "struct" : "structs") : (typeCount == 1 ? "interface" : "interfaces")
        return "Generated from JSON · \(lineCount) lines · \(typeCount) \(noun)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accentColor.opacity(isLight ? 0.12 : 0.20))
                        .frame(width: 38, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(accentColor.opacity(isLight ? 0.22 : 0.34), lineWidth: 0.75)
                        )
                    Image(systemName: isSwift ? "swift" : "curlybraces")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                    Text(typeSummary)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(
                            Circle()
                                .fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 14)

            // Code Card
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(fileName)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.88))
                    Text(languageLabel)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(accentColor.opacity(isLight ? 0.11 : 0.18))
                        )
                    Spacer()
                    Text("\(code.count) chars")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8.5)
                .background(isLight ? Color(hex: "#F4F7FC") : Color.white.opacity(0.035))

                Rectangle()
                    .fill(cardBorder.opacity(0.8))
                    .frame(height: 0.75)

                ScrollView([.vertical, .horizontal]) {
                    SyntaxCodeView(text: code, kind: .code, showLineNumbers: true, fontSize: 12.25)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 310)
            }
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.8)
            )
            .padding(.horizontal, 20)

            // Footer
            HStack(spacing: 9) {
                Button {
                    dismiss()
                } label: {
                    Text("Close")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(cardBorder, lineWidth: 0.8)
                        )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    if ClipMediaHelpers.saveTextAsFile(code, suggestedName: "RootModel", ext: fileExtension) {
                        onSaved?("Saved \(fileName)")
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("Save .\(fileExtension)…")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 13)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(cardBorder, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    onCopy()
                    didCopy = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 280_000_000)
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(didCopy ? "Copied" : "Copy Code")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(didCopy ? NotchVaultTheme.mint : NotchVaultTheme.blue)
                    )
                    .shadow(
                        color: (didCopy ? NotchVaultTheme.mint : NotchVaultTheme.blue).opacity(isLight ? 0.25 : 0.35),
                        radius: 5,
                        y: 1.5
                    )
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 16)
        }
        .background(NotchVaultTheme.canvas(isLight: isLight))
        .frame(width: 580)
    }
}

// MARK: - Simple Line-by-Line Diff Sheet

private struct ClipDiffSheet: View {
    let currentTitle: String
    let currentText: String
    let previousTitle: String
    let previousText: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    private var isLight: Bool { colorScheme == .light }

    private struct DiffLine: Identifiable {
        let id: Int
        let prefix: String
        let text: String
        let color: Color
    }

    private var diffLines: [DiffLine] {
        let oldLines = previousText.components(separatedBy: .newlines)
        let newLines = currentText.components(separatedBy: .newlines)
        let maxCount = max(oldLines.count, newLines.count)
        var result: [DiffLine] = []
        for i in 0..<maxCount {
            let o = i < oldLines.count ? oldLines[i] : nil
            let n = i < newLines.count ? newLines[i] : nil
            if o == n, let n {
                result.append(DiffLine(id: result.count, prefix: " ", text: n, color: .clear))
            } else {
                if let o {
                    result.append(DiffLine(id: result.count, prefix: "-", text: o, color: NotchVaultTheme.coral.opacity(0.18)))
                }
                if let n {
                    result.append(DiffLine(id: result.count, prefix: "+", text: n, color: NotchVaultTheme.mint.opacity(0.18)))
                }
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(NotchVaultTheme.blue.opacity(isLight ? 0.12 : 0.20))
                        .frame(width: 38, height: 38)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(NotchVaultTheme.blue.opacity(isLight ? 0.22 : 0.34), lineWidth: 0.75)
                        )
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(NotchVaultTheme.blue)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Diff vs Previous Clip")
                        .font(.system(size: 16.5, weight: .bold))
                        .foregroundStyle(.primary)
                    Text("- \(previousTitle)   ·   + \(currentTitle)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(isLight ? Color.black.opacity(0.05) : Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 14)

            Divider().opacity(isLight ? 0.6 : 0.35)

            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(diffLines) { line in
                        HStack(spacing: 8) {
                            Text(line.prefix)
                                .foregroundStyle(line.prefix == "+" ? NotchVaultTheme.mint : (line.prefix == "-" ? NotchVaultTheme.coral : .secondary))
                                .frame(width: 14)
                            Text(line.text)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.system(size: 11.5, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 2.5)
                        .background(line.color)
                    }
                }
                .padding(.vertical, 8)
            }
            .frame(height: 320)
            .background(isLight ? Color(hex: "#F8FAFE") : Color(hex: "#101520"))

            Divider().opacity(isLight ? 0.6 : 0.35)

            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Text("Close")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NotchVaultTheme.blue))
                        .shadow(color: NotchVaultTheme.blue.opacity(0.28), radius: 5, y: 1.5)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(width: 600)
        .background(NotchVaultTheme.card(isLight: isLight))
    }
}

// MARK: - Centered Native Pull-Down Menu Button (Avoids AppKit NSPopUpButton Blue Tint & Left-Align)
private struct ActionMenuEntry {
    let title: String
    let systemImage: String?
    var isChecked: Bool = false
    let action: () -> Void
}

private struct NativeActionMenuButton: View {
    let title: String
    let icon: String
    let cardBackground: Color
    let cardBorder: Color
    let isLight: Bool
    let entries: [ActionMenuEntry]

    @State private var anchorBox = MenuAnchorBox()

    var body: some View {
        Button {
            presentMenu()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(cardBorder, lineWidth: 0.7)
            )
            .shadow(color: Color.black.opacity(isLight ? 0.03 : 0.16), radius: 2, y: 1)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(MenuAnchorRepresentable(box: anchorBox))
        .accessibilityLabel(title)
        .accessibilityHint("Opens menu of actions.")
    }

    private func presentMenu() {
        guard let anchorView = anchorBox.view else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        for entry in entries {
            let item = NSMenuItem(
                title: entry.title,
                action: #selector(MenuActionTarget.trigger(_:)),
                keyEquivalent: ""
            )
            let target = MenuActionTarget(handler: entry.action)
            item.target = target
            item.representedObject = target
            item.state = entry.isChecked ? .on : .off
            if let symbol = entry.systemImage, let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) {
                img.isTemplate = true
                item.image = img
            }
            menu.addItem(item)
        }
        menu.popUp(
            positioning: nil,
            at: NSPoint(x: 0, y: anchorView.bounds.height + 4),
            in: anchorView
        )
    }
}

private final class MenuAnchorBox {
    weak var view: NSView?
}

private final class FlippedAnchorNSView: NSView {
    override var isFlipped: Bool { true }
}

private struct MenuAnchorRepresentable: NSViewRepresentable {
    let box: MenuAnchorBox

    func makeNSView(context: Context) -> NSView {
        let view = FlippedAnchorNSView()
        box.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        box.view = nsView
    }
}

private final class MenuActionTarget: NSObject {
    let handler: () -> Void
    init(handler: @escaping () -> Void) { self.handler = handler }
    @objc func trigger(_ sender: Any?) { handler() }
}
