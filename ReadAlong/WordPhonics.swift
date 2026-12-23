import AVFoundation
import Foundation

// MARK: - 双语短文本

/// 规则等展示用资料的中文/英文短文本。
struct PhonicsText: Hashable {
    let zh: String
    let en: String
}

// MARK: - 拼读规则

/// 一条字母组合（或短元音）规则：稳定 id、双语文案、音标与当前口音下可试听的例词。
struct PhonicsRule: Identifiable, Hashable {
    let id: String
    let title: PhonicsText
    let description: PhonicsText
    let ipa: String
    let exampleWords: [String]

    var accessibilityLabel: String {
        "\(title.en) \(ipa)"
    }
}

// MARK: - 拆音段

/// 拆音行中的一段：原词中的字母组合、展示音标、合成音标及适用规则标识。
struct PhonicsSegment: Identifiable, Hashable {
    let id: String
    let spelling: String
    /// 展示用音标（含斜杠），按教学口径校对。
    let ipa: String
    /// 供系统语音合成的音标（Apple 音素解析口径），可能与展示音标不同。
    let synthesisIPA: String
    let ruleIDs: [String]
    let audioResourceName: String?

    init(
        id: String,
        spelling: String,
        ipa: String,
        synthesisIPA: String,
        ruleIDs: [String],
        audioResourceName: String? = nil
    ) {
        self.id = id
        self.spelling = spelling
        self.ipa = ipa
        self.synthesisIPA = synthesisIPA
        self.ruleIDs = ruleIDs
        self.audioResourceName = audioResourceName
    }

    var accessibilityLabel: String {
        spelling.isEmpty ? ipa : "\(spelling) \(ipa)"
    }
}

// MARK: - 拼读词条

/// 一个词在某个口音下的整词音标、有序拆音段与规则引用。
/// 每段可带精确 IPA 对应的本地录音；没有录音时按合成音标请求系统发音。
/// 展示 IPA 与系统语音解析 IPA 分开记录。
struct PhonicsEntry: Identifiable, Hashable {
    let word: String
    let accent: EnglishAccent
    let wholeWordIPA: String
    /// 整词合成音标（Apple 音素解析口径）。
    let wholeWordSynthesisIPA: String
    let segments: [PhonicsSegment]
    let ruleIDs: [String]

    var id: String { "\(accent.languageCode):\(word)" }

    var accessibilityLabel: String {
        "\(word) \(wholeWordIPA)"
    }
}

// MARK: - 播放高亮状态

/// 播放器当前高亮：某个拆音段、整词，或无。
enum PhonicsActiveState: Equatable {
    case segment(Int)
    case wholeWord
}

// MARK: - 拼读资料目录

/// 首版人工校对资料：拼读词条与规则共用一份。
/// 词条覆盖 10 个词、两种口音；规则只收当前至少有 2 个可试听例词的字母组合/短元音。
enum WordPhonicsCatalog {

    // MARK: 规则

    private enum PhonicsRuleID {
        static let sh = "sh"
        static let ch = "ch"
        static let shortI = "short-i"
    }

    private static let ruleCatalog: [PhonicsRule] = [
        PhonicsRule(
            id: PhonicsRuleID.sh,
            title: PhonicsText(zh: "sh 发 /ʃ/", en: "sh sounds like /ʃ/"),
            description: PhonicsText(
                zh: "she、fish 中的 sh 都发 /ʃ/。",
                en: "The sh in she and fish sounds like /ʃ/."),
            ipa: "/ʃ/",
            exampleWords: ["she", "fish"]),
        PhonicsRule(
            id: PhonicsRuleID.ch,
            title: PhonicsText(zh: "ch 发 /tʃ/", en: "ch sounds like /tʃ/"),
            description: PhonicsText(
                zh: "chair、church 中的 ch 发 /tʃ/；school 中发 /k/。",
                en: "The ch in chair and church sounds like /tʃ/, but in school it sounds like /k/."),
            ipa: "/tʃ/",
            exampleWords: ["chair", "church"]),
        PhonicsRule(
            id: PhonicsRuleID.shortI,
            title: PhonicsText(zh: "短元音 i 发 /ɪ/", en: "Short i sounds like /ɪ/"),
            description: PhonicsText(
                zh: "sit、pin 中的 i 发短音 /ɪ/。",
                en: "The i in sit and pin sounds like /ɪ/."),
            ipa: "/ɪ/",
            exampleWords: ["sit", "pin"]),
    ]

