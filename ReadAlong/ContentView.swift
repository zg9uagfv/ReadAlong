import SwiftUI
import UniformTypeIdentifiers
#if canImport(Translation)
import Translation
#endif

struct ContentView: View {
    @StateObject private var speech = SpeechController()
    @StateObject private var audio = AudioPlaybackController()
    @StateObject private var localWhisperConfiguration = LocalWhisperConfiguration()
    @StateObject private var elevenLabsSpeechConfiguration = ElevenLabsSpeechConfiguration()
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
    @State private var audioTranscriptText = ""
    @State private var selectedWord: WordSelection?
    @State private var isScrubbingReadingProgress = false
    @State private var pendingReadingWordIndex = 0.0
    @State private var usesTTSForAudio = false
    @State private var audioPlaybackRate = 1.0
    @State private var audioPlaybackRateInput = "1.0"
    @State private var recentArticles: [RecentArticle] = []
    @State private var isShowingLibrary = false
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
        ZStack(alignment: .bottom) {
            ReaderCanvasBackground(themeMode: themeMode)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if isEditingText {
                    editor
                } else {
                    readingView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if showsPlaybackBar && !isEditingText {
                floatingPlaybackDock
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onChange(of: accent) { _ in
            if !EnglishVoiceOption.available(for: accent).contains(where: { $0.identifier == selectedVoiceIdentifier }) {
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
        .onChange(of: usesTTSForAudio) { _ in
            commitAudioPlaybackRateInput()
            isAudioPlaybackRateFocused = false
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
        .onAppear {
            let normalized = ReaderThemeMode.normalized(themeMode).rawValue
            if normalized != themeMode {
                themeMode = normalized
            }
            ReaderTheme.setMode(normalized)
            loadRecentArticles()
            speed = savedReadingSpeed
            guard text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !lastReadingArticleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            text = lastReadingArticleText
            pendingReadingWordIndex = Double(lastReadingWordIndex)
            isEditingText = false
        }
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
                List(recentArticles) { item in
                    Button {
                        text = item.text
                        pendingReadingWordIndex = Double(item.position)
                        isEditingText = false
                        isShowingLibrary = false
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).lineLimit(1)
                            let dateText = item.updatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(l10n.locale))
                            Text(l10n.t("第 \(item.position + 1) 个词继续 · \(dateText)", "Resume at word \(item.position + 1) · \(dateText)"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .navigationTitle(l10n.t("最近阅读", "Recent Reading"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(l10n.t("关闭", "Close")) { isShowingLibrary = false }
                    }
                }
            }
            .frame(minWidth: 440, minHeight: 360)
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
            }

            Menu {
                Button {
                    if isEditingText {
                        text = EnglishTextFormatter.formatArticle(text)
                    }
                    isEditingText.toggle()
                } label: {
                    Label(isEditingText ? l10n.t("进入阅读", "Reading View") : l10n.t("编辑文本", "Edit Text"), systemImage: isEditingText ? "book" : "square.and.pencil")
                }

                Button { isImporting = true } label: {
                    Label(l10n.t("导入文件或音频…", "Import File or Audio…"), systemImage: "doc.badge.plus")
                }

                Button {
                    text = EnglishTextFormatter.formatArticle(text)
                } label: {
                    Label(l10n.t("自动排版", "Auto Format"), systemImage: "text.alignleft")
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Divider()

                Button { isShowingLibrary = true } label: {
                    Label(l10n.t("最近阅读", "Recent Reading"), systemImage: "clock.arrow.circlepath")
                }
            } label: {
                Image(systemName: isEditingText ? "doc.badge.plus" : "square.and.pencil")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.mutedText)
                    .frame(width: 30, height: 30)
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(l10n.t("编辑文本或导入文件", "Edit text or import file"))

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
            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.t("外观", "Appearance"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(ReaderThemeMode.allCases, id: \.rawValue) { mode in
                        let isSelected = ReaderThemeMode.normalized(themeMode) == mode
                        Button {
                            themeMode = mode.rawValue
                            ReaderTheme.setMode(mode.rawValue)
                        } label: {
                            Text(mode.shortTitle)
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

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .font(.system(size: fontSize, design: fontStyle.design))
                .foregroundStyle(palette.canvasText)
                .lineSpacing(max(6, fontSize * 0.32))
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .scrollContentBackground(.hidden)
                .frame(maxWidth: 660, maxHeight: .infinity)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(l10n.t("开始一段英语阅读", "Start Reading English"))
                        .font(.system(size: 22, weight: .semibold, design: fontStyle.design))
                        .foregroundStyle(palette.canvasText)
                    Text(l10n.t("粘贴英文内容，或点击右上角导入文本与音频文件。", "Paste English text here, or import a text or audio file from the top right."))
                        .font(.callout)
                        .foregroundStyle(palette.secondaryText)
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
                    .padding(.top, 4)
                }
                .padding(.horizontal, 30)
                .padding(.top, 26)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .top)
                .allowsHitTesting(true)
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

    private var readingView: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                readingContent
            }
            .onChange(of: activeSpokenWordIndex) { index in
                guard let index else { return }
                guard index % 12 == 0 || readingSentences.contains(where: { $0.wordOffset == index }) else { return }
                withAnimation(.easeInOut(duration: 0.30)) {
                    proxy.scrollTo("spoken-word-\(index)", anchor: .center)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var readingContent: some View {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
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
            let focusedSentence = activeSentenceIndex
            LazyVStack(alignment: .leading, spacing: max(20, fontSize * 0.95)) {
                ForEach(readingSentences.indices, id: \.self) { sentenceIndex in
                    let sentence = readingSentences[sentenceIndex]
                    let tokens = sentence.tokens
                    let isFocused = focusedSentence == nil || focusedSentence == sentenceIndex
                    let isHovered = hoveredSentenceIndex == sentenceIndex
                    let sentenceOpacity: Double = isFocused ? 1.0 : (isHovered ? 0.82 : 0.36)

                    VStack(alignment: .leading, spacing: 6) {
                        WrappingLayout(spacing: max(3, fontSize * 0.14)) {
                            ForEach(tokens.indices, id: \.self) { tokenIndex in
                                readingTokenView(
                                    tokens[tokenIndex],
                                    id: "\(sentenceIndex)-\(tokenIndex)",
                                    wordIndex: sentence.wordOffset + tokenIndex,
                                    isSentenceStart: tokenIndex == 0,
                                    isTitleSentence: sentenceIndex == 0 && tokens.count <= 8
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
                    .opacity(sentenceOpacity)
                    .animation(.easeInOut(duration: 0.26), value: sentenceOpacity)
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
            .padding(.top, 28)
            .padding(.bottom, 116)
            .padding(.horizontal, 36)
            .frame(maxWidth: 620, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private func readingTokenView(
        _ token: ReadingToken,
        id: String,
        wordIndex: Int,
        isSentenceStart: Bool,
        isTitleSentence: Bool = false
    ) -> some View {
        let word = token.lookupWord
        let isCurrentlySpoken = activeSpokenWordIndex == wordIndex
        let isUserHighlighted = highlightedTokens.contains(id)
        let effectiveFontSize = isTitleSentence ? min(32, fontSize + 4) : fontSize
        return Text(token.display)
            .font(.system(size: effectiveFontSize, weight: isTitleSentence ? .semibold : .regular, design: fontStyle.design))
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
            .gesture(
                TapGesture(count: 2)
                    .exclusively(before: TapGesture(count: 1))
                    .onEnded { gesture in
                        switch gesture {
                        case .first(_):
                            // 双击始终是查词，包括句首的第一个单词。
                            guard let word else { return }
                            selectedWord = WordSelection(id: id, word: word)
                        case .second(_):
                            // 单击句首：从本句开头朗读并同步进度条；
                            // 单击其他单词：切换高亮。
                            if isSentenceStart {
                                readSentenceFromStart(at: wordIndex)
                            } else {
                                guard word != nil else { return }
                                if highlightedTokens.contains(id) {
                                    highlightedTokens.remove(id)
                                } else {
                                    highlightedTokens.insert(id)
                                }
                            }
                        }
                    }
            )
            .popover(item: wordSelectionBinding(for: id), arrowEdge: .bottom) { selection in
                WordDetailView(word: selection.word, accent: accent) {
                    speech.speakWord(selection.word, accent: accent, voiceIdentifier: selectedVoice, elevenLabsSettings: elevenLabsSettings, deepgramSettings: deepgramSettings)
                }
            }
            .help(tokenHelp(isSentenceStart: isSentenceStart, canLookUp: word != nil))
    }

    private func tokenHelp(isSentenceStart: Bool, canLookUp: Bool) -> String {
        guard canLookUp || isSentenceStart else { return "" }
        if isSentenceStart {
            return canLookUp
                ? l10n.t("单击从本句开头朗读，双击查看音标和词义", "Click to read from start of sentence, double-click for definition")
                : l10n.t("单击从本句开头朗读", "Click to read from start of sentence")
        }
        return l10n.t("双击查看音标和词义，单击高亮", "Double-click for definition, click to highlight")
    }

    /// 单击句首单词：从该句的第一个词开始（或跳转继续）朗读，并把进度条同步到句首。
    private func readSentenceFromStart(at wordIndex: Int) {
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

    private var floatingPlaybackDock: some View {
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

                speedPillButton
            }
            .padding(.leading, 8)
            .padding(.trailing, 12)
            .frame(height: 52)
            .frame(maxWidth: 440)
            .background(.ultraThinMaterial, in: Capsule())
            .background(palette.capsuleSurface, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(palette.capsuleBorder, lineWidth: 1)
            }
            .shadow(color: palette.capsuleShadow, radius: 18, y: 8)
        }
    }

    private var capsulePlayButton: some View {
        Button {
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
            Text(usesOriginalAudio ? audio.formattedTime(audio.currentTime) : "\(readingCompletedWordCount)")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(palette.mutedText)
                .frame(minWidth: usesOriginalAudio ? 34 : 20, alignment: .trailing)

            Group {
                if usesOriginalAudio {
                    audioTimeSlider
                } else {
                    wordProgressSlider
                }
            }
            .controlSize(.mini)
            .tint(palette.accent)

            Text(usesOriginalAudio ? audio.formattedTime(audio.duration) : "\(wordCount)")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(palette.mutedText)
                .frame(minWidth: usesOriginalAudio ? 34 : 20, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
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
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text(audio.transcriptionStatus ?? l10n.t("正在识别音频文本…", "Transcribing audio…"))
                .font(.caption)
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
                .truncationMode(.tail)
            Button(l10n.t("停止", "Stop")) { cancelAudioTranscription() }
                .buttonStyle(.borderless)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.accent)
                .accessibilityLabel(l10n.t("停止音频识别", "Stop audio transcription"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: 520)
        .background(.ultraThinMaterial, in: Capsule())
        .background(palette.capsuleSurface, in: Capsule())
        .overlay { Capsule().stroke(palette.capsuleBorder, lineWidth: 1) }
    }

    /// Failure and other finished recognition messages. Hidden once dismissed or after a few seconds.
    private var terminalTranscriptionNotice: String? {
        guard !audio.isTranscribing else { return nil }
        let message = audio.transcriptionStatus?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !message.isEmpty, message != dismissedTranscriptionNotice else { return nil }
        return message
    }

    private func transcriptionNoticePill(_ notice: String) -> some View {
        HStack(spacing: 8) {
            Text(notice)
                .font(.caption)
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
                .truncationMode(.tail)
            Button(l10n.t("好", "OK")) { dismissedTranscriptionNotice = notice }
                .buttonStyle(.borderless)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.accent)
                .accessibilityLabel(l10n.t("关闭识别状态", "Dismiss transcription status"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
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
                discardLoopSelection()
                audio.unload()
                speech.stop()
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
    case midnight

    var title: String {
        switch self {
        case .warm: return L10n.t("温润纸感", "Warm Paper")
        case .pure: return L10n.t("纯净极简白", "Pure White")
        case .midnight: return L10n.t("深空夜读", "Midnight")
        }
    }

    var shortTitle: String {
        switch self {
        case .warm: return L10n.t("纸感", "Warm")
        case .pure: return L10n.t("纯白", "Pure")
        case .midnight: return L10n.t("深空", "Night")
        }
    }

    var description: String {
        switch self {
        case .warm: return L10n.t("柔和暖米白纸面与温润暖光高亮，适合长时间专注阅读。", "Soft warm paper canvas with gentle amber highlight for comfortable long-form reading.")
        case .pure: return L10n.t("干净通透的纯白画布与克制系统蓝点缀，清爽零干扰。", "Crisp pure white canvas with subtle system blue accents for distraction-free focus.")
        case .midnight: return L10n.t("低饱和深石墨夜读画布与柔和薄荷高亮，保护夜间视力。", "Low-saturation dark graphite canvas with soft mint highlight for comfortable night reading.")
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
        currentMode == .midnight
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
