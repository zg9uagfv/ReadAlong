import SwiftUI

struct WordDetailView: View {
    let word: String
    let accent: EnglishAccent
    /// 本词卡 popover 的归属标识（token id）：拼读播放以此登记归属，
    /// 卸载时只停止仍归属本词卡的播放（第四轮评审低严重度附注）。
    let ownerID: String
    @ObservedObject var phonicsPlayer: WordPhonicsPlayer
    let pauseExistingPlayback: () -> Void
    /// 阅读设置里选定的声音标识；拼读选声遵循同一产品约定（见 WordPhonicsPlayer.voice）。
    /// 声明在 `speak` 之前：调用方以无标签尾随闭包传 `speak` 时按位置向后匹配
    /// 会触发 #TrailingClosureMatching 弃用警告（第三轮评审附注）。
    var voiceIdentifier: String? = nil
    let speak: () -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var definition: WordDefinition?
    @State private var errorMessage: String?
    @State private var isPhonicsExpanded = false
    @State private var isShowingPhonicsRules = false
    @State private var showsAllPhonicsRules = false
    @State private var playingSampleWord: String?

    private var phonicsEntry: PhonicsEntry? {
        WordPhonicsCatalog.entry(word: word, accent: accent)
    }

    /// 离线查词结果（评审 Act On 5）：以词为标签存储。读取时复核词键，
    /// 词卡切换后旧任务的迟到结果因词键不符自然失效，不会覆盖新词；
    /// 后台共享任务加载完成前为 nil，头部音标回退在线词典或占位文案。
    private struct OfflineLookupResult {
        let word: String
        let pronunciation: OfflinePronunciationDictionary.Pronunciation?
    }

    @State private var offlineLookup: OfflineLookupResult?

    /// 离线查词任务 id（复审第二轮）：词 + 口音。切换口音即重启任务——
    /// 美式重新加载，英式直接清空；结果端词键守卫不变。
    private var offlineLookupID: String { "\(accent.rawValue):\(word)" }

    private var offlinePronunciation: OfflinePronunciationDictionary.Pronunciation? {
        guard let offlineLookup, offlineLookup.word == word else { return nil }
        return offlineLookup.pronunciation
    }

    private var offlinePhonicsEntry: PhonicsEntry? {
        guard accent == .american,
              phonicsEntry == nil,
              let pronunciation = offlinePronunciation,
              let phones = IPAPhonemeTokenizer.tokenize(pronunciation.ipa) else {
            return nil
        }
        // Apple 合成口径映射（评审 Act On 2）：展示 IPA 保持原样；任一符号
        // 无法可闻合成（ʔ/ᵻ 类）时整词条 fail-closed，不产生静音芯片。
        var synthesizedPhones: [String] = []
        synthesizedPhones.reserveCapacity(phones.count)
        for phone in phones {
            guard let mapped = AppleSpeechIPAMapping.normalizedToken(phone) else { return nil }
            synthesizedPhones.append(mapped)
        }
        let ipa = "/\(pronunciation.ipa)/"
        let segments = phones.enumerated().map { index, phone in
            let segmentIPA = "/\(phone)/"
            return PhonicsSegment(
                id: "en-US:\(word.lowercased()):\(index)",
                spelling: "",
                ipa: segmentIPA,
                synthesisIPA: "/\(synthesizedPhones[index])/",
                ruleIDs: [],
                audioResourceName: PhonicademyAudioCatalog.resourceName(forIPA: segmentIPA))
        }
        return PhonicsEntry(
            word: word,
            accent: .american,
            wholeWordIPA: ipa,
            wholeWordSynthesisIPA: "/\(AppleSpeechIPAMapping.normalizedWholeWord(pronunciation.ipa))/",
            segments: segments,
            ruleIDs: [])
    }

    private var activePhonicsEntry: PhonicsEntry? {
        phonicsEntry ?? offlinePhonicsEntry
    }

    private var offlinePhonetic: String? {
        guard accent == .american,
              let pronunciation = offlinePronunciation else {
            return nil
        }
        return "/\(pronunciation.ipa)/"
    }

