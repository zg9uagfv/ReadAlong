import SwiftUI
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
#if canImport(Translation)
import Translation
#endif

struct ContentView: View {
    @Environment(\.displayScale) private var displayScale
    @StateObject private var speech = SpeechController()
    @StateObject private var audio = AudioPlaybackController()
    @StateObject private var localWhisperConfiguration = LocalWhisperConfiguration()
    @StateObject private var elevenLabsSpeechConfiguration = ElevenLabsSpeechConfiguration()
    @StateObject private var phonicsPlayer = WordPhonicsPlayer()
    @State private var text = ""
    @AppStorage("lastReadingArticleText") private var lastReadingArticleText = ""
    @AppStorage("lastReadingWordIndex") private var lastReadingWordIndex = 0
    @AppStorage("lastReadingSpeed") private var savedReadingSpeed = 0.45
    @State private var readingSentences: [ReadingSentence] = []
    @State private var accent: EnglishAccent = .american
    @State private var speed = 0.45
    @State private var settingsUpdateTask: Task<Void, Never>?
    @State private var localWhisperTask: Task<Void, Never>?
    @State private var localWhisperRequestID = UUID()
    @AppStorage("childModeEnabled") private var childMode = false
    @AppStorage("childWordPause") private var wordPause = 0.5
    @State private var fontSize = 22.0
    @State private var fontStyle = DisplayFontStyle.serif
    @State private var highlightedTokens: Set<String> = []
    @State private var selectedVoiceIdentifier = ""
    @State private var isImporting = false
    @State private var errorMessage: String?
    @State private var isEditingText = true
    @State private var importedFileName: String?
    @State private var audioTranscriptText = ""
    @State private var selectedWord: WordSelection?

    private var shouldRestoreRecentArticle: Bool {
        let currentTextIsEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let savedTextIsPresent = !lastReadingArticleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return currentTextIsEmpty && savedTextIsPresent
    }
    @State private var isScrubbingReadingProgress = false
    @State private var pendingReadingWordIndex = 0.0
    @State private var usesTTSForAudio = false
    @State private var audioPlaybackRate = 1.0
    @State private var audioPlaybackRateInput = "1.0"
    @State private var recentArticles: [RecentArticle] = []
    @State private var isShowingLibrary = false
    @State private var isConfirmingClearRecent = false
    @State private var isShowingQuickSettings = false
    @State private var isShowingPreferences = false
    @State private var isShowingSpeedPopover = false
    @State private var isHoveringTopBar = false
    @State private var hoveredSentenceIndex: Int?
    @State private var loopStart: Double?
    @State private var loopHint: String?
    /// Terminal transcription copy already shown and dismissed. The model status
    /// can stay for the progress tooltip; the footnote must not keep showing it.
    @State private var dismissedTranscriptionNotice: String?
    @AppStorage("showsChineseTranslation") private var showsChineseTranslation = false
    @AppStorage("focusCurrentSentence") private var focusCurrentSentence = true
    @State private var chineseTranslations: [Int: String] = [:]
    @State private var isTranslating = false
    @State private var translationStatus = ""
    @State private var translationError: String?
    @State private var translationTask: Task<Void, Never>?
    @State private var appleTranslationPassages: [String] = []
    @State private var appleTranslationRequestID = UUID()
    @AppStorage("readalongTheme") private var themeMode = ReaderThemeMode.warm.rawValue
    @ObservedObject private var l10n = LocalizationManager.shared
    @FocusState private var isAudioPlaybackRateFocused: Bool
    @FocusState private var isEditorFocused: Bool

    private var palette: ReaderThemePalette {
        ReaderThemePalette.palette(for: themeMode)
    }

    private var isActivelyPlaying: Bool {
        (usesOriginalAudio && audio.isPlaying) || (speech.isSpeaking && !speech.isPaused)
    }