    /// 全部首版规则，供规则表浏览。
    static var allRules: [PhonicsRule] { ruleCatalog }

    /// 当前词拆音用到的规则，按拆音行顺序；词不受支持时返回空。
    static func rules(for word: String) -> [PhonicsRule] {
        guard let spec = specs[normalized(word)] else { return [] }
        let byID = Dictionary(uniqueKeysWithValues: ruleCatalog.map { ($0.id, $0) })
        return ruleIDs(for: spec).compactMap { byID[$0] }
    }

    // MARK: 词条

    private struct PhonicsSegmentSpec {
        let spelling: String
        let ipaUS: String
        let ipaUK: String
        let ruleIDs: [String]
        /// 美式合成音标覆盖；nil 表示沿用展示音标。Apple 美式英语音素解析不接受
        /// `/er/` 一类写法（实测静音或塌缩为 `/ɝ/`），需要 `/ɛɹ/` 等卷舌记法。
        /// 评审只确认美式条目异常，英式 `/eə/` 未报缺陷，保持不变。
        var synthesisIPAUS: String? = nil
    }

    private struct PhonicsWordSpec {
        let ipaUS: String
        let ipaUK: String
        let segments: [PhonicsSegmentSpec]
        /// 整词的美式合成音标覆盖；nil 表示沿用展示音标。
        var synthesisIPAUS: String? = nil
    }

    private static func seg(
        _ spelling: String, _ ipa: String, _ ruleIDs: [String] = []
    ) -> PhonicsSegmentSpec {
        PhonicsSegmentSpec(spelling: spelling, ipaUS: ipa, ipaUK: ipa, ruleIDs: ruleIDs)
    }

    private static func seg(
        _ spelling: String, _ ipaUS: String, _ ipaUK: String, _ ruleIDs: [String] = [],
        synthesisIPAUS: String? = nil
    ) -> PhonicsSegmentSpec {
        PhonicsSegmentSpec(
            spelling: spelling, ipaUS: ipaUS, ipaUK: ipaUK,
            ruleIDs: ruleIDs, synthesisIPAUS: synthesisIPAUS)
    }