    private func displayedPhonetic(online: String?) -> String {
        if let curatedIPA = phonicsEntry?.wholeWordIPA {
            return curatedIPA
        }
        if let offlinePhonetic {
            return offlinePhonetic
        }
        if let online, !online.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return online
        }
        return l10n.t("朗文未提供音标", "Phonetic unavailable")
    }

    private var usedPhonicsRules: [PhonicsRule] {
        WordPhonicsCatalog.rules(for: word)
    }

    var body: some View {
        NavigationStack {
            Group {
                if isShowingPhonicsRules {
                    phonicsRulesContent
                } else {
                    cardContent
                }
            }
            .navigationTitle(isShowingPhonicsRules ? l10n.t("拼读规则", "Phonics Rules") : accent.title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(l10n.t("完成", "Done")) { dismiss() }
                }
            }
        }
        .frame(minWidth: 440, minHeight: 480)
        .onDisappear {
            // 词卡卸载（切换编辑、导入、粘贴、替换文本等）时停止拼读，
            // 不依赖 selectedWord 标识变化；避免声音在词卡消失后继续播放。
            // 仅停止仍归属本词卡的播放（第四轮评审低严重度附注）：快速切换
            // 词卡时，旧词卡卸载动画晚于新词卡开始播放不得停掉新播放。
            phonicsPlayer.stop(ifOwnedBy: ownerID)
        }
        .task(id: word) {
            definition = nil
            errorMessage = nil
            do {
                var result = try await DictionaryService.shared.lookup(word)
                try Task.checkCancellation()
                definition = result
                result.chineseDefinition = await DictionaryService.shared.loadChineseDefinition(for: result)
                try Task.checkCancellation()
                definition = result
            } catch is CancellationError {
                // 词或视图已切换，丢弃过期结果。
            } catch {
                guard !Task.isCancelled else { return }
                if let urlError = error as? URLError,
                   urlError.code == .timedOut || urlError.code == .cannotConnectToHost || urlError.code == .notConnectedToInternet {
                    errorMessage = l10n.t(
                        "在线词典连接超时。当前词典服务位于境外，请检查网络后重试。",
                        "Online dictionary request timed out. Please check your network connection and try again."
                    )
                } else {
                    errorMessage = error.localizedDescription
                }
            }
        }
        .task(id: offlineLookupID) {
            // 离线美式音标：共享后台任务加载（28.97 MB JSON 在非主线程解码，
            // 评审 Act On 5）。结果以词为标签写回；读取端复核词键，词卡切换
            // 后旧结果自然失效。加载完成前 UI 以 nil 优雅占位。
            // 复审第二轮：任务 id 含口音，英式模式完全不查询美式词典——
            // 此前硬编码 isAmerican: true 导致英式下单击任何词也触发 28.97 MB
            // 后台解码（UI 有口音守卫不泄漏结果，但徒增 CPU/内存占用）。
            guard accent == .american else {
                offlineLookup = nil
                return
            }
            let pronunciation = await OfflinePronunciationDictionary.lookupBundled(
                word, isAmerican: true)
            guard !Task.isCancelled else { return }
            offlineLookup = OfflineLookupResult(
                word: word, pronunciation: pronunciation)
        }
    }

    // MARK: 卡片内容

    @ViewBuilder
    private var cardContent: some View {
        if let definition {
            definitionContent(definition)
        } else if phonicsEntry != nil || offlinePhonetic != nil {
            // 词典加载或失败期间，本地拼读资料和离线音标仍可用。
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    wordHeader(titleWord: word, phonetic: displayedPhonetic(online: nil), entry: activePhonicsEntry)
                    if isPhonicsExpanded, let entry = activePhonicsEntry {
                        phonicsSection(entry)
                    }
                    dictionaryStatus
                }
                .padding(24)
            }
        } else {
            dictionaryStatus
        }
    }

    @ViewBuilder
    private var dictionaryStatus: some View {
        if let errorMessage {
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                Text(l10n.t("查询失败", "Lookup Failed")).font(.headline)
                Text(errorMessage).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity)
        } else {
            ProgressView(l10n.t("正在查询 \(word)…", "Looking up \(word)…"))
                .frame(maxWidth: .infinity)
        }
    }

    private func definitionContent(_ definition: WordDefinition) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                wordHeader(
                    titleWord: definition.word,
                    phonetic: displayedPhonetic(online: definition.phonetic),
                    entry: activePhonicsEntry)
                if isPhonicsExpanded, let entry = activePhonicsEntry {
                    phonicsSection(entry)
                }
                sectionTitle(l10n.t("英英释义", "English Definitions"))
                ForEach(definition.meanings) { meaning in
                    meaningView(meaning)
                }
                sectionTitle(l10n.t("英汉释义", "Chinese Definitions"))
                Text(definition.chineseDefinition)
                    .font(.body)
                    .textSelection(.enabled)
                Label(l10n.t("来源：\(definition.sourceName)", "Source: \(definition.sourceName)"), systemImage: "network")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    // MARK: 头部与拼读入口

    private func wordHeader(titleWord: String, phonetic: String?, entry: PhonicsEntry?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 6) {
                Text(titleWord)
                    .font(.largeTitle.bold())
                    .foregroundStyle(isWholeWordActive ? ReaderTheme.primary : ReaderTheme.canvasText)
                if let phonetic {
                    Text(phonetic).font(.title3).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Button(action: {
                phonicsPlayer.stop()
                speak()
            }) {
                Label(l10n.t("发音", "Speak"), systemImage: "speaker.wave.2.fill")
            }
            .buttonStyle(ReaderFilledButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
            .accessibilityLabel(l10n.t("朗读单词", "Speak word"))
            if let entry {
                phonicsButton(entry)
            }
        }
    }

    private func phonicsButton(_ entry: PhonicsEntry) -> some View {
        let isPlaying = phonicsPlayer.isPlaying
        return Button(action: {
            togglePhonicsSequence(entry)
        }) {
            Image(systemName: isPlaying ? "stop.fill" : "textformat.abc")
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 16)
        }
        .buttonStyle(ReaderFilledButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
        .help(l10n.t("自然拼读", "Phonics"))
        .accessibilityLabel(l10n.t("自然拼读", "Phonics"))
        .accessibilityValue(isPlaying ? l10n.t("播放中", "Playing") : "")
    }

    private func togglePhonicsSequence(_ entry: PhonicsEntry) {
        // 用 isPlaying 而不是高亮状态：语音排队但尚未 didStart 时也能停止。
        if phonicsPlayer.isPlaying {
            phonicsPlayer.stop()
            return
        }
        isPhonicsExpanded = true
        phonicsPlayer.stop()
        playingSampleWord = nil
        isShowingPhonicsRules = false
        beginPhonics {
            phonicsPlayer.startSequence(entry: entry, voiceIdentifier: voiceIdentifier, ownerID: ownerID)
        }
    }

    private func playSegment(_ entry: PhonicsEntry, index: Int) {
        isPhonicsExpanded = true
        beginPhonics {
            phonicsPlayer.playSegment(index: index, in: entry, voiceIdentifier: voiceIdentifier, ownerID: ownerID)
        }
    }

    private func beginPhonics(_ play: () -> Void) {
        playingSampleWord = nil
        pauseExistingPlayback()
        play()
    }

    // MARK: 拆音行

    private func phonicsSection(_ entry: PhonicsEntry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            WrappingLayout(spacing: 8) {
                ForEach(entry.segments.indices, id: \.self) { index in
                    phonicsChip(
                        spelling: entry.segments[index].spelling,
                        ipa: entry.segments[index].ipa,
                        isActive: isWholeWordActive || isSegmentActive(index),
                        accessibilityLabel: entry.segments[index].accessibilityLabel,
                        action: {
                            playSegment(entry, index: index)
                        }
                    )
                }
            }
            if !entry.ruleIDs.isEmpty {
                Button {
                    phonicsPlayer.stop()
                    playingSampleWord = nil
                    isShowingPhonicsRules = true
                    showsAllPhonicsRules = false
                } label: {
                    Text(l10n.t("查看规则", "View rules"))
                        .font(.footnote)
                        .underline()
                        .foregroundStyle(ReaderTheme.primary)
                }
                .buttonStyle(.plain)
            }
            if let errorMessage = phonicsPlayer.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    private func phonicsChip(
        spelling: String,
        ipa: String,
        isActive: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if !spelling.isEmpty {
                    Text(spelling)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                }
                Text(ipa)
                    .font(.system(size: 13))
                    .foregroundStyle(isActive ? ReaderTheme.primary : .secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(ReaderTheme.badgeSurface, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(isActive ? ReaderTheme.primary : ReaderTheme.border, lineWidth: isActive ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(isActive ? ReaderTheme.primary : ReaderTheme.canvasText)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func isSegmentActive(_ index: Int) -> Bool {
        if case .segment(let activeIndex) = phonicsPlayer.activeState {
            return activeIndex == index
        }
        return false
    }

    private var isWholeWordActive: Bool {
        if case .wholeWord = phonicsPlayer.activeState {
            return true
        }
        return false
    }

    // MARK: 规则页（popover 内导航）

    private var phonicsRulesContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // macOS popover 会隐藏 .navigation 工具栏项，这里提供页内返回入口。
                Button {
                    phonicsPlayer.stop()
                    playingSampleWord = nil
                    isShowingPhonicsRules = false
                    showsAllPhonicsRules = false
                } label: {
                    Label(l10n.t("返回单词", "Back"), systemImage: "chevron.left")
                }
                .buttonStyle(.plain)
                if let errorMessage = phonicsPlayer.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                if showsAllPhonicsRules {
                    sectionTitle(l10n.t("全部规则", "All Rules"))
                    ForEach(WordPhonicsCatalog.allRules) { rule in
                        ruleCard(rule)
                    }
                } else if usedPhonicsRules.isEmpty {
                    Text(l10n.t("这个词暂无拼读规则。", "No phonics rules for this word yet."))
                        .foregroundStyle(.secondary)
                } else {
                    sectionTitle(l10n.t("本词规则", "Rules for this word"))
                    ForEach(usedPhonicsRules) { rule in
                        ruleCard(rule)
                    }
                }
                Button {
                    showsAllPhonicsRules.toggle()
                } label: {
                    Label(
                        showsAllPhonicsRules
                            ? l10n.t("收起全部规则", "Hide all rules")
                            : l10n.t("全部规则", "All rules"),
                        systemImage: showsAllPhonicsRules ? "chevron.up" : "chevron.down"
                    )
                }
                .buttonStyle(ReaderOutlinedButtonStyle(isBlackTheme: ReaderTheme.isBlackTheme))
            }
            .padding(24)
        }
    }

    private func ruleCard(_ rule: PhonicsRule) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // 标题文案已包含 IPA，不再重复展示 rule.ipa。
            Text(l10n.t(rule.title.zh, rule.title.en))
                .font(.headline)
            Text(l10n.t(rule.description.zh, rule.description.en))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach(rule.exampleWords, id: \.self) { example in
                    phonicsSampleButton(example)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ReaderTheme.brandSurface, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(ReaderTheme.border, lineWidth: 1)
        }
    }

    private func phonicsSampleButton(_ example: String) -> some View {
        let exampleEntry = WordPhonicsCatalog.entry(word: example, accent: accent)
        let isActive = playingSampleWord == example && isWholeWordActive
        return Button {
            guard let exampleEntry else { return }
            playingSampleWord = example
            pauseExistingPlayback()
            phonicsPlayer.playWholeWord(entry: exampleEntry, voiceIdentifier: voiceIdentifier, ownerID: ownerID)
        } label: {
            Text(example)
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isActive ? ReaderTheme.badgeSurface : ReaderTheme.brandSurface, in: Capsule())
                .overlay {
                    Capsule()
                        .stroke(isActive ? ReaderTheme.primary : ReaderTheme.border, lineWidth: isActive ? 2 : 1)
                }
        }
        .buttonStyle(.plain)
        .foregroundStyle(exampleEntry == nil ? Color.secondary : (isActive ? ReaderTheme.primary : ReaderTheme.canvasText))
        .disabled(exampleEntry == nil)
        .accessibilityLabel("\(l10n.t("试听例词", "Play example")) \(example)")
    }

    // MARK: 词典内容

    private func meaningView(_ meaning: WordDefinition.Meaning) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(meaning.partOfSpeech).font(.headline).foregroundStyle(.blue)
            ForEach(meaning.definitions.indices, id: \.self) { index in
                Text("\(index + 1). \(meaning.definitions[index])")
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !meaning.examples.isEmpty {
                Text(l10n.t("例句", "Examples"))
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 2)
                ForEach(meaning.examples.indices, id: \.self) { index in
                    Text("• \(meaning.examples[index])")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.title2.bold())
    }

}