    private var documentTitle: String {
        if audio.hasAudio {
            let fileName = audio.fileName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !fileName.isEmpty {
                return (fileName as NSString).deletingPathExtension
            }
        }
        if let importedFileName, !importedFileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return importedFileName
        }
        let firstLine = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first(where: { !$0.isEmpty }) ?? ""
        if firstLine.isEmpty { return "ReadAlong" }
        let words = firstLine.split(whereSeparator: \.isWhitespace).prefix(6).joined(separator: " ")
        return words.trimmingCharacters(in: CharacterSet(charactersIn: ".,!?;:"))
    }

    private var wordCount: Int {
        readingSentences.last.map { $0.wordOffset + $0.tokens.count } ?? 0
    }

    var body: some View {
        GeometryReader { geometry in
            let metrics = AdaptiveReaderMetrics(containerSize: geometry.size, displayScale: displayScale)
            ZStack(alignment: .bottom) {
                ReaderCanvasBackground(themeMode: themeMode)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar
                    if isEditingText {
                        editor(metrics: metrics)
                    } else {
                        readingView(metrics: metrics)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if showsPlaybackBar && !isEditingText {
                    floatingPlaybackDock(metrics: metrics)
                        .padding(.horizontal, metrics.dockHorizontalMargin)
                        .padding(.bottom, metrics.dockBottomMargin)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .onChange(of: accent) { _ in
            phonicsPlayer.stop()
            // 选定声音不可用或属新奇声音（选择器不展示、播放静默忽略）时重置为
            // 自动选择，与选择器的排除口径一致（第四轮评审低严重度附注）。
            if !EnglishVoiceOption.available(for: accent).contains(where: { !$0.isNoveltyVoice && $0.identifier == selectedVoiceIdentifier }) {
                selectedVoiceIdentifier = ""
            }
            applyLiveSettings(debounced: false)
        }
        .onChange(of: selectedVoiceIdentifier) { _ in
            applyLiveSettings(debounced: false)
        }
        .onChange(of: speed) { _ in
            savedReadingSpeed = speed
            applyLiveSettings(debounced: true)
        }
        .onChange(of: audioPlaybackRate) { value in
            audio.setPlaybackRate(Float(value))
            if !isAudioPlaybackRateFocused {
                audioPlaybackRateInput = String(format: "%.1f", value)
            }
        }
        .onChange(of: wordPause) { _ in
            applyLiveSettings(debounced: true)
        }
        .onChange(of: childMode) { _ in
            if speech.isSpeaking && speech.isReadingArticle {
                seekTextReading(to: speech.currentSpokenWordIndex ?? 0)
            }
        }
        .onChange(of: selectedWord?.id) { _, _ in
            phonicsPlayer.stop()
        }
        .onChange(of: usesTTSForAudio) { _ in
            commitAudioPlaybackRateInput()
            isAudioPlaybackRateFocused = false
            phonicsPlayer.stop()
            audio.pause()
            speech.stop()
            pendingReadingWordIndex = 0
            isScrubbingReadingProgress = false
            discardLoopSelection()
        }
        .onChange(of: audio.isTranscribing) { isTranscribing in
            if isTranscribing { dismissedTranscriptionNotice = nil }
        }
        .onChange(of: themeMode) { mode in
            ReaderTheme.setMode(mode)
        }
        .onChange(of: speech.isSpeaking) { isSpeaking in
            // The system synthesizer clears its active word when the final
            // utterance completes. Reset the slider's stored
            // position too, so a finished article visibly returns home.
            if !isSpeaking {
                isScrubbingReadingProgress = false
                pendingReadingWordIndex = 0
            }
        }
        .onChange(of: audio.transcriptionText) { transcription in
            guard !transcription.isEmpty else { return }
            let formattedTranscript = EnglishTextFormatter.formatArticle(transcription)
            audioTranscriptText = formattedTranscript
            text = formattedTranscript
            isEditingText = false
        }
        .onChange(of: text) { updatedText in
            lastReadingArticleText = updatedText
            saveRecentArticle(text: updatedText, position: lastReadingWordIndex)
            updateReadingSentences(for: updatedText)
            scheduleTranslation(for: updatedText)
            guard isEditingText,
                  audio.hasAudio,
                  updatedText != audioTranscriptText else { return }
            // The source text has diverged from the audio transcript. Keeping
            // the old player here would make the play button use stale audio.
            cancelAudioTranscription()
            discardLoopSelection()
            audio.unload()
            speech.stop()
        }
        .onChange(of: showsChineseTranslation) { enabled in
            if enabled { scheduleTranslation(for: text, immediately: true) }
            else {
                translationTask?.cancel()
                isTranslating = false
                translationStatus = ""
                translationError = nil
            }
        }
        .background {
            appleTranslationRunner
            keyboardShortcutLayer
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false,
            onCompletion: importFile
        )
        .onChange(of: speech.lastError) { newError in
            if let newError { errorMessage = newError }
        }
        .onChange(of: activeSpokenWordIndex) { index in
            if let index {
                lastReadingWordIndex = index
                saveRecentArticle(text: text, position: index)
            }
        }
        .onAppear(perform: restoreReaderState)
        .alert(l10n.t("提示", "Notice"), isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button(l10n.t("好", "OK"), role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? l10n.t("未知错误", "Unknown error"))
        }
        .tint(palette.accent)
        .preferredColorScheme(palette.colorScheme)
        .sheet(isPresented: $isShowingLibrary) {
            NavigationStack {
                Group {
                    if recentArticles.isEmpty {
                        ContentUnavailableView(
                            l10n.t("暂无最近阅读", "No Recent Articles"),
                            systemImage: "clock.arrow.circlepath",
                            description: Text(l10n.t("阅读过的文章会自动保存在这里。", "Articles you read will appear here automatically."))
                        )
                    } else {
                        List {
                            ForEach(recentArticles) { item in
                                HStack(spacing: 12) {
                                    Button {
                                        selectedWord = nil
                                        importedFileName = nil
                                        text = item.text
                                        pendingReadingWordIndex = Double(item.position)
                                        isEditingText = false
                                        isShowingLibrary = false
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.title).lineLimit(1)
                                            let dateText = item.updatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(l10n.locale))
                                            Text(l10n.t("第 \(item.position + 1) 个词继续 · \(dateText)", "Resume at word \(item.position + 1) · \(dateText)"))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button(role: .destructive) {
                                        deleteRecentArticle(id: item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 12.5))
                                            .foregroundStyle(.secondary)
                                            .frame(width: 28, height: 28)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .help(l10n.t("删除此条记录", "Delete this entry"))
                                    .accessibilityLabel(l10n.t("删除 \(item.title)", "Delete \(item.title)"))
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        deleteRecentArticle(id: item.id)
                                    } label: {
                                        Label(l10n.t("删除", "Delete"), systemImage: "trash")
                                    }
                                }
                                .contextMenu {
                                    Button(role: .destructive) {
                                        deleteRecentArticle(id: item.id)
                                    } label: {
                                        Label(l10n.t("删除此条记录", "Delete this entry"), systemImage: "trash")
                                    }
                                }
                            }
                            .onDelete { offsets in
                                deleteRecentArticles(at: offsets)
                            }
                        }
                    }
                }
                .navigationTitle(l10n.t("最近阅读", "Recent Reading"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(l10n.t("关闭", "Close")) { isShowingLibrary = false }
                    }
                    ToolbarItem(placement: .destructiveAction) {
                        Button(l10n.t("清空", "Clear"), role: .destructive) {
                            isConfirmingClearRecent = true
                        }
                        .disabled(recentArticles.isEmpty)
                    }
                }
                .alert(l10n.t("清空最近阅读", "Clear Recent Reading"), isPresented: $isConfirmingClearRecent) {
                    Button(l10n.t("取消", "Cancel"), role: .cancel) {}
                    Button(l10n.t("清空全部", "Clear All"), role: .destructive) {
                        clearAllRecentArticles()
                    }
                } message: {
                    Text(l10n.t(
                        "确定要删除全部 \(recentArticles.count) 条最近阅读记录吗？此操作无法撤销。",
                        "Delete all \(recentArticles.count) recent reading entries? This cannot be undone."
                    ))
                }
            }
            .frame(minWidth: 460, minHeight: 380)
            .preferredColorScheme(palette.colorScheme)
        }
        .sheet(isPresented: $isShowingPreferences) {
            NavigationStack {
                PreferencesView(
                    localWhisperConfiguration: localWhisperConfiguration,
                    elevenLabsSpeechConfiguration: elevenLabsSpeechConfiguration,
                    accent: $accent,
                    selectedVoiceIdentifier: $selectedVoiceIdentifier,
                    speed: $speed,
                    childMode: $childMode,
                    wordPause: $wordPause,
                    fontStyle: $fontStyle,
                    fontSize: $fontSize,
                    themeMode: $themeMode
                )
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(l10n.t("完成", "Done")) { isShowingPreferences = false }
                    }
                }
            }
            .frame(minWidth: 580, idealWidth: 640, minHeight: 600, idealHeight: 660)
            .preferredColorScheme(palette.colorScheme)
        }
    }

    private func restoreReaderState() {
        let normalized = ReaderThemeMode.normalized(themeMode).rawValue
        if normalized != themeMode {
            themeMode = normalized
        }
        ReaderTheme.setMode(normalized)
        loadRecentArticles()
        speed = savedReadingSpeed
        guard shouldRestoreRecentArticle else { return }
        text = lastReadingArticleText
        pendingReadingWordIndex = Double(lastReadingWordIndex)
        isEditingText = false
    }

    private var topBar: some View {
        HStack(spacing: 10) {
#if os(macOS)
            // Leave comfortable breathing room for the macOS window traffic lights.
            Spacer().frame(width: 68)
#endif
            Text(documentTitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.mutedText)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 12)

            if isEditingText {
                Button {
                    text = EnglishTextFormatter.formatArticle(text)
                    isEditingText = false
                } label: {
                    Text(l10n.t("开始阅读", "Start Reading"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.playButtonText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(palette.playButtonFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                Button {
                    selectedWord = nil
                    isEditingText = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(palette.mutedText)
                        .frame(width: 30, height: 30)
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(l10n.t("编辑文本", "Edit Text"))
            }

            Menu {
                Button { isImporting = true } label: {
                    Label(l10n.t("导入文件或音频…", "Import File or Audio…"), systemImage: "doc.badge.plus")
                }

                Button(action: pasteFromClipboard) {
                    Label(l10n.t("从剪贴板粘贴", "Paste from Clipboard"), systemImage: "doc.on.clipboard")
                }

                Button {
                    text = EnglishTextFormatter.formatArticle(text)
                } label: {
                    Label(l10n.t("自动排版", "Auto Format"), systemImage: "text.alignleft")
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } label: {
                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.mutedText)
                    .frame(width: 30, height: 30)
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(l10n.t("导入文件、粘贴或排版", "Import file, paste, or format"))

            Button {
                isShowingLibrary = true
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.mutedText)
                    .frame(width: 30, height: 30)
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(l10n.t("最近阅读", "Recent Reading"))

            Button(action: toggleChineseTranslation) {
                Text(l10n.t("译", "CN"))
                    .font(.system(size: l10n.isChinese ? 12.5 : 11, weight: showsChineseTranslation ? .semibold : .medium))
                    .foregroundStyle(showsChineseTranslation ? palette.accent : palette.mutedText)
                    .frame(width: 30, height: 30)
                    .background(
                        showsChineseTranslation ? palette.accent.opacity(0.12) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .help(showsChineseTranslation ? l10n.t("隐藏中文翻译", "Hide Chinese translation") : l10n.t("显示中文翻译", "Show Chinese translation"))

            Button {
                isShowingQuickSettings.toggle()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isShowingQuickSettings ? palette.canvasText : palette.mutedText)
                    .frame(width: 30, height: 30)
                    .background(
                        isShowingQuickSettings ? palette.hoverSurface : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(l10n.t("朗读与显示设置", "Reading & Display Settings"))
            .popover(isPresented: $isShowingQuickSettings, arrowEdge: .bottom) {
                quickSettingsPopover
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
        .opacity(isActivelyPlaying && !isHoveringTopBar && !isShowingQuickSettings ? 0.28 : 1.0)
        .animation(.easeInOut(duration: 0.25), value: isActivelyPlaying)
        .animation(.easeInOut(duration: 0.18), value: isHoveringTopBar)
        .onHover { hovering in
            isHoveringTopBar = hovering
        }
    }

    private var quickSettingsPopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(l10n.t("外观主题", "Appearance"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                    ForEach(ReaderThemeMode.allCases, id: \.rawValue) { mode in
                        let isSelected = ReaderThemeMode.normalized(themeMode) == mode
                        let swatch = ReaderThemePalette.palette(for: mode.rawValue)
                        Button {
                            themeMode = mode.rawValue
                            ReaderTheme.setMode(mode.rawValue)
                        } label: {
                            VStack(spacing: 4) {
                                ZStack(alignment: .bottomTrailing) {
                                    Circle()
                                        .fill(swatch.bgTop)
                                        .frame(width: 22, height: 22)
                                        .overlay {
                                            Circle()
                                                .stroke(swatch.canvasText.opacity(0.22), lineWidth: 0.75)
                                        }
                                    Circle()
                                        .fill(swatch.accent)
                                        .frame(width: 8, height: 8)
                                        .overlay {
                                            Circle().stroke(swatch.bgTop, lineWidth: 1)
                                        }
                                }
                                Text(mode.shortTitle)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? palette.canvasText : .secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? palette.accent.opacity(0.15) : palette.hoverSurface,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(isSelected ? palette.accent.opacity(0.55) : Color.clear, lineWidth: 1)
                            }
                        }
                        .buttonStyle(.plain)
                        .help(mode.title)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.t("界面语言", "Language"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(AppLanguage.allCases) { item in
                        let isSelected = l10n.language == item
                        Button {
                            l10n.language = item
                        } label: {
                            Text(item.shortLabel(in: l10n.resolved))
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? palette.canvasText : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? palette.accent.opacity(0.16) : palette.hoverSurface,
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(isSelected ? palette.accent.opacity(0.45) : Color.clear, lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if audio.hasAudio && !audio.isTranscribing {
                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.t("朗读来源", "Audio Source"))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    let isAudioDisabled = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    HStack(spacing: 6) {
                        quickOptionButton(
                            title: l10n.t("原音频", "Original"),
                            isSelected: !usesTTSForAudio
                        ) {
                            usesTTSForAudio = false
                        }
                        quickOptionButton(
                            title: l10n.t("TTS 朗读", "TTS"),
                            isSelected: usesTTSForAudio
                        ) {
                            usesTTSForAudio = true
                        }
                    }
                    .disabled(isAudioDisabled)
                    .opacity(isAudioDisabled ? 0.5 : 1)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(l10n.t("字号", "Font Size"))
                        .font(.callout)
                    Spacer()
                    HStack(spacing: 10) {
                        Button {
                            fontSize = max(14, fontSize - 2)
                        } label: {
                            Text("A-")
                                .font(.caption.weight(.semibold))
                                .frame(width: 28, height: 24)
                                .background(palette.hoverSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        Text("\(Int(fontSize))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 22)
                        Button {
                            fontSize = min(34, fontSize + 2)
                        } label: {
                            Text("A+")
                                .font(.caption.weight(.semibold))
                                .frame(width: 28, height: 24)
                                .background(palette.hoverSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 6) {
                    ForEach(DisplayFontStyle.allCases) { style in
                        quickOptionButton(
                            title: style.title,
                            isSelected: fontStyle == style
                        ) {
                            fontStyle = style
                        }
                    }
                }

                Toggle(l10n.t("儿童慢速模式", "Child Slow Mode"), isOn: $childMode)
                    .font(.callout)

                Toggle("聚焦当前句", isOn: $focusCurrentSentence)
                    .font(.callout)
            }

            Divider()

            Button {
                isShowingQuickSettings = false
                isShowingPreferences = true
            } label: {
                HStack {
                    Text(l10n.t("完整偏好设置…", "All Preferences…"))
                        .font(.callout)
                    Spacer()
                    Text(l10n.t("语音 / 模型", "Voice & Models"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(width: 304)
        .preferredColorScheme(palette.colorScheme)
    }

    private func quickOptionButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(isSelected ? palette.canvasText : .secondary)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    isSelected ? palette.accent.opacity(0.16) : palette.hoverSurface,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(isSelected ? palette.accent.opacity(0.45) : Color.clear, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }

    private func editor(metrics: AdaptiveReaderMetrics) -> some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(.system(size: fontSize, design: fontStyle.design))
                .foregroundStyle(palette.canvasText)
                .lineSpacing(max(6, fontSize * 0.32))
                .padding(.horizontal, metrics.contentHorizontalPadding)
                .padding(.vertical, 20)
                .scrollContentBackground(.hidden)
                .focused($isEditorFocused)
                .frame(maxWidth: metrics.contentMaxWidth, maxHeight: .infinity)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.t("开始一段英语阅读", "Start Reading English"))
                            .font(.system(size: 22, weight: .semibold, design: fontStyle.design))
                            .foregroundStyle(palette.canvasText)
                        Text(l10n.t("点击此处直接输入或粘贴英文，或导入文本与音频文件。", "Click here to type or paste English text, or import a text or audio file."))
                            .font(.callout)
                            .foregroundStyle(palette.secondaryText)
                    }
                    .allowsHitTesting(false)

                    HStack(spacing: 10) {
                        Button {
                            isImporting = true
                        } label: {
                            Label(l10n.t("导入文件或音频", "Import File or Audio"), systemImage: "doc.badge.plus")
                                .font(.callout.weight(.medium))
                                .foregroundStyle(palette.accent)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(palette.accent.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button(action: pasteFromClipboard) {
                            Label(l10n.t("从剪贴板粘贴", "Paste from Clipboard"), systemImage: "doc.on.clipboard")
                                .font(.callout.weight(.medium))
                                .foregroundStyle(palette.canvasText)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(palette.hoverSurface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, metrics.contentHorizontalPadding + 6)
                .padding(.top, 26)
                .frame(maxWidth: metrics.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var activeSentenceIndex: Int? {
        guard let spokenIndex = activeSpokenWordIndex else { return nil }
        return readingSentences.firstIndex { sentence in
            spokenIndex >= sentence.wordOffset && spokenIndex < sentence.wordOffset + sentence.tokens.count
        }
    }

    private func readingView(metrics: AdaptiveReaderMetrics) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                readingContent(metrics: metrics)
            }
            .onChange(of: activeSentenceIndex) { sentenceIdx in
                guard let sentenceIdx else { return }
                withAnimation(.easeInOut(duration: 0.30)) {
                    proxy.scrollTo("sentence-\(sentenceIdx)", anchor: .center)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func documentHeaderView(metrics: AdaptiveReaderMetrics) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(documentTitle)
                .font(.system(size: min(32, fontSize + metrics.titleSizeDelta), weight: .semibold, design: fontStyle.design))
                .foregroundStyle(palette.canvasText)
                .lineLimit(2)

            HStack(spacing: 8) {
                Label(
                    audio.hasAudio ? "音频伴读" : "文本阅读",
                    systemImage: audio.hasAudio ? "waveform" : "doc.text"
                )
                Text("·")
                if audio.hasAudio && audio.duration > 0 {
                    Text(audio.formattedTime(audio.duration))
                        .monospacedDigit()
                } else {
                    Text("约 \(formattedEstimatedTime(estimatedTotalTTSSeconds))")
                        .monospacedDigit()
                }
                if wordCount > 0 {
                    Text("·")
                    Text("\(wordCount) 词")
                        .monospacedDigit()
                }
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(palette.mutedText)

            Divider()
                .opacity(0.45)
                .padding(.top, 6)
        }
        .padding(.leading, metrics.sentenceGutterWidth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
    }

    private func transcribingPlaceholderCard(metrics: AdaptiveReaderMetrics) -> some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
                .tint(palette.accent)

            VStack(spacing: 6) {
                Text("正在本地转写《\(documentTitle)》…")
                    .font(.system(size: 18, weight: .semibold, design: fontStyle.design))
                    .foregroundStyle(palette.canvasText)
                    .multilineTextAlignment(.center)
                Text(audio.transcriptionStatus ?? "正在使用内置 Core ML 模型识别文字与逐词时间戳")
                    .font(.system(size: 13.5))
                    .foregroundStyle(palette.secondaryText)
                    .multilineTextAlignment(.center)
            }

            Button {
                cancelAudioTranscription()
            } label: {
                Label("停止转写", systemImage: "stop.circle")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(palette.accent.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(32)
        .frame(maxWidth: min(520, metrics.contentMaxWidth))
        .background(palette.capsuleSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.capsuleBorder, lineWidth: 1)
        }
        .frame(maxWidth: .infinity, minHeight: 380)
        .padding(.horizontal, metrics.contentHorizontalPadding)
    }

    @ViewBuilder
    private func readingContent(metrics: AdaptiveReaderMetrics) -> some View {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && audio.isTranscribing {
            transcribingPlaceholderCard(metrics: metrics)
        } else if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(spacing: 18) {
                Image(systemName: "text.book.closed")
                    .font(.system(size: 38, weight: .ultraLight))
                    .foregroundStyle(palette.accent)
                VStack(spacing: 6) {
                    Text(l10n.t("静心跟读每一句", "Read Along Sentence by Sentence"))
                        .font(.system(size: 20, weight: .semibold, design: fontStyle.design))
                        .foregroundStyle(palette.canvasText)
                    Text(l10n.t("粘贴一段英文，或导入音频文件开始伴读。", "Paste an English passage or import an audio file to begin."))
                        .font(.callout)
                        .foregroundStyle(palette.secondaryText)
                }
                HStack(spacing: 10) {
                    Button {
                        isEditingText = true
                    } label: {
                        Text(l10n.t("输入文本", "Enter Text"))
                            .font(.callout.weight(.medium))
                            .foregroundStyle(palette.playButtonText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(palette.playButtonFill, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        isImporting = true
                    } label: {
                        Text(l10n.t("导入文件", "Import File"))
                            .font(.callout.weight(.medium))
                            .foregroundStyle(palette.canvasText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(palette.hoverSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 380)
        } else {
            let focusedSentence = focusCurrentSentence ? activeSentenceIndex : nil
            LazyVStack(alignment: .leading, spacing: max(20, fontSize * 0.95)) {
                documentHeaderView(metrics: metrics)

                ForEach(readingSentences.indices, id: \.self) { sentenceIndex in
                    let sentence = readingSentences[sentenceIndex]
                    let tokens = sentence.tokens
                    let isFocused = focusedSentence == nil || focusedSentence == sentenceIndex
                    let isHovered = hoveredSentenceIndex == sentenceIndex
                    let isActiveSentence = activeSentenceIndex == sentenceIndex
                    let sentenceOpacity: Double = isFocused ? 1.0 : (isHovered ? 0.86 : 0.50)

                    HStack(alignment: .firstTextBaseline, spacing: metrics.sentenceGutterSpacing) {
                        Button {
                            readSentenceFromStart(at: sentence.wordOffset)
                        } label: {
                            Image(systemName: isActiveSentence && isActivelyPlaying ? "speaker.wave.2.fill" : "play.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(isActiveSentence ? palette.accent : palette.mutedText)
                                .frame(width: metrics.sentenceButtonSize, height: metrics.sentenceButtonSize)
                                .background(
                                    (isHovered || isActiveSentence) ? palette.hoverSurface : Color.clear,
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                        .opacity(isHovered || isActiveSentence ? 1.0 : 0.0)
                        .help("从本句开始朗读")
                        .accessibilityLabel("从第 \(sentenceIndex + 1) 句开始朗读")

                        VStack(alignment: .leading, spacing: 6) {
                            WrappingLayout(spacing: max(3, fontSize * 0.14)) {
                                ForEach(tokens.indices, id: \.self) { tokenIndex in
                                    readingTokenView(
                                        tokens[tokenIndex],
                                        id: "\(sentenceIndex)-\(tokenIndex)",
                                        wordIndex: sentence.wordOffset + tokenIndex,
                                        sentenceStartOffset: sentence.wordOffset
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            if showsChineseTranslation, let translation = chineseTranslations[sentenceIndex] {
                                Text(translation)
                                    .font(.system(size: max(13.5, fontSize * 0.64), design: .default))
                                    .foregroundStyle(palette.secondaryText)
                                    .lineSpacing(3)
                                    .textSelection(.enabled)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .id("sentence-\(sentenceIndex)")
                    .opacity(sentenceOpacity)
                    .animation(.easeInOut(duration: 0.24), value: sentenceOpacity)
                    .onHover { hovering in
                        if hovering {
                            hoveredSentenceIndex = sentenceIndex
                        } else if hoveredSentenceIndex == sentenceIndex {
                            hoveredSentenceIndex = nil
                        }
                    }
                }

                if showsChineseTranslation && isTranslating {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(translationStatus.isEmpty ? l10n.t("正在翻译中文…", "Translating to Chinese…") : translationStatus)
                            .font(.caption)
                            .foregroundStyle(palette.mutedText)
                    }
                    .padding(.top, 4)
                } else if showsChineseTranslation, let translationError {
                    HStack(spacing: 10) {
                        Label(translationError, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Button(l10n.t("重试", "Retry")) {
                            scheduleTranslation(for: text, immediately: true)
                        }
                        .buttonStyle(.borderless)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.accent)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(.horizontal, metrics.usesPaperCard ? 40 : 0)
            .padding(.vertical, metrics.usesPaperCard ? 32 : 0)
            .background {
                if metrics.usesPaperCard {
                    RoundedRectangle(cornerRadius: metrics.paperCardCornerRadius, style: .continuous)
                        .fill(palette.capsuleSurface.opacity(0.62))
                        .shadow(color: palette.capsuleShadow.opacity(0.32), radius: 14, y: 4)
                }
            }
            .overlay {
                if metrics.usesPaperCard {
                    RoundedRectangle(cornerRadius: metrics.paperCardCornerRadius, style: .continuous)
                        .stroke(palette.capsuleBorder.opacity(0.75), lineWidth: metrics.hairlineWidth)
                }
            }
            .padding(.top, metrics.contentTopPadding)
            .padding(.bottom, metrics.contentBottomPadding)
            .padding(.horizontal, metrics.contentHorizontalPadding)
            .frame(maxWidth: metrics.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private func readingTokenView(
        _ token: ReadingToken,
        id: String,
        wordIndex: Int,
        sentenceStartOffset: Int
    ) -> some View {
        let word = token.lookupWord
        let isCurrentlySpoken = activeSpokenWordIndex == wordIndex
        let isUserHighlighted = highlightedTokens.contains(id)
        return Text(token.display)
            .font(.system(size: fontSize, weight: .regular, design: fontStyle.design))
            .foregroundStyle(isCurrentlySpoken ? palette.currentWordText : palette.canvasText)
            .padding(.horizontal, 3)
            .padding(.vertical, 1)
            .background(
                isCurrentlySpoken
                    ? palette.currentWordBackground
                    : (isUserHighlighted ? palette.userHighlightBackground : Color.clear),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .animation(.easeInOut(duration: 0.16), value: isCurrentlySpoken)
            .id("spoken-word-\(wordIndex)")
            .contentShape(Rectangle())
            .onTapGesture {
                guard let word else { return }
                selectedWord = WordSelection(id: id, word: word)
            }
            .contextMenu {
                if let word {
                    Button {
                        selectedWord = WordSelection(id: id, word: word)
                    } label: {
                        Label("查询词义", systemImage: "character.book.closed")
                    }
                    Button {
                        if highlightedTokens.contains(id) {
                            highlightedTokens.remove(id)
                        } else {
                            highlightedTokens.insert(id)
                        }
                    } label: {
                        Label(isUserHighlighted ? "取消高亮" : "高亮标记", systemImage: isUserHighlighted ? "highlighter" : "highlighter")
                    }
                    Divider()
                }
                Button {
                    readSentenceFromStart(at: sentenceStartOffset)
                } label: {
                    Label("从本句开始朗读", systemImage: "play.fill")
                }
            }
            .popover(item: wordSelectionBinding(for: id), arrowEdge: .bottom) { selection in
                WordDetailView(
                    word: selection.word,
                    accent: accent,
                    ownerID: selection.playbackOwnerID.uuidString,
                    phonicsPlayer: phonicsPlayer,
                    pauseExistingPlayback: pauseExistingPlaybackForPhonics,
                    voiceIdentifier: selectedVoice
                ) {
                    phonicsPlayer.stop()
                    if audio.isPlaying {
                        audio.pause()
                    }
                    speech.speakWord(selection.word, accent: accent, voiceIdentifier: selectedVoice, elevenLabsSettings: elevenLabsSettings, deepgramSettings: deepgramSettings)
                }
            }
            .help(word != nil ? l10n.t("单击查看音标和词义，右键高亮或从本句朗读", "Click for pronunciation & meaning; right-click to highlight or read sentence") : "")
    }

    /// 单击句首单词：从该句的第一个词开始（或跳转继续）朗读，并把进度条同步到句首。
    private func readSentenceFromStart(at wordIndex: Int) {
        phonicsPlayer.stop()
        pendingReadingWordIndex = Double(wordIndex)
        if audio.hasAudio && !usesTTSForAudio {
            audio.seek(toWordAt: wordIndex)
        } else {
            seekTextReading(to: wordIndex)
        }
    }

    private func wordSelectionBinding(for tokenID: String) -> Binding<WordSelection?> {
        Binding(
            get: { selectedWord?.id == tokenID ? selectedWord : nil },
            set: { selection in
                if selection == nil, selectedWord?.id == tokenID {
                    selectedWord = nil
                }
            }
        )
    }

    /// 拼读开始前暂停现有朗读/音频：仅在正在朗读且未暂停时用 togglePause，保持阅读位置。
    private func pauseExistingPlaybackForPhonics() {
        if speech.isSpeaking && speech.isReadingArticle && !speech.isPaused {
            speech.togglePause()
        } else if speech.isSpeaking && !speech.isReadingArticle {
            speech.stop()
        }
        if audio.isPlaying {
            audio.pause()
        }
    }

    private func updateReadingSentences(for sourceText: String) {
        var result: [ReadingSentence] = []
        var offset = 0
        for sentence in EnglishTextFormatter.sentences(in: sourceText) {
            let tokens = sentence.components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .map(ReadingToken.init)
            result.append(ReadingSentence(tokens: tokens, wordOffset: offset))
            offset += tokens.count
        }
        readingSentences = result
    }

    /// One bottom bar for original audio, TTS, and a text file with no audio.
    /// Row order stays progress, transport, then settings. Only labels and bindings change.
    private var showsPlaybackBar: Bool {
        audio.hasAudio || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var usesOriginalAudio: Bool {
        audio.hasAudio && !usesTTSForAudio
    }

    private func floatingPlaybackDock(metrics: AdaptiveReaderMetrics) -> some View {
        VStack(spacing: 8) {
            if audio.isTranscribing {
                transcriptionStatusPill
            } else if let loopHint {
                HStack(spacing: 6) {
                    Image(systemName: "repeat")
                        .font(.caption2.weight(.semibold))
                    Text(loopHint)
                        .font(.caption)
                }
                .foregroundStyle(.orange)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(palette.capsuleSurface, in: Capsule())
                .overlay { Capsule().stroke(palette.capsuleBorder, lineWidth: 1) }
            } else if let notice = terminalTranscriptionNotice {
                transcriptionNoticePill(notice)
            }

            HStack(spacing: 12) {
                capsulePlayButton

                if !usesOriginalAudio && speech.isSpeaking {
                    Button {
                        speech.stop()
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.mutedText)
                            .frame(width: 26, height: 26)
                            .background(palette.hoverSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help(l10n.t("停止朗读", "Stop reading"))
                }

                capsuleProgressScrubber

                if usesOriginalAudio {
                    intensiveListeningMenu
                }

                if audio.hasAudio && !audio.isTranscribing && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        usesTTSForAudio.toggle()
                    } label: {
                        Text(usesTTSForAudio ? "TTS" : "原音")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(usesTTSForAudio ? palette.accent : palette.mutedText)
                            .padding(.horizontal, 8)
                            .frame(height: 26)
                            .background(
                                usesTTSForAudio ? palette.accent.opacity(0.14) : palette.hoverSurface,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .help(usesTTSForAudio ? "当前为 TTS 朗读，点击切换回原音频" : "当前为原音频，点击切换为 TTS 朗读")
                }

                speedPillButton
            }
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .frame(height: metrics.dockHeight)
            .frame(maxWidth: metrics.dockMaxWidth)
            .background(.ultraThinMaterial, in: Capsule())
            .background(palette.capsuleSurface, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(palette.capsuleBorder, lineWidth: metrics.hairlineWidth)
            }
            .shadow(color: palette.capsuleShadow, radius: 18, y: 8)
        }
    }

    private var capsulePlayButton: some View {
        Button {
            phonicsPlayer.stop()
            if usesOriginalAudio {
                audio.togglePlayback()
            } else if speech.isSpeaking {
                speech.togglePause()
            } else {
                if audio.hasAudio { audio.pause() }
                isEditingText = false
                startTextReading()
            }
        } label: {
            Image(systemName: isActivelyPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.playButtonText)
                .offset(x: isActivelyPlaying ? 0 : 1)
                .frame(width: 36, height: 36)
                .background(palette.playButtonFill, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(usesOriginalAudio
            ? !audio.canControlPlayback
            : (!speech.isSpeaking && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
        .help(isActivelyPlaying ? l10n.t("暂停", "Pause") : l10n.t("播放", "Play"))
        .accessibilityLabel(isActivelyPlaying ? l10n.t("暂停", "Pause") : l10n.t("播放", "Play"))
    }

    private var capsuleProgressScrubber: some View {
        HStack(spacing: 8) {
            Text(usesOriginalAudio ? audio.formattedTime(audio.currentTime) : formattedEstimatedTime(estimatedElapsedTTSSeconds))
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(palette.mutedText)
                .frame(minWidth: 38, alignment: .trailing)

            Group {
                if usesOriginalAudio {
                    audioTimeSlider
                } else {
                    wordProgressSlider
                }
            }
            .controlSize(.mini)
            .tint(palette.accent)

            Text(usesOriginalAudio ? audio.formattedTime(audio.duration) : "~\(formattedEstimatedTime(estimatedTotalTTSSeconds))")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(palette.mutedText)
                .frame(minWidth: 42, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .help(usesOriginalAudio ? "音频播放进度" : "按当前语速估算时长（第 \(readingCompletedWordCount) / \(wordCount) 词）")
    }

    private var speedPillButton: some View {
        let rateLabel = usesOriginalAudio
            ? String(format: "%.1f×", audioPlaybackRate)
            : String(format: "%.1f×", speed / 0.45)
        return Button {
            isShowingSpeedPopover.toggle()
        } label: {
            Text(rateLabel)
                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(isShowingSpeedPopover ? palette.canvasText : palette.mutedText)
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(isShowingSpeedPopover ? palette.hoverSurface : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .help(l10n.t("调整播放倍速", "Playback speed"))
        .popover(isPresented: $isShowingSpeedPopover, arrowEdge: .top) {
            speedPopoverContent
        }
    }

    private var speedPopoverContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if usesOriginalAudio {
                HStack(spacing: 6) {
                    ForEach([0.75, 0.9, 1.0, 1.25, 1.5], id: \.self) { rate in
                        let isSelected = abs(audioPlaybackRate - rate) < 0.04
                        Button {
                            audioPlaybackRate = rate
                            audioPlaybackRateInput = String(format: "%.1f", rate)
                        } label: {
                            Text(rate == 0.75 || rate == 1.25 ? String(format: "%.2f×", rate) : String(format: "%.1f×", rate))
                                .font(.caption.weight(isSelected ? .semibold : .medium).monospacedDigit())
                                .foregroundStyle(isSelected ? palette.playButtonText : palette.canvasText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(isSelected ? palette.playButtonFill : palette.hoverSurface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                audioRateControl
            } else {
                speechRateControl
            }
        }
        .padding(14)
        .frame(width: 268)
        .preferredColorScheme(palette.colorScheme)
    }

    private var readingCompletedWordCount: Int {
        min(
            max(0, speech.isSpeaking ? (activeSpokenWordIndex ?? -1) + 1 : Int(pendingReadingWordIndex.rounded())),
            wordCount
        )
    }

    private var estimatedSecondsPerWord: Double {
        let rateMultiplier = max(0.35, speed / 0.45)
        let baseSecondsPerWord = 0.40 / rateMultiplier
        return childMode ? (baseSecondsPerWord + wordPause) : baseSecondsPerWord
    }

    private var estimatedTotalTTSSeconds: Double {
        Double(wordCount) * estimatedSecondsPerWord
    }

    private var estimatedElapsedTTSSeconds: Double {
        Double(readingCompletedWordCount) * estimatedSecondsPerWord
    }

    private func formattedEstimatedTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func pasteFromClipboard() {
        let pasted: String?
#if os(macOS)
        pasted = NSPasteboard.general.string(forType: .string)
#elseif canImport(UIKit)
        pasted = UIPasteboard.general.string
#else
        pasted = nil
#endif
        guard let pasted, !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "剪贴板中没有可粘贴的文本。"
            return
        }
        importedFileName = nil
        discardLoopSelection()
        audio.unload()
        speech.stop()
        selectedWord = nil
        text = EnglishTextFormatter.formatArticle(pasted)
        isEditingText = false
    }

    private func togglePrimaryPlayback() {
        phonicsPlayer.stop()
        if usesOriginalAudio {
            audio.togglePlayback()
        } else if speech.isSpeaking {
            speech.togglePause()
        } else if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if audio.hasAudio { audio.pause() }
            isEditingText = false
            startTextReading()
        }
    }

    private func stepSentence(by delta: Int) {
        guard !readingSentences.isEmpty else { return }
        let current = activeSentenceIndex ?? readingSentences.lastIndex(where: { $0.wordOffset <= readingCompletedWordCount }) ?? 0
        let target = min(max(0, current + delta), readingSentences.count - 1)
        readSentenceFromStart(at: readingSentences[target].wordOffset)
    }

    @ViewBuilder
    private var keyboardShortcutLayer: some View {
        Group {
            Button("") { isShowingPreferences = true }
                .keyboardShortcut(",", modifiers: .command)

            if !isEditingText && !isAudioPlaybackRateFocused && !isShowingPreferences && !isShowingLibrary {
                Button("") { togglePrimaryPlayback() }
                    .keyboardShortcut(.space, modifiers: [])
                Button("") { stepSentence(by: -1) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button("") { stepSentence(by: 1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
            }
        }
        .labelsHidden()
        .opacity(0.001)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    private var readingProgressMaximumIndex: Int {
        max(0, wordCount - 1)
    }

    private var audioTimeSlider: some View {
        Slider(
            value: Binding(
                get: { audio.currentTime },
                set: { audio.seek(to: $0) }
            ),
            in: 0...max(audio.duration, 0.01)
        )
        .disabled(!audio.canControlPlayback)
        .accessibilityLabel(l10n.t("音频播放进度", "Audio playback progress"))
    }

    private var wordProgressSlider: some View {
        let maximumIndex = readingProgressMaximumIndex
        let upperBound = Double(max(maximumIndex, 1))
        return Slider(
            value: Binding(
                get: {
                    let raw: Double
                    if isScrubbingReadingProgress {
                        raw = pendingReadingWordIndex
                    } else if speech.isSpeaking {
                        raw = Double(min(maximumIndex, activeSpokenWordIndex ?? 0))
                    } else {
                        raw = min(Double(maximumIndex), pendingReadingWordIndex)
                    }
                    return min(max(0, raw), upperBound)
                },
                set: { pendingReadingWordIndex = $0 }
            ),
            in: 0...upperBound,
            step: 1,
            onEditingChanged: { isEditing in
                guard wordCount > 1 else { return }
                isScrubbingReadingProgress = isEditing
                if isEditing {
                    pendingReadingWordIndex = Double(min(maximumIndex, activeSpokenWordIndex ?? 0))
                } else if speech.isSpeaking {
                    seekTextReading(to: Int(pendingReadingWordIndex.rounded()))
                }
            }
        )
        .disabled(wordCount <= 1)
        .accessibilityLabel(l10n.t("文章朗读进度", "Article reading progress"))
    }

    private var intensiveListeningMenu: some View {
        Menu {
            Button { audio.skip(by: -15) } label: { Label(l10n.t("后退 15 秒", "Back 15s"), systemImage: "gobackward.15") }
            Button { audio.skip(by: 15) } label: { Label(l10n.t("前进 15 秒", "Forward 15s"), systemImage: "goforward.15") }
            Button {
                if let start = loopStart {
                    if audio.setLoop(start: start, end: audio.currentTime) {
                        loopStart = nil
                        loopHint = nil
                    } else {
                        loopHint = l10n.t("B 点需晚于 A 至少 0.3 秒", "Point B must be at least 0.3s after A")
                    }
                } else {
                    loopStart = audio.currentTime
                    loopHint = nil
                }
            } label: {
                Label(loopStart == nil ? l10n.t("设 A 点", "Set Point A") : l10n.t("设 B 点", "Set Point B"), systemImage: "repeat")
            }
            Divider()
            Button {
                discardLoopSelection()
            } label: {
                Label(l10n.t("清除循环", "Clear Loop"), systemImage: "xmark.circle")
            }
            .disabled(!audio.hasLoop && loopStart == nil)
        } label: {
            Image(systemName: "repeat")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(audio.hasLoop || loopStart != nil ? palette.accent : palette.mutedText)
                .frame(width: 28, height: 28)
                .background(
                    audio.hasLoop || loopStart != nil ? palette.accent.opacity(0.14) : Color.clear,
                    in: Circle()
                )
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(audio.hasLoop ? l10n.t("精听循环中", "A-B loop active") : l10n.t("精听与区间循环", "Intensive listening & A-B loop"))
    }

    private var audioRateControl: some View {
        HStack(spacing: 6) {
            Text(l10n.t("自定义倍率", "Custom Speed"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            TextField(l10n.t("倍率", "Rate"), text: $audioPlaybackRateInput)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 58)
                .focused($isAudioPlaybackRateFocused)
                .onChange(of: audioPlaybackRateInput) { input in
                    updateAudioPlaybackRateInput(input)
                }
                .onChange(of: isAudioPlaybackRateFocused) { isFocused in
                    if !isFocused { commitAudioPlaybackRateInput() }
                }
                .onSubmit { commitAudioPlaybackRateInput() }
                .accessibilityLabel(l10n.t("音频播放倍率，范围 0.1 到 4", "Audio playback speed, from 0.1 to 4"))
            Text("×")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var speechRateControl: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(l10n.t("TTS 语速", "TTS Speed"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.2f×", speed / 0.45))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: $speed, in: 0.18...0.68, step: 0.01)
                .controlSize(.small)
                .tint(palette.accent)
                .accessibilityLabel(l10n.t("语速", "Speech rate"))
                .accessibilityValue(l10n.t(String(format: "%.2f 倍", speed / 0.45), String(format: "%.2f times", speed / 0.45)))
        }
    }

    private var transcriptionStatusPill: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .tint(palette.accent)
            Text(audio.transcriptionStatus ?? l10n.t("正在识别音频文本…", "Transcribing audio…"))
                .font(.callout.weight(.medium))
                .foregroundStyle(palette.canvasText)
                .lineLimit(1)
                .truncationMode(.tail)
            Button(l10n.t("停止", "Stop")) { cancelAudioTranscription() }
                .buttonStyle(.borderless)
                .font(.callout.weight(.semibold))
                .foregroundStyle(palette.accent)
                .accessibilityLabel(l10n.t("停止音频识别", "Stop audio transcription"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: 520)
        .background(.ultraThinMaterial, in: Capsule())
        .background(palette.capsuleSurface, in: Capsule())
        .overlay { Capsule().stroke(palette.accent.opacity(0.35), lineWidth: 1) }
    }

    /// Failure and other finished recognition messages. Hidden once dismissed or after a few seconds.
    private var terminalTranscriptionNotice: String? {
        guard !audio.isTranscribing else { return nil }
        let message = audio.transcriptionStatus?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !message.isEmpty, message != dismissedTranscriptionNotice else { return nil }
        return message
    }

    private func transcriptionNoticePill(_ notice: String) -> some View {
        HStack(spacing: 10) {
            Text(notice)
                .font(.callout)
                .foregroundStyle(palette.canvasText)
                .lineLimit(1)
                .truncationMode(.tail)
            Button(l10n.t("好", "OK")) { dismissedTranscriptionNotice = notice }
                .buttonStyle(.borderless)
                .font(.callout.weight(.semibold))
                .foregroundStyle(palette.accent)
                .accessibilityLabel(l10n.t("关闭识别状态", "Dismiss transcription status"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: 520)
        .background(.ultraThinMaterial, in: Capsule())
        .background(palette.capsuleSurface, in: Capsule())
        .overlay { Capsule().stroke(palette.capsuleBorder, lineWidth: 1) }
        .task(id: notice) {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            dismissedTranscriptionNotice = notice
        }
    }

    private func discardLoopSelection() {
        loopStart = nil
        loopHint = nil
        audio.clearLoop()
    }

    private func applyLiveSettings(debounced: Bool) {
        guard speech.isSpeaking else { return }
        settingsUpdateTask?.cancel()
        let delay: UInt64 = debounced ? 220_000_000 : 0
        settingsUpdateTask = Task { @MainActor in
            if delay > 0 {
                try? await Task.sleep(nanoseconds: delay)
            }
            guard !Task.isCancelled else { return }
            speech.updatePlaybackSettings(
                accent: accent,
                speed: speed,
                wordPause: wordPause,
                voiceIdentifier: selectedVoice
            )
        }
    }

    private func startTextReading() {
        phonicsPlayer.stop()
        if pendingReadingWordIndex.rounded() > 0 {
            seekTextReading(to: Int(pendingReadingWordIndex.rounded()))
        } else {
            speech.speak(
                text,
                accent: accent,
                speed: speed,
                childMode: childMode,
                wordPause: wordPause,
                voiceIdentifier: selectedVoice,
                elevenLabsSettings: elevenLabsSettings,
                deepgramSettings: deepgramSettings
            )
        }
    }

    private func seekTextReading(to wordIndex: Int) {
        phonicsPlayer.stop()
        lastReadingWordIndex = wordIndex
        speech.seek(
            toWordAt: wordIndex,
            in: text,
            accent: accent,
            speed: speed,
            childMode: childMode,
            wordPause: wordPause,
            voiceIdentifier: selectedVoice,
            elevenLabsSettings: elevenLabsSettings,
            deepgramSettings: deepgramSettings
        )
    }

    private var elevenLabsSettings: ElevenLabsSpeechSettings? {
        elevenLabsSpeechConfiguration.settings(for: accent)
    }

    private var deepgramSettings: DeepgramSpeechSettings? {
        elevenLabsSpeechConfiguration.deepgramSettings()
    }

    private func updateAudioPlaybackRateInput(_ input: String) {
        let sanitized = sanitizedAudioPlaybackRateInput(input)
        if sanitized != input {
            audioPlaybackRateInput = sanitized
            return
        }
        guard let rate = Double(sanitized), (0.1...4.0).contains(rate) else { return }
        audioPlaybackRate = rate
    }

    private func commitAudioPlaybackRateInput() {
        let rate = Double(audioPlaybackRateInput) ?? audioPlaybackRate
        audioPlaybackRate = min(4.0, max(0.1, rate))
        audioPlaybackRateInput = String(format: "%.1f", audioPlaybackRate)
    }

    private func sanitizedAudioPlaybackRateInput(_ input: String) -> String {
        var result = ""
        var hasDecimalSeparator = false
        var decimalDigitCount = 0

        for character in input {
            if character.isWholeNumber {
                if hasDecimalSeparator {
                    guard decimalDigitCount < 1 else { continue }
                    result.append(character)
                    decimalDigitCount += 1
                } else {
                    // The allowed range never needs more than one integer digit.
                    guard result.isEmpty, character <= "4" else { continue }
                    result.append(character)
                }
            } else if character == ".", !hasDecimalSeparator {
                if result.isEmpty { result = "0" }
                result.append(character)
                hasDecimalSeparator = true
            }
        }
        return result
    }

    private var selectedVoice: String? {
        selectedVoiceIdentifier.isEmpty ? nil : selectedVoiceIdentifier
    }

    private func toggleChineseTranslation() {
        let enabled = !showsChineseTranslation
        showsChineseTranslation = enabled
        if enabled, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            text = EnglishTextFormatter.formatArticle(text)
            isEditingText = false
        }
    }

    private func loadRecentArticles() {
        guard let data = UserDefaults.standard.data(forKey: "recentReadingArticles"),
              let values = try? JSONDecoder().decode([RecentArticle].self, from: data) else { return }
        recentArticles = values
    }

    private func saveRecentArticle(text: String, position: Int) {
        let content = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }
        let title = content.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).prefix(8).joined(separator: " ")
        let item = RecentArticle(id: content, title: title, text: content, position: position, updatedAt: Date())
        recentArticles.removeAll { $0.id == item.id }
        recentArticles.insert(item, at: 0)
        recentArticles = Array(recentArticles.prefix(12))
        if let data = try? JSONEncoder().encode(recentArticles) {
            UserDefaults.standard.set(data, forKey: "recentReadingArticles")
        }
    }

    private func persistRecentArticles() {
        if recentArticles.isEmpty {
            UserDefaults.standard.removeObject(forKey: "recentReadingArticles")
        } else if let data = try? JSONEncoder().encode(recentArticles) {
            UserDefaults.standard.set(data, forKey: "recentReadingArticles")
        }
    }

    private func deleteRecentArticle(id: String) {
        recentArticles.removeAll { $0.id == id }
        persistRecentArticles()
    }

    private func deleteRecentArticles(at offsets: IndexSet) {
        recentArticles.remove(atOffsets: offsets)
        persistRecentArticles()
    }

    private func clearAllRecentArticles() {
        recentArticles.removeAll()
        persistRecentArticles()
    }

    private var activeSpokenWordIndex: Int? {
        if speech.isSpeaking { return speech.currentSpokenWordIndex }
        return audio.hasAudio && !usesTTSForAudio ? audio.currentSpokenWordIndex : nil
    }

    private func scheduleTranslation(for sourceText: String, immediately: Bool = false) {
        translationTask?.cancel()
        guard showsChineseTranslation else { return }
        let passages = EnglishTextFormatter.sentences(in: sourceText)
        chineseTranslations = [:]
        guard !passages.isEmpty else {
            chineseTranslations = [:]
            translationError = nil
            isTranslating = false
            translationStatus = ""
            return
        }
        translationTask = Task { @MainActor in
            if !immediately { try? await Task.sleep(nanoseconds: 550_000_000) }
            guard !Task.isCancelled else { return }
            isTranslating = true
            translationStatus = l10n.t("正在检查本地中英文语言包…", "Checking on-device translation language packs…")
            translationError = nil
            if #available(macOS 15.0, iOS 18.0, *) {
                appleTranslationPassages = passages
                let requestID = UUID()
                appleTranslationRequestID = requestID
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                guard !Task.isCancelled,
                      appleTranslationRequestID == requestID,
                      isTranslating else { return }
                isTranslating = false
                translationStatus = ""
                translationError = l10n.t("本地翻译等待超时。请确认系统允许下载翻译语言包，然后重试。", "On-device translation timed out. Ensure language packs are allowed to download and retry.")
                return
            }
            isTranslating = false
            translationStatus = ""
            translationError = l10n.t("中文翻译需要 macOS 15 或 iOS 18 的苹果本地翻译功能。", "Chinese translation requires Apple on-device Translation on macOS 15 or iOS 18.")
        }
    }

    @ViewBuilder
    private var appleTranslationRunner: some View {
#if canImport(Translation)
        if #available(macOS 15.0, iOS 18.0, *) {
            AppleTranslationRunner(
                passages: appleTranslationPassages,
                requestID: appleTranslationRequestID,
                status: { requestID, status in
                    guard requestID == appleTranslationRequestID, showsChineseTranslation else { return }
                    translationStatus = status
                },
                completion: { requestID, result in
                guard requestID == appleTranslationRequestID, showsChineseTranslation else { return }
                switch result {
                case .success(let values):
                    chineseTranslations = Dictionary(uniqueKeysWithValues: values.enumerated().map { ($0.offset, $0.element) })
                    translationError = nil
                case .failure(let error):
                    translationError = l10n.t("苹果本地翻译失败：\(error.localizedDescription)", "Apple on-device translation failed: \(error.localizedDescription)")
                }
                isTranslating = false
                translationStatus = ""
            })
            .frame(width: 0, height: 0)
        }
#endif
    }

    private func importFile(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            cancelAudioTranscription()
            let resourceValues = try url.resourceValues(forKeys: [.contentTypeKey, .isDirectoryKey])
            guard resourceValues.isDirectory != true else {
                throw FileImportError.unsupportedFormat
            }

            let contentType = resourceValues.contentType ?? UTType(filenameExtension: url.pathExtension)
            let fileExtension = url.pathExtension.lowercased()
            if contentType?.conforms(to: .audio) == true {
                importedFileName = nil
                usesTTSForAudio = false
                isEditingText = false
                audioTranscriptText = ""
                text = ""
                discardLoopSelection()
                let configuration = localWhisperConfiguration
                let usesLocalWhisper = configuration.localWhisperEnabled
                audio.load(
                    url: url,
                    localeIdentifier: accent.languageCode,
                    playbackRate: Float(audioPlaybackRate),
                    shouldTranscribe: !usesLocalWhisper
                )
                speech.stop()
                selectedWord = nil
                if usesLocalWhisper {
                    audio.beginTranscription(status: l10n.t("正在使用本地高精度转写…", "Transcribing with high-accuracy local model…"))
                    let requestID = localWhisperRequestID
                    localWhisperTask = Task {
                        do {
                            let transcription = try await LocalWhisperService.backend.transcribe(audioURL: url)
                            guard localWhisperRequestID == requestID else { return }
                            audio.apply(transcription: transcription)
                        } catch {
                            guard localWhisperRequestID == requestID, !(error is CancellationError) else { return }
                            audio.startSystemTranscription(url: url, localeIdentifier: accent.languageCode)
                            errorMessage = l10n.t("本地高精度转写失败，已改用系统语音识别。系统结果可能没有精确的逐词同步。\n\n\(transcriptionErrorMessage(error))", "High-accuracy local transcription failed; switched to system speech recognition. System results may lack exact word-level sync.\n\n\(transcriptionErrorMessage(error))")
                        }
                    }
                }
            } else if contentType?.conforms(to: .text) == true || ["txt", "md", "markdown"].contains(fileExtension) {
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                if let content = try? String(contentsOf: url, encoding: .utf8) {
                    text = EnglishTextFormatter.formatArticle(content)
                } else if let content = try? String(contentsOf: url, encoding: .ascii) {
                    text = EnglishTextFormatter.formatArticle(content)
                } else {
                    throw CocoaError(.fileReadInapplicableStringEncoding)
                }
                importedFileName = url.deletingPathExtension().lastPathComponent
                discardLoopSelection()
                audio.unload()
                speech.stop()
                selectedWord = nil
                isEditingText = false
            } else {
                throw FileImportError.unsupportedFormat
            }
        } catch {
            errorMessage = error.localizedDescription.isEmpty ? FileImportError.unsupportedFormat.localizedDescription : error.localizedDescription
        }
    }

    private func cancelAudioTranscription() {
        localWhisperRequestID = UUID()
        localWhisperTask?.cancel()
        localWhisperTask = nil
        audio.cancelTranscription()
    }

    private func transcriptionErrorMessage(_ error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut: return l10n.t("请求超时，请检查服务地址和网络。", "Request timed out. Check the service URL and network connection.")
            case .cannotConnectToHost, .cannotFindHost, .notConnectedToInternet:
                return l10n.t("无法连接服务，请检查服务地址和网络。", "Unable to connect to the service. Check the service URL and network connection.")
            default: break
            }
        }
        let message = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        return message.isEmpty ? l10n.t("本地高精度转写未返回详细错误，请检查内置模型资源。", "Local transcription returned no details. Check the bundled model resources.") : message
    }
}

#if canImport(Translation)
@available(macOS 15.0, iOS 18.0, *)
private struct AppleTranslationRunner: View {
    let passages: [String]
    let requestID: UUID
    let status: (UUID, String) -> Void
    let completion: (UUID, Result<[String], Error>) -> Void
    @State private var configuration: TranslationSession.Configuration?

    var body: some View {
        Color.clear
            .task(id: requestID) {
                guard !passages.isEmpty else { return }
                status(requestID, L10n.t("正在准备本地翻译语言包…", "Preparing on-device translation packs…"))
                if configuration == nil {
                    configuration = TranslationSession.Configuration(
                        source: Locale.Language(identifier: "en"),
                        target: Locale.Language(identifier: "zh-Hans")
                    )
                } else {
                    configuration?.invalidate()
                }
            }
            .translationTask(configuration) { session in
                let activeRequestID = requestID
                do {
                    status(activeRequestID, L10n.t("正在检查并下载所需语言包…", "Checking and downloading language packs…"))
                    try await session.prepareTranslation()
                    guard !Task.isCancelled else { return }
                    status(activeRequestID, L10n.t("语言包已就绪，正在翻译中文…", "Language packs ready, translating to Chinese…"))
                    let requests = passages.enumerated().map {
                        TranslationSession.Request(sourceText: $0.element, clientIdentifier: String($0.offset))
                    }
                    let responses = try await session.translations(from: requests)
                    let ordered = responses.sorted {
                        Int($0.clientIdentifier ?? "0") ?? 0 < Int($1.clientIdentifier ?? "0") ?? 0
                    }
                    completion(activeRequestID, .success(ordered.map(\.targetText)))
                } catch {
                    completion(activeRequestID, .failure(error))
                }
            }
    }
}
#endif

enum ReaderThemeMode: String, CaseIterable {
    case warm
    case pure
    case matcha
    case sepia
    case midnight
    case nord
    case espresso
    case oled

    var title: String {
        switch self {
        case .warm: return L10n.t("温润纸感", "Warm Paper")
        case .pure: return L10n.t("纯净极简白", "Pure White")
        case .matcha: return L10n.t("护眼豆沙绿", "Matcha Green")
        case .sepia: return L10n.t("复古书页", "Vintage Sepia")
        case .midnight: return L10n.t("深空夜读", "Midnight")
        case .nord: return L10n.t("北欧冷灰", "Nord Frost")
        case .espresso: return L10n.t("暖咖书房", "Espresso")
        case .oled: return L10n.t("纯黑墨夜", "Pure Black")
        }
    }

    var shortTitle: String {
        switch self {
        case .warm: return L10n.t("纸感", "Warm")
        case .pure: return L10n.t("纯白", "Pure")
        case .matcha: return L10n.t("豆沙绿", "Matcha")
        case .sepia: return L10n.t("复古", "Sepia")
        case .midnight: return L10n.t("深空", "Night")
        case .nord: return L10n.t("北欧", "Nord")
        case .espresso: return L10n.t("暖咖", "Coffee")
        case .oled: return L10n.t("纯黑", "OLED")
        }
    }

    var description: String {
        switch self {
        case .warm: return L10n.t("柔和暖米白纸面与温润暖光高亮，适合长时间专注阅读。", "Soft warm paper canvas with gentle amber highlight for comfortable long-form reading.")
        case .pure: return L10n.t("干净通透的纯白画布与克制系统蓝点缀，清爽零干扰。", "Crisp pure white canvas with subtle system blue accents for distraction-free focus.")
        case .matcha: return L10n.t("低饱和淡青绿护眼底色搭配森林绿点缀，久读不易视觉疲劳。", "Low-saturation sage green canvas with forest accents to reduce eye strain.")
        case .sepia: return L10n.t("经典复古羊皮纸色调与温润棕墨文字，还原纸质书质感。", "Classic parchment tones with warm sepia ink evoking printed books.")
        case .midnight: return L10n.t("低饱和深石墨夜读画布与柔和薄荷高亮，保护夜间视力。", "Low-saturation dark graphite canvas with soft mint highlight for comfortable night reading.")
        case .nord: return L10n.t("经典北欧冷灰蓝暗色与冰川蓝高亮，柔和克制、层次清晰。", "Cool Nordic slate canvas with glacier blue accents for calm clarity.")
        case .espresso: return L10n.t("深烘焙暖褐暗底与琥珀金高亮，减少夜间蓝光刺激。", "Deep roast brown canvas with amber gold highlights to reduce night blue light.")
        case .oled: return L10n.t("纯粹深黑背景与柔白文字，高对比度且更适合暗室与 OLED 屏幕。", "True black background with soft white text ideal for dark rooms and OLED displays.")
        }
    }

    static func normalized(_ rawValue: String) -> ReaderThemeMode {
        if let direct = ReaderThemeMode(rawValue: rawValue) {
            return direct
        }
        if rawValue == "black" {
            return .midnight
        }
        return .warm
    }
}

struct ReaderThemePalette {
    let colorScheme: ColorScheme
    let bgTop: Color
    let bgBottom: Color
    let canvasText: Color
    let secondaryText: Color
    let mutedText: Color
    let accent: Color
    let currentWordBackground: Color
    let currentWordText: Color
    let userHighlightBackground: Color
    let capsuleSurface: Color
    let capsuleBorder: Color
    let capsuleShadow: Color
    let playButtonFill: Color
    let playButtonText: Color
    let hoverSurface: Color

    static func palette(for rawValue: String) -> ReaderThemePalette {
        switch ReaderThemeMode.normalized(rawValue) {
        case .warm:
            return ReaderThemePalette(
                colorScheme: .light,
                bgTop: Color(red: 0.992, green: 0.984, blue: 0.969),
                bgBottom: Color(red: 0.969, green: 0.949, blue: 0.914),
                canvasText: Color(red: 0.122, green: 0.110, blue: 0.090),
                secondaryText: Color(red: 0.361, green: 0.322, blue: 0.267).opacity(0.80),
                mutedText: Color(red: 0.361, green: 0.322, blue: 0.267).opacity(0.56),
                accent: Color(red: 0.769, green: 0.408, blue: 0.208),
                currentWordBackground: Color(red: 0.922, green: 0.682, blue: 0.361).opacity(0.32),
                currentWordText: Color(red: 0.302, green: 0.141, blue: 0.031),
                userHighlightBackground: Color(red: 0.922, green: 0.745, blue: 0.345).opacity(0.26),
                capsuleSurface: Color(red: 1.00, green: 0.992, blue: 0.976).opacity(0.84),
                capsuleBorder: Color(red: 0.196, green: 0.157, blue: 0.102).opacity(0.09),
                capsuleShadow: Color(red: 0.176, green: 0.133, blue: 0.071).opacity(0.11),
                playButtonFill: Color(red: 0.141, green: 0.125, blue: 0.102),
                playButtonText: Color(red: 0.984, green: 0.973, blue: 0.953),
                hoverSurface: Color(red: 0.176, green: 0.133, blue: 0.071).opacity(0.06)
            )
        case .pure:
            return ReaderThemePalette(
                colorScheme: .light,
                bgTop: Color.white,
                bgBottom: Color(red: 0.980, green: 0.980, blue: 0.984),
                canvasText: Color(red: 0.067, green: 0.075, blue: 0.094),
                secondaryText: Color(red: 0.322, green: 0.353, blue: 0.412).opacity(0.82),
                mutedText: Color(red: 0.322, green: 0.353, blue: 0.412).opacity(0.58),
                accent: Color(red: 0.145, green: 0.388, blue: 0.922),
                currentWordBackground: Color(red: 0.145, green: 0.388, blue: 0.922).opacity(0.14),
                currentWordText: Color(red: 0.114, green: 0.306, blue: 0.847),
                userHighlightBackground: Color(red: 0.980, green: 0.800, blue: 0.082).opacity(0.24),
                capsuleSurface: Color.white.opacity(0.86),
                capsuleBorder: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.08),
                capsuleShadow: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.09),
                playButtonFill: Color(red: 0.067, green: 0.075, blue: 0.094),
                playButtonText: Color.white,
                hoverSurface: Color(red: 0.059, green: 0.090, blue: 0.165).opacity(0.055)
            )
        case .matcha:
            return ReaderThemePalette(
                colorScheme: .light,
                bgTop: Color(red: 0.933, green: 0.961, blue: 0.933),
                bgBottom: Color(red: 0.890, green: 0.929, blue: 0.894),
                canvasText: Color(red: 0.098, green: 0.149, blue: 0.114),
                secondaryText: Color(red: 0.235, green: 0.341, blue: 0.267).opacity(0.82),
                mutedText: Color(red: 0.235, green: 0.341, blue: 0.267).opacity(0.58),
                accent: Color(red: 0.184, green: 0.498, blue: 0.322),
                currentWordBackground: Color(red: 0.251, green: 0.635, blue: 0.412).opacity(0.22),
                currentWordText: Color(red: 0.075, green: 0.294, blue: 0.173),
                userHighlightBackground: Color(red: 0.855, green: 0.773, blue: 0.310).opacity(0.28),
                capsuleSurface: Color(red: 0.961, green: 0.980, blue: 0.961).opacity(0.88),
                capsuleBorder: Color(red: 0.118, green: 0.247, blue: 0.157).opacity(0.11),
                capsuleShadow: Color(red: 0.098, green: 0.204, blue: 0.129).opacity(0.10),
                playButtonFill: Color(red: 0.129, green: 0.259, blue: 0.180),
                playButtonText: Color(red: 0.953, green: 0.980, blue: 0.957),
                hoverSurface: Color(red: 0.129, green: 0.259, blue: 0.180).opacity(0.07)
            )
        case .sepia:
            return ReaderThemePalette(
                colorScheme: .light,
                bgTop: Color(red: 0.957, green: 0.918, blue: 0.835),
                bgBottom: Color(red: 0.918, green: 0.859, blue: 0.753),
                canvasText: Color(red: 0.204, green: 0.145, blue: 0.086),
                secondaryText: Color(red: 0.412, green: 0.314, blue: 0.212).opacity(0.84),
                mutedText: Color(red: 0.412, green: 0.314, blue: 0.212).opacity(0.60),
                accent: Color(red: 0.659, green: 0.322, blue: 0.122),
                currentWordBackground: Color(red: 0.824, green: 0.541, blue: 0.220).opacity(0.28),
                currentWordText: Color(red: 0.345, green: 0.141, blue: 0.020),
                userHighlightBackground: Color(red: 0.878, green: 0.678, blue: 0.255).opacity(0.30),
                capsuleSurface: Color(red: 0.976, green: 0.945, blue: 0.882).opacity(0.88),
                capsuleBorder: Color(red: 0.294, green: 0.204, blue: 0.110).opacity(0.13),
                capsuleShadow: Color(red: 0.247, green: 0.165, blue: 0.078).opacity(0.13),
                playButtonFill: Color(red: 0.247, green: 0.169, blue: 0.098),
                playButtonText: Color(red: 0.973, green: 0.937, blue: 0.871),
                hoverSurface: Color(red: 0.247, green: 0.169, blue: 0.098).opacity(0.075)
            )
        case .midnight:
            return ReaderThemePalette(
                colorScheme: .dark,
                bgTop: Color(red: 0.094, green: 0.106, blue: 0.133),
                bgBottom: Color(red: 0.067, green: 0.075, blue: 0.090),
                canvasText: Color(red: 0.929, green: 0.941, blue: 0.957),
                secondaryText: Color(red: 0.620, green: 0.659, blue: 0.722).opacity(0.76),
                mutedText: Color(red: 0.620, green: 0.659, blue: 0.722).opacity(0.54),
                accent: Color(red: 0.369, green: 0.918, blue: 0.831),
                currentWordBackground: Color(red: 0.369, green: 0.918, blue: 0.831).opacity(0.20),
                currentWordText: Color(red: 0.600, green: 0.965, blue: 0.894),
                userHighlightBackground: Color(red: 0.922, green: 0.753, blue: 0.380).opacity(0.24),
                capsuleSurface: Color(red: 0.114, green: 0.125, blue: 0.157).opacity(0.86),
                capsuleBorder: Color.white.opacity(0.10),
                capsuleShadow: Color.black.opacity(0.45),
                playButtonFill: Color(red: 0.929, green: 0.941, blue: 0.957),
                playButtonText: Color(red: 0.071, green: 0.078, blue: 0.094),
                hoverSurface: Color.white.opacity(0.08)
            )
        case .nord:
            return ReaderThemePalette(
                colorScheme: .dark,
                bgTop: Color(red: 0.180, green: 0.204, blue: 0.251),
                bgBottom: Color(red: 0.141, green: 0.161, blue: 0.200),
                canvasText: Color(red: 0.925, green: 0.937, blue: 0.957),
                secondaryText: Color(red: 0.729, green: 0.773, blue: 0.847).opacity(0.78),
                mutedText: Color(red: 0.729, green: 0.773, blue: 0.847).opacity(0.55),
                accent: Color(red: 0.533, green: 0.753, blue: 0.816),
                currentWordBackground: Color(red: 0.533, green: 0.753, blue: 0.816).opacity(0.24),
                currentWordText: Color(red: 0.761, green: 0.902, blue: 0.945),
                userHighlightBackground: Color(red: 0.922, green: 0.796, blue: 0.545).opacity(0.24),
                capsuleSurface: Color(red: 0.212, green: 0.239, blue: 0.294).opacity(0.88),
                capsuleBorder: Color(red: 0.847, green: 0.871, blue: 0.914).opacity(0.12),
                capsuleShadow: Color.black.opacity(0.42),
                playButtonFill: Color(red: 0.533, green: 0.753, blue: 0.816),
                playButtonText: Color(red: 0.118, green: 0.137, blue: 0.173),
                hoverSurface: Color.white.opacity(0.08)
            )
        case .espresso:
            return ReaderThemePalette(
                colorScheme: .dark,
                bgTop: Color(red: 0.122, green: 0.102, blue: 0.086),
                bgBottom: Color(red: 0.090, green: 0.075, blue: 0.063),
                canvasText: Color(red: 0.941, green: 0.902, blue: 0.847),
                secondaryText: Color(red: 0.769, green: 0.690, blue: 0.600).opacity(0.78),
                mutedText: Color(red: 0.769, green: 0.690, blue: 0.600).opacity(0.54),
                accent: Color(red: 0.910, green: 0.659, blue: 0.365),
                currentWordBackground: Color(red: 0.910, green: 0.659, blue: 0.365).opacity(0.24),
                currentWordText: Color(red: 0.988, green: 0.835, blue: 0.620),
                userHighlightBackground: Color(red: 0.859, green: 0.647, blue: 0.310).opacity(0.24),
                capsuleSurface: Color(red: 0.157, green: 0.133, blue: 0.114).opacity(0.88),
                capsuleBorder: Color(red: 0.941, green: 0.878, blue: 0.788).opacity(0.11),
                capsuleShadow: Color.black.opacity(0.50),
                playButtonFill: Color(red: 0.941, green: 0.902, blue: 0.847),
                playButtonText: Color(red: 0.102, green: 0.082, blue: 0.067),
                hoverSurface: Color(red: 0.941, green: 0.878, blue: 0.788).opacity(0.08)
            )
        case .oled:
            return ReaderThemePalette(
                colorScheme: .dark,
                bgTop: Color.black,
                bgBottom: Color(red: 0.031, green: 0.031, blue: 0.039),
                canvasText: Color(red: 0.937, green: 0.941, blue: 0.953),
                secondaryText: Color(red: 0.667, green: 0.678, blue: 0.710).opacity(0.80),
                mutedText: Color(red: 0.667, green: 0.678, blue: 0.710).opacity(0.56),
                accent: Color(red: 0.647, green: 0.706, blue: 0.988),
                currentWordBackground: Color(red: 0.647, green: 0.706, blue: 0.988).opacity(0.24),
                currentWordText: Color(red: 0.824, green: 0.859, blue: 1.0),
                userHighlightBackground: Color(red: 0.953, green: 0.784, blue: 0.365).opacity(0.24),
                capsuleSurface: Color(red: 0.075, green: 0.078, blue: 0.094).opacity(0.92),
                capsuleBorder: Color.white.opacity(0.12),
                capsuleShadow: Color.black.opacity(0.65),
                playButtonFill: Color.white,
                playButtonText: Color.black,
                hoverSurface: Color.white.opacity(0.09)
            )
        }
    }
}

enum ReaderTheme {
    private static var currentMode: ReaderThemeMode {
        ReaderThemeMode.normalized(UserDefaults.standard.string(forKey: "readalongTheme") ?? ReaderThemeMode.warm.rawValue)
    }

    private static var currentPalette: ReaderThemePalette {
        ReaderThemePalette.palette(for: currentMode.rawValue)
    }

    static var isBlackTheme: Bool {
        currentPalette.colorScheme == .dark
    }

    static func setMode(_ rawValue: String) {
        UserDefaults.standard.set(ReaderThemeMode.normalized(rawValue).rawValue, forKey: "readalongTheme")
    }

    static var primary: Color { currentPalette.accent }
    static var canvasText: Color { currentPalette.canvasText }
    static var border: Color { currentPalette.capsuleBorder }
    static var brandSurface: Color { currentPalette.hoverSurface }
    static var badgeSurface: Color { currentPalette.accent.opacity(0.14) }
}

struct ReaderCanvasBackground: View {
    var themeMode: String

    private var palette: ReaderThemePalette {
        ReaderThemePalette.palette(for: themeMode)
    }

    var body: some View {
        LinearGradient(
            colors: [palette.bgTop, palette.bgBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct ReaderFilledButtonStyle: ButtonStyle {
    var isBlackTheme = false
    var isProminent = false
    var color: Color? = nil
    var foregroundColor: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        let palette = ReaderThemePalette.palette(for: UserDefaults.standard.string(forKey: "readalongTheme") ?? ReaderThemeMode.warm.rawValue)
        let fill = color ?? (isProminent ? palette.playButtonFill : palette.accent)
        let text = foregroundColor ?? (isProminent ? palette.playButtonText : (palette.colorScheme == .dark ? palette.playButtonText : .white))
        configuration.label
            .fixedSize(horizontal: true, vertical: false)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(text)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(fill.opacity(configuration.isPressed ? 0.78 : 0.96), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct ReaderOutlinedButtonStyle: ButtonStyle {
    var isBlackTheme = false

    func makeBody(configuration: Configuration) -> some View {
        let palette = ReaderThemePalette.palette(for: UserDefaults.standard.string(forKey: "readalongTheme") ?? ReaderThemeMode.warm.rawValue)
        configuration.label
            .fixedSize(horizontal: true, vertical: false)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(palette.canvasText)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(palette.hoverSurface.opacity(configuration.isPressed ? 1.5 : 1.0), in: Capsule())
            .overlay {
                Capsule()
                    .stroke(palette.capsuleBorder, lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private enum FileImportError: LocalizedError {
    case unsupportedFormat

    var errorDescription: String? {
        L10n.t("无法识别该文件格式。请上传文本或 Markdown 文件（.txt、.md、.markdown），或音频文件（如 .mp3、.m4a、.wav）。", "Unsupported file format. Please choose a text or Markdown file (.txt, .md, .markdown), or an audio file (such as .mp3, .m4a, .wav).")
    }
}

private struct WordSelection: Identifiable {
    let id: String
    let word: String
    /// Playback ownership is per popover presentation, not per token slot: reopening
    /// the same token before its previous dismissal animation completes must not reuse
    /// the old popover's ownership token.
    let playbackOwnerID = UUID()
}

private struct ReadingSentence {
    let tokens: [ReadingToken]
    let wordOffset: Int
}

private struct ReadingToken {
    let display: String
    let lookupWord: String?

    init(_ value: String) {
        let displayText = value + " "
        display = displayText
        let allowed = CharacterSet.letters.union(CharacterSet(charactersIn: "'-’"))
        let cleaned = displayText.unicodeScalars.filter { allowed.contains($0) }
        let word = String(String.UnicodeScalarView(cleaned)).trimmingCharacters(in: CharacterSet(charactersIn: "'-’"))
        lookupWord = word.range(of: "^[A-Za-z]+(?:['’-][A-Za-z]+)*$", options: .regularExpression) == nil ? nil : word
    }
}

private struct RecentArticle: Identifiable, Codable {
    let id: String
    let title: String
    let text: String
    let position: Int
    let updatedAt: Date
}

private struct AdaptiveReaderMetrics {
    let containerSize: CGSize
    let displayScale: CGFloat

    var containerWidth: CGFloat { containerSize.width }
    var containerHeight: CGFloat { containerSize.height }

    /// Pixel-aligned 1-physical-pixel border on 1x (1.0pt), 2x Retina (0.5pt),
    /// and 3x Super Retina (0.33pt) displays.
    var hairlineWidth: CGFloat {
        1.0 / max(1.0, displayScale)
    }

    /// Content column width scales across iPhone (<560), iPad (560-960),
    /// 14-16" laptops & 1080p/2K (960-1440), and 27"+ 4K/5K displays (1440+).
    /// On 1x non-Retina or dense scaled displays, keeps slightly tighter cap for legibility.
    var contentMaxWidth: CGFloat {
        let highResUpperCap: CGFloat = displayScale >= 2.0 ? 1420 : 1240
        switch containerWidth {
        case ..<560:
            return containerWidth
        case 560..<960:
            return containerWidth * 0.88
        case 960..<1440:
            return containerWidth * 0.82
        default:
            return min(containerWidth * 0.78, highResUpperCap)
        }
    }

    var contentHorizontalPadding: CGFloat {
        switch containerWidth {
        case ..<560: return 14
        case 560..<960: return 28
        case 960..<1440: return 40
        default: return 52
        }
    }

    var contentTopPadding: CGFloat {
        if containerHeight < 620 { return 12 }
        return containerWidth < 560 ? 16 : 24
    }

    var contentBottomPadding: CGFloat {
        dockHeight + dockBottomMargin + (containerHeight < 620 ? 32 : 44)
    }

    var sentenceButtonSize: CGFloat {
        containerWidth < 560 ? 20 : 22
    }

    var sentenceGutterSpacing: CGFloat {
        containerWidth < 560 ? 6 : 8
    }

    var sentenceGutterWidth: CGFloat {
        sentenceButtonSize + sentenceGutterSpacing
    }

    var titleSizeDelta: Double {
        if containerWidth < 560 { return 3 }
        if containerWidth >= 1440 { return 6 }
        return 5
    }

    /// Show a subtle paper-page card on laptop & desktop widths (>= 960pt);
    /// drop the frame on phones and narrow iPad splits to maximize reading area.
    var usesPaperCard: Bool {
        containerWidth >= 960
    }

    var paperCardCornerRadius: CGFloat {
        containerWidth >= 1440 ? 20 : 16
    }

    var dockHeight: CGFloat {
        containerHeight < 620 ? 46 : 52
    }

    var dockMaxWidth: CGFloat {
        switch containerWidth {
        case ..<560:
            return max(280, containerWidth - 24)
        case 560..<960:
            return min(containerWidth * 0.72, 520)
        case 960..<1440:
            return min(containerWidth * 0.50, 580)
        default:
            return min(containerWidth * 0.42, 660)
        }
    }

    var dockHorizontalMargin: CGFloat {
        containerWidth < 560 ? 12 : 20
    }

    var dockBottomMargin: CGFloat {
        if containerHeight < 620 { return 12 }
        return containerWidth < 560 ? 14 : 20
    }
}