    private static let specs: [String: PhonicsWordSpec] = [
        "she": PhonicsWordSpec(ipaUS: "/ʃiː/", ipaUK: "/ʃiː/", segments: [
            seg("sh", "/ʃ/", [PhonicsRuleID.sh]),
            seg("e", "/iː/"),
        ]),
        "fish": PhonicsWordSpec(ipaUS: "/fɪʃ/", ipaUK: "/fɪʃ/", segments: [
            seg("f", "/f/"),
            seg("i", "/ɪ/", [PhonicsRuleID.shortI]),
            seg("sh", "/ʃ/", [PhonicsRuleID.sh]),
        ]),
        "chair": PhonicsWordSpec(
            ipaUS: "/tʃer/", ipaUK: "/tʃeə/",
            segments: [
                seg("ch", "/tʃ/", [PhonicsRuleID.ch]),
                seg("air", "/er/", "/eə/", synthesisIPAUS: "/ɛɹ/"),
            ],
            synthesisIPAUS: "/tʃɛɹ/"),
        "church": PhonicsWordSpec(ipaUS: "/tʃɝtʃ/", ipaUK: "/tʃɜːtʃ/", segments: [
            seg("ch", "/tʃ/", [PhonicsRuleID.ch]),
            seg("ur", "/ɝ/", "/ɜː/"),
            seg("ch", "/tʃ/", [PhonicsRuleID.ch]),
        ]),
        "sit": PhonicsWordSpec(ipaUS: "/sɪt/", ipaUK: "/sɪt/", segments: [
            seg("s", "/s/"),
            seg("i", "/ɪ/", [PhonicsRuleID.shortI]),
            seg("t", "/t/"),
        ]),
        "pin": PhonicsWordSpec(ipaUS: "/pɪn/", ipaUK: "/pɪn/", segments: [
            seg("p", "/p/"),
            seg("i", "/ɪ/", [PhonicsRuleID.shortI]),
            seg("n", "/n/"),
        ]),
        "ship": PhonicsWordSpec(ipaUS: "/ʃɪp/", ipaUK: "/ʃɪp/", segments: [
            seg("sh", "/ʃ/", [PhonicsRuleID.sh]),
            seg("i", "/ɪ/", [PhonicsRuleID.shortI]),
            seg("p", "/p/"),
        ]),
        "shop": PhonicsWordSpec(ipaUS: "/ʃɑːp/", ipaUK: "/ʃɒp/", segments: [
            seg("sh", "/ʃ/", [PhonicsRuleID.sh]),
            seg("o", "/ɑː/", "/ɒ/"),
            seg("p", "/p/"),
        ]),
        "chip": PhonicsWordSpec(ipaUS: "/tʃɪp/", ipaUK: "/tʃɪp/", segments: [
            seg("ch", "/tʃ/", [PhonicsRuleID.ch]),
            seg("i", "/ɪ/", [PhonicsRuleID.shortI]),
            seg("p", "/p/"),
        ]),
        "chin": PhonicsWordSpec(ipaUS: "/tʃɪn/", ipaUK: "/tʃɪn/", segments: [
            seg("ch", "/tʃ/", [PhonicsRuleID.ch]),
            seg("i", "/ɪ/", [PhonicsRuleID.shortI]),
            seg("n", "/n/"),
        ]),
    ]

    private static func normalized(_ word: String) -> String {
        word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func ruleIDs(for spec: PhonicsWordSpec) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []
        for segment in spec.segments {
            for id in segment.ruleIDs where !seen.contains(id) {
                seen.insert(id)
                ordered.append(id)
            }
        }
        return ordered
    }

    /// 词条查询：词不受支持时返回 nil。发音声音来自系统语音合成，
    /// 词条不依赖本地录音；当前口音缺少可用语音时由播放器报错。
    static func entry(word: String, accent: EnglishAccent) -> PhonicsEntry? {
        let key = normalized(word)
        guard let spec = specs[key] else { return nil }

        let segments: [PhonicsSegment] = spec.segments.enumerated().map { index, segment in
            PhonicsSegment(
                id: "\(accent.languageCode):\(key):\(index)",
                spelling: segment.spelling,
                ipa: accent == .american ? segment.ipaUS : segment.ipaUK,
                synthesisIPA: accent == .american
                    ? (segment.synthesisIPAUS ?? segment.ipaUS)
                    : segment.ipaUK,
                ruleIDs: segment.ruleIDs,
                audioResourceName: accent == .american
                    ? (PhonicademyAudioCatalog.resourceName(forIPA: segment.ipaUS)
                       ?? segment.synthesisIPAUS.flatMap {
                           PhonicademyAudioCatalog.resourceName(forIPA: $0)
                       })
                    : nil)
        }

        return PhonicsEntry(
            word: key,
            accent: accent,
            wholeWordIPA: accent == .american ? spec.ipaUS : spec.ipaUK,
            wholeWordSynthesisIPA: accent == .american
                ? (spec.synthesisIPAUS ?? spec.ipaUS)
                : spec.ipaUK,
            segments: segments,
            ruleIDs: ruleIDs(for: spec))
    }
}

// MARK: - 拼读播放器

private enum PhonicsPlaybackStep: Equatable {
    case segment(index: Int)
    case wholeWord
}

/// 拼读语速：用户试听确认的 0.8 倍系统默认语速。
private let phonicsSpeechRate = AVSpeechUtteranceDefaultSpeechRate * 0.8

/// 拼读播放器：单独管理当前播放请求、段号及高亮。
/// 它按段播放本地录音或 AVSpeechSynthesizer 的精确 IPA 合成；
/// 与阅读朗读的互斥沿用现有播放协调入口。
/// 声音按「选定声音 → 语言系统默认声音 → 非新奇排序首选」逐层校验口音语言后选取，不跨口音回退。
/// 高亮只在 didStart 后设置，当前段结束时立即清除；停止或新请求先使旧 utterance 失效，
/// 过期回调按身份忽略；躲过 didStart 前取消的过期 utterance 在其 didStart 到达时由
/// 回调线程闸门立即停止（主线程不再二次停止）；当前段是否被冲刷由它自己的终态回调
/// 按冲刷确认判定：至多重入队一次，无冲刷证据或重试耗尽时干净失败
/// （见 handleDidStart/handleDidFinish 文档注释）。
@MainActor
final class WordPhonicsPlayer: NSObject, ObservableObject {

    /// 当前高亮：某个拆音段、整词，或 nil。仅在对应语音开始发声后设置。
    @Published private(set) var activeState: PhonicsActiveState?

    /// 是否有播放请求进行中（含已排队、尚未发声）；拼读图标据此在 didStart 前也能停止。
    @Published private(set) var isPlaying = false

    /// 播放失败提示；新请求或停止时清除。由视图显示。
    @Published private(set) var errorMessage: String?

    /// 当前播放请求的归属标识（词卡 popover 的 token id；第四轮评审低严重度附注）。
    /// 词卡卸载时的停止改用 `stop(ifOwnedBy:)`：仅当播放仍归属该词卡才停止，
    /// 避免快速切换词卡时旧词卡的 `.onDisappear` 停掉新词卡已开始的播放。
    /// 播放开始（`beginPlayback`）时记录，停止/失败/播完清除；nil 表示无归属
    /// （未经词卡入口发起或已结束）。
    private(set) var playbackOwnerID: String?

    private let synthesizer = AVSpeechSynthesizer()
    private var currentAudioPlayer: AVAudioPlayer?
    /// 回调线程过期闸门：didStart 在回调线程同步停止过期 utterance，阻止合成器
    /// 把后续排队段提交到内部流水线。冲刷确认与重入队由终态回调按「didStart
    /// 是否到达 + 入队后确有冲刷停止 + 未重试过」判定（见 handleDidStart 文档
    /// 注释），不在此处无条件重入队。
    private let utteranceGate = SpeechUtteranceStaleGate()
    private var currentEntry: PhonicsEntry?
    private var currentVoice: AVSpeechSynthesisVoice?
    private var steps: [PhonicsPlaybackStep] = []
    private var phase = 0
    private var currentUtterance: AVSpeechUtterance?
    /// 当前段是否已收到 didStart 并开始发声。终态回调（handleDidFinish/
    /// handleDidCancel）用它识别「当前段被过期 utterance 的 stop 冲刷且从未
    /// 发声」：仅当入队后确有冲刷停止且未重试过时才重建重入队同一 phase；
    /// 无冲刷证据（音频会话中断、语音资产损坏等）或重试耗尽时干净失败；
    /// didStart 已到达的段照常推进或按失败处理，不重建（与 SpeechController
    /// 同一原则，避免重复发声与无限重试）。
    private var currentUtteranceStarted = false
    /// 当前段入队时的闸门冲刷停止基线（第三轮评审发现 1；第四轮评审发现 1 改为
    /// 「已完成冲刷停止」计数基线，消除判定与 stopSpeaking 执行之间的基线竞态）。
    /// 终态回调到达且 didStart 从未到达时，仅当「入队之后确有冲刷停止（含在途）」
    /// 且 `currentUtteranceRetried` 为 false 才授权重入队；重试副本保留已重试标记，
    /// 每请求至多重试一次的上限真实成立，不会自发循环。
    private var currentUtteranceFlushBaseline = 0
    private var currentUtteranceRetried = false
    private var currentStep: PhonicsPlaybackStep?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: 播放入口

    /// 完整拼读：逐段高亮播放，最后连读一次整词并高亮整词，播完清除高亮。
    /// `ownerID`：发起播放的词卡归属标识（见 `playbackOwnerID`）。
    func startSequence(entry: PhonicsEntry, voiceIdentifier: String? = nil, ownerID: String? = nil) {
        let steps = entry.segments.indices.map { PhonicsPlaybackStep.segment(index: $0) }
        beginPlayback(entry: entry, steps: steps + [.wholeWord], voiceIdentifier: voiceIdentifier, ownerID: ownerID)
    }

    /// 重听单个音：结束当前播放，仅播放并高亮该段。
    func playSegment(index: Int, in entry: PhonicsEntry, voiceIdentifier: String? = nil, ownerID: String? = nil) {
        guard entry.segments.indices.contains(index) else { return }
        beginPlayback(entry: entry, steps: [.segment(index: index)], voiceIdentifier: voiceIdentifier, ownerID: ownerID)
    }

    /// 仅播放整词示例并高亮整词。
    func playWholeWord(entry: PhonicsEntry, voiceIdentifier: String? = nil, ownerID: String? = nil) {
        beginPlayback(entry: entry, steps: [.wholeWord], voiceIdentifier: voiceIdentifier, ownerID: ownerID)
    }

    /// 停止并取消：使当前请求失效，停止合成并清除高亮与进行中状态。
    func stop() {
        cancelCurrent()
        errorMessage = nil
    }

    /// 仅当当前播放请求仍归属 `ownerID` 时停止（第四轮评审低严重度附注）。
    /// 词卡 `.onDisappear` 用此入口：快速切换词卡时，旧词卡卸载不得停掉
    /// 新词卡已开始的播放；归属不符（已被新词卡接管或已停止）时不做任何事。
    func stop(ifOwnedBy ownerID: String) {
        guard playbackOwnerID == ownerID else { return }
        stop()
    }

    // MARK: 私有流程

    private func beginPlayback(
        entry: PhonicsEntry, steps: [PhonicsPlaybackStep], voiceIdentifier: String?, ownerID: String?
    ) {
        cancelCurrent()
        errorMessage = nil
        // 语音可能为 nil：纯本地录音段不依赖系统语音即可播放（评审 Consider 3）；
        // 仅在真正进入合成路径时报错，不降级为拼读字母名或其他口音。
        currentEntry = entry
        currentVoice = Self.voice(for: entry.accent, selectedVoiceIdentifier: voiceIdentifier)
        self.steps = steps
        phase = 0
        playbackOwnerID = ownerID
        isPlaying = true
        playPhase()
    }

    /// 拼读声音选择，逐层校验声音语言与口音语言码完全一致，绝不跨口音回退：
    /// 1. 阅读设置里选定的声音（与 `SpeechController` 相同的产品约定），仅在与当前
    ///    口音一致且非新奇（novelty/Eloquence）声音时使用——产品设置可能明确指向
    ///    新奇声音，用户反馈其发音不适，教学播放一律排除；
    /// 2. 该语言的系统默认声音——用户试听确认的原型即由 `AVSpeechSynthesisVoice(language:)`
    ///    在本机解析到 Samantha（en-US）生成；同样排除新奇声音（系统默认可能是
    ///    Eloquence 音色，第三轮评审发现 4.1）；
    /// 3. 该口音精确匹配声音中排序最高且非新奇（novelty/Eloquence）的一个；
    /// 4. 都没有时返回 nil，由调用方显示错误，不静默换口音。
    private static func voice(
        for accent: EnglishAccent, selectedVoiceIdentifier: String?
    ) -> AVSpeechSynthesisVoice? {
        if let selectedVoiceIdentifier,
           let selected = AVSpeechSynthesisVoice(identifier: selectedVoiceIdentifier),
           Self.matchesAccent(selected, accent),
           !EnglishVoiceOption.isNoveltyVoice(selected) {
            return selected
        }
        if let systemDefault = AVSpeechSynthesisVoice(language: accent.languageCode),
           Self.matchesAccent(systemDefault, accent),
           !EnglishVoiceOption.isNoveltyVoice(systemDefault) {
            return systemDefault
        }
        return EnglishVoiceOption.available(for: accent)
            .first { !$0.isNoveltyVoice }
            .flatMap { AVSpeechSynthesisVoice(identifier: $0.identifier) }
    }

    private static func matchesAccent(_ voice: AVSpeechSynthesisVoice, _ accent: EnglishAccent) -> Bool {
        voice.language.caseInsensitiveCompare(accent.languageCode) == .orderedSame
    }

    /// `isRetry`：冲刷确认重入队（第四轮评审发现 1）置 true，保留
    /// `currentUtteranceRetried = true` 使每请求至多一次的 Retry 上限真实生效；
    /// 全新段（起始段、段推进）以默认 false 重置重试标记。
    private func playPhase(isRetry: Bool = false) {
        guard let entry = currentEntry,
              steps.indices.contains(phase)
        else {
            fail()
            return
        }
        let step = steps[phase]
        if case .segment(let index) = step,
           entry.segments.indices.contains(index),
           let resourceName = entry.segments[index].audioResourceName {
            playRecordedSegment(resourceName, step: step)
            return
        }
        guard currentVoice != nil else {
            // 合成路径必须有与口音一致的系统语音；录音段已在上方提前返回。
            fail(message: L10n.t(
                "当前口音没有可用的系统语音，无法播放拼读。",
                "No system voice is available for the current accent; phonics playback is unavailable."
            ))
            return
        }
        guard let utterance = makeUtterance(for: step, in: entry) else {
            fail()
            return
        }
        currentUtterance = utterance
        currentUtteranceStarted = false
        currentUtteranceFlushBaseline = utteranceGate.flushStopBaseline
        if !isRetry {
            currentUtteranceRetried = false
        }
        currentStep = step
        updateUtteranceGate()
        synthesizer.speak(utterance)
    }

    private func playRecordedSegment(_ resourceName: String, step: PhonicsPlaybackStep) {
        guard let url = Bundle.main.url(
            forResource: resourceName,
            withExtension: "wav",
            subdirectory: "PhonicsAudio"
        ) else {
            fail()
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            currentAudioPlayer = player
            currentUtterance = nil
            currentUtteranceStarted = false
            currentStep = step
            updateUtteranceGate()
            guard player.prepareToPlay(), player.play() else {
                fail()
                return
            }
            activeState = state(for: step)
        } catch {
            fail()
        }
    }

    /// AVAudioPlayer 终态回调的主线程处理器（回调桥接见下方
    /// `AVAudioPlayerDelegate` 扩展的 nonisolated 说明，评审 Consider 3）。
    private func handleAudioPlayerDidFinish(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === currentAudioPlayer else { return }
        currentAudioPlayer = nil
        guard flag else {
            fail()
            return
        }
        activeState = nil
        phase += 1
        if steps.indices.contains(phase) {
            playPhase()
        } else {
            finish()
        }
    }

    private func handleAudioPlayerDecodeError(_ player: AVAudioPlayer) {
        guard player === currentAudioPlayer else { return }
        fail()
    }

    /// 整段文字附带音标注解，系统按音标发音，避免拼读字母名。
    /// 注解使用合成音标（Apple 音素解析口径），不是展示音标。
    private func makeUtterance(for step: PhonicsPlaybackStep, in entry: PhonicsEntry) -> AVSpeechUtterance? {
        let text: String
        let ipa: String
        switch step {
        case .segment(let index) where entry.segments.indices.contains(index):
            text = IPAPhonemeTokenizer.synthesisText(
                spelling: entry.segments[index].spelling,
                ipa: entry.segments[index].ipa)
            ipa = entry.segments[index].synthesisIPA
        case .wholeWord:
            text = entry.word
            ipa = entry.wholeWordSynthesisIPA
        case .segment:
            return nil
        }
        let ipaKey = NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute)
        let attributed = NSAttributedString(
            string: text,
            attributes: [ipaKey: ipa.trimmingCharacters(in: CharacterSet(charactersIn: "/"))])
        let utterance = AVSpeechUtterance(attributedString: attributed)
        utterance.voice = currentVoice
        utterance.rate = phonicsSpeechRate
        utterance.pitchMultiplier = 1.0
        return utterance
    }

    private func state(for step: PhonicsPlaybackStep) -> PhonicsActiveState {
        switch step {
        case .segment(let index): return .segment(index)
        case .wholeWord: return .wholeWord
        }
    }

    /// didStart 到达时的竞态处理（与 SpeechController.handleDidStart 同一原则）。
    /// 实测（第一至三轮机制探针）：didStart 前 `stopSpeaking(.immediate)` 返回 false
    /// 且不摘除已排队的 utterance，过期 utterance 仍会进入 didStart；didStart 内
    /// stopSpeaking 返回 true，但只冲刷合成器尚未提交到内部流水线的 utterance——
    /// 当前段若已提交（在过期段已开始发声之后入队），会存活冲刷并自行开始发声。
    ///
    /// 停止只发生在回调线程：didStart 委托按闸门决定同步停止过期段并把决定传入
    /// 本方法。主线程**绝不**再次 `stopSpeaking`——它不按 utterance 作用域生效，
    /// 此时可能误杀已存活或新开始的当前段（第三轮评审发现 2.1）。当前段是否被
    /// 冲刷由它自己的终态回调按冲刷确认判定（handleDidFinish/handleDidCancel：
    /// didStart 从未到达 + 入队后确有冲刷停止 + 未重试过，才重建重入队同一
    /// phase 一次；否则干净失败）；无条件重建会与存活的当前段叠加造成重复发声。
    private func handleDidStart(for utterance: AVSpeechUtterance, gateDecision: SpeechUtteranceGateDecision) {
        guard gateDecision == .active, utterance === currentUtterance else {
            // .stale：闸门已在回调线程原子判定并同步停止；过期回调的终态按
            // 身份守卫被忽略。主线程不再兜底停止（第三轮评审发现 2.1）。
            return
        }
        currentUtteranceStarted = true
        if let step = currentStep {
            activeState = state(for: step)
        }
    }

    private func handleDidFinish(for utterance: AVSpeechUtterance) {
        guard utterance === currentUtterance else { return }
        if !currentUtteranceStarted {
            // 当前段从未发声就收到终态回调：仅当入队之后确有冲刷停止（已完成的，
            // 或仍在途、stopSpeaking 尚未返回的；第四轮评审发现 1 的竞态安全判定）
            // 且本段未重试过时，才重建重入队同一 phase 一次（第三轮评审发现 1）。
            // 无冲刷证据（音频会话中断、语音资产损坏、合成失败等）或重试耗尽时
            // 干净失败。重试副本以新基线入队并保留已重试标记：不再授权第二次
            // 重试，每请求至多一次的 Retry 上限真实成立。
            if utteranceGate.hasFlushStop(since: currentUtteranceFlushBaseline),
               !currentUtteranceRetried {
                currentUtteranceRetried = true
                playPhase(isRetry: true)
            } else {
                fail()
            }
            return
        }
        // 先清除旧高亮：下一段的 didStart 尚未到达，排队间隙不应继续高亮上一段。
        activeState = nil
        phase += 1
        if steps.indices.contains(phase) {
            playPhase()
        } else {
            finish()
        }
    }

    private func handleDidCancel(for utterance: AVSpeechUtterance) {
        // 主动停止（stop/beginPlayback/fail）会先清空 currentUtterance，其取消
        // 回调按身份在此被忽略。仍匹配当前请求的取消分两种：
        // - didStart 从未到达：仅当入队后确有冲刷停止且未重试过时重建重入队
        //   同一 phase 一次（与 handleDidFinish 的冲刷确认同一原则），否则失败；
        // - didStart 已到达：发声中途被意外中断，按失败处理。
        guard utterance === currentUtterance else { return }
        if !currentUtteranceStarted {
            // 冲刷确认与重试上限的判定同 handleDidFinish（第四轮评审发现 1）：
            // 入队后确有冲刷停止（含在途）且未重试过才重入队一次，否则失败。
            if utteranceGate.hasFlushStop(since: currentUtteranceFlushBaseline),
               !currentUtteranceRetried {
                currentUtteranceRetried = true
                playPhase(isRetry: true)
            } else {
                fail()
            }
            return
        }
        fail()
    }

    private func finish() {
        currentAudioPlayer?.stop()
        currentAudioPlayer = nil
        currentUtterance = nil
        currentUtteranceStarted = false
        currentStep = nil
        currentVoice = nil
        currentEntry = nil
        steps = []
        phase = 0
        activeState = nil
        isPlaying = false
        playbackOwnerID = nil
        updateUtteranceGate()
    }

    /// 主线程专用：currentUtterance 变更后同步回调线程快照。入队路径必须在
    /// `synthesizer.speak(...)` 之前调用，否则新段的 didStart 可能被误判为
    /// 过期而被同步停止。
    private func updateUtteranceGate() {
        let id = currentUtterance.map { ObjectIdentifier($0) }
        utteranceGate.update(
            activeIDs: id.map { Set([$0]) } ?? [],
            currentID: id,
            holdActive: false)
    }

    private func cancelCurrent() {
        finish()
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func fail(message: String? = nil) {
        cancelCurrent()
        errorMessage = message ?? L10n.t("拼读音频播放失败", "Phonics audio playback failed")
    }
}

/// AVAudioPlayer 跨线程回调盒：与 `SendableUtteranceBox`（SpeechController.swift）
/// 同一安全依据——播放器保证回调生命周期覆盖其 delegate 回调；本盒只携带对象
/// 引用跨线程，主线程仅做身份比较（`===`），不并发访问播放器可变内部字段。
final class SendableAudioPlayerBox: @unchecked Sendable {
    let player: AVAudioPlayer
    init(_ player: AVAudioPlayer) {
        self.player = player
    }
}

extension WordPhonicsPlayer: AVAudioPlayerDelegate {
    /// AVAudioPlayer 回调可能在非主线程到达。与 `AVSpeechSynthesizerDelegate`
    /// 保持同一桥接模式（评审 Consider 3）：`nonisolated` 接收 + 主队列投递，
    /// @MainActor 状态只在主线程读写；SWIFT_VERSION 5 下可编过，升级 Swift 6
    /// 严格并发时不再要求协议符合方整体隔离。
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let box = SendableAudioPlayerBox(player)
        DispatchQueue.main.async {
            self.handleAudioPlayerDidFinish(box.player, successfully: flag)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let box = SendableAudioPlayerBox(player)
        DispatchQueue.main.async {
            self.handleAudioPlayerDecodeError(box.player)
        }
    }
}

extension WordPhonicsPlayer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        // 回调线程单次锁下原子判定并同步停止过期 utterance：didStart 前 stopSpeaking
        // 不摘除已排队段，过期段仍会进入 didStart；在回调线程立即停止可阻止合成器
        // 提交后续排队段。注意：didStart 内的 stop 只冲刷尚未提交的 utterance，已
        // 提交的当前段会存活（第三轮机制探针实测）——因此重入队决策不在这里做，
        // 而由当前段自己的终态回调按「didStart 是否到达 + 冲刷确认」判定（见
        // handleDidStart 文档注释），避免无条件重建造成重复发声。判定结果随
        // handleDidStart 传递：主线程不得再次 stopSpeaking（它不按 utterance 作用域
        // 生效，可能误杀存活或新开始的当前段，第三轮评审发现 2.1）。
        // 回主线程用 DispatchQueue.main.async 严格 FIFO 投递：非结构化的
        // Task { @MainActor } 不保证回调顺序，didFinish/didCancel 先于 didStart
        // 执行会把已发声段误判为未发声（第三轮评审发现 2.4）。
        let decision = utteranceGate.evaluateDidStart(utterance)
        if decision != .active {
            synthesizer.stopSpeaking(at: .immediate)
            utteranceGate.recordFlushStopCompleted()
        }
        let box = SendableUtteranceBox(utterance)
        DispatchQueue.main.async {
            self.handleDidStart(for: box.utterance, gateDecision: decision)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let box = SendableUtteranceBox(utterance)
        DispatchQueue.main.async {
            self.handleDidFinish(for: box.utterance)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let box = SendableUtteranceBox(utterance)
        DispatchQueue.main.async {
            self.handleDidCancel(for: box.utterance)
        }
    }
}
