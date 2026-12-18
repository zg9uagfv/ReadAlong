import AVFoundation
import Foundation
import NaturalLanguage

enum EnglishAccent: String, CaseIterable, Identifiable {
    case american = "美式英语"
    case british = "英式英语"

    var id: Self { self }

    var title: String {
        switch self {
        case .american: return L10n.t("美式英语", "US English")
        case .british: return L10n.t("英式英语", "UK English")
        }
    }

    var languageCode: String {
        switch self {
        case .american: return "en-US"
        case .british: return "en-GB"
        }
    }
}

struct EnglishVoiceOption: Identifiable, Hashable {
    let identifier: String
    let name: String
    let language: String
    let quality: AVSpeechSynthesisVoiceQuality
    /// 是否新奇声音：构造时由 `isNoveltyVoice(_:)` 的同一判定（voiceTraits +
    /// 标识前缀/名称集合）得出，使选项级判定（设置选择器、回退选声、口音切换）
    /// 与静态判定（播放选定层）共享同一事实来源，不再各自推导（第四轮评审发现 2）。
    let isNoveltyVoice: Bool

    var id: String { identifier }
    var displayName: String {
        let qualityName: String
        switch quality {
        case .premium: qualityName = "Premium"
        case .enhanced: qualityName = "Enhanced"
        default: qualityName = L10n.t("标准", "Standard")
        }
        return "\(name) · \(qualityName)"
    }

    private static let noveltyVoiceNames: Set<String> = [
        "Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos",
        "Eddy", "Fred", "Flo", "Good News", "Grandma", "Grandpa", "Jester",
        "Junior", "Kathy", "Organ", "Ralph", "Reed", "Rocko", "Sandy",
        "Shelley", "Superstar", "Trinoids", "Whisper", "Wobble", "Zarvox"
    ]

    /// 新奇声音的标识前缀：Eloquence（neural 新奇音色）。名称集合在 iOS 上可能因
    /// 本地化后缀失配（如 "Eddy (English (US))"），前缀与 voiceTraits 是更可靠的判定。
    /// `com.apple.speech.synthesis.voice.` 不在其列：该命名空间下也有 Alex、Victoria、
    /// Bruce 等自然声音，整段前缀黑名单会误伤（第四轮评审发现 2）。
    private static let noveltyIdentifierPrefixes = [
        "com.apple.eloquence.",
    ]

    /// 遗留 MacinTalk 机器音色的精确标识：Fred/Junior/Kathy/Ralph。这四个机器音色
    /// 不携带系统 `voiceTraits.contains(.isNoveltyVoice)` 特征，但同属不适合教学
    /// 发音演示的机器音色，按精确标识排除；该命名空间下其余声音（Alex 等）是
    /// 自然声音，不排除（第四轮评审发现 2，宿主 voiceTraits 实测）。
    private static let legacyRoboticVoiceIdentifiers: Set<String> = [
        "com.apple.speech.synthesis.voice.Fred",
        "com.apple.speech.synthesis.voice.Junior",
        "com.apple.speech.synthesis.voice.Kathy",
        "com.apple.speech.synthesis.voice.Ralph",
    ]

    private static let preferredNaturalNames: [String] = [
        "Samantha", "Alex", "Nicky", "Aaron", "Ava", "Allison", "Susan",
        "Tom", "Zoe", "Daniel", "Serena", "Kate"
    ]

    /// 新奇声音（Eloquence 等，如 Eddy、Bad News）不适合教学发音演示；
    /// 拼读声音选择会排除这些声音，见 `WordPhonicsPlayer.voice(for:selectedVoiceIdentifier:)`。
    /// 选项上的 `isNoveltyVoice` 为构造时按 `isNoveltyVoice(_:)` 判定的存储值
    /// （第四轮评审发现 2：与静态判定共享同一事实来源）。

    private static func isNoveltyIdentifier(_ identifier: String) -> Bool {
        noveltyIdentifierPrefixes.contains { identifier.hasPrefix($0) }
            || legacyRoboticVoiceIdentifiers.contains(identifier)
    }

    /// 给定系统声音是否为新奇（Eloquence 等）声音。产品语音设置可能明确选中
    /// 这类声音；教学播放的所有路径统一排除，包括「用户选定声音」层与各级回退。
    /// 判定叠加三层：系统 voiceTraits（iOS 17+/macOS 14+）、标识前缀、名称集合。
    static func isNoveltyVoice(_ voice: AVSpeechSynthesisVoice) -> Bool {
        if #available(iOS 17.0, macOS 14.0, *) {
            if voice.voiceTraits.contains(.isNoveltyVoice) { return true }
        }
        return isNoveltyIdentifier(voice.identifier) || noveltyVoiceNames.contains(voice.name)
    }

    static func available(for accent: EnglishAccent) -> [EnglishVoiceOption] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.caseInsensitiveCompare(accent.languageCode) == .orderedSame }
            .map {
                EnglishVoiceOption(
                    identifier: $0.identifier,
                    name: $0.name,
                    language: $0.language,
                    quality: $0.quality,
                    isNoveltyVoice: isNoveltyVoice($0)
                )
            }
            .sorted { compareVoices(nameA: $0.name, qualityA: $0.quality, nameB: $1.name, qualityB: $1.quality) }
    }

    /// 文章朗读的回退选声（`makeUtterance`/`makeChildUtterance`）：质量优先——
    /// 该语言精确匹配（语言码大小写不敏感一致）声音中排序最高且非新奇的一个
    /// （`available(for:)` 已按质量优先排序：Premium > Enhanced > Standard），
    /// 确保已下载的高质量声音不被 Compact 系统默认声音遮蔽（第四轮评审发现 4）；
    /// 无非新奇精确匹配时回退该语言系统默认声音（完全一致 + 非新奇）；都没有时
    /// 返回 nil：utterance 不设声音，由合成器按自身默认发声（宿主没有任何匹配
    /// 口音的语音时的最后行为，不再显式选择可能不符的声音）。
    /// 与拼读播放口径不同：`WordPhonicsPlayer.voice(for:selectedVoiceIdentifier:)`
    /// 优先系统默认声音（用户试听确认的 Samantha 原型），文章朗读优先质量。
    static func fallbackVoice(for accent: EnglishAccent) -> AVSpeechSynthesisVoice? {
        for option in available(for: accent) where !option.isNoveltyVoice {
            guard let voice = AVSpeechSynthesisVoice(identifier: option.identifier) else { continue }
            return voice
        }
        if let systemDefault = AVSpeechSynthesisVoice(language: accent.languageCode),
           systemDefault.language.caseInsensitiveCompare(accent.languageCode) == .orderedSame,
           !isNoveltyVoice(systemDefault) {
            return systemDefault
        }
        return nil
    }

    private static func compareVoices(
        nameA: String,
        qualityA: AVSpeechSynthesisVoiceQuality,
        nameB: String,
        qualityB: AVSpeechSynthesisVoiceQuality
    ) -> Bool {
        if qualityRank(qualityA) != qualityRank(qualityB) {
            return qualityRank(qualityA) > qualityRank(qualityB)
        }
        let tierA = naturalnessTier(nameA)
        let tierB = naturalnessTier(nameB)
        if tierA != tierB {
            return tierA > tierB
        }
        if tierA == 2,
           let idxA = preferredNaturalNames.firstIndex(of: nameA),
           let idxB = preferredNaturalNames.firstIndex(of: nameB),
           idxA != idxB {
            return idxA < idxB
        }
        return nameA.localizedCaseInsensitiveCompare(nameB) == .orderedAscending
    }

    private static func naturalnessTier(_ name: String) -> Int {
        if preferredNaturalNames.contains(name) { return 2 }
        if noveltyVoiceNames.contains(name) { return 0 }
        return 1
    }

    private static func qualityRank(_ quality: AVSpeechSynthesisVoiceQuality) -> Int {
        switch quality {
        case .premium: return 3
        case .enhanced: return 2
        default: return 1
        }
    }
}

/// 合成器回调线程向主线程投递非 Sendable `AVSpeechUtterance` 的桥接盒。
/// 安全性依据：合成器保证 utterance 生命周期覆盖其全部 delegate 回调；本盒只
/// 携带对象引用跨线程，主线程仅做身份比较（`===`/`ObjectIdentifier`）与状态机
/// 读写，不并发访问 utterance 的可变内部字段（合成器内部读取文本/声音字段与
/// 主线程读取对象内存地址互不冲突），故无数据竞争。盒子只为满足
/// `DispatchQueue.main.async` 闭包的 `@Sendable` 捕获检查，不改变任何语义。
final class SendableUtteranceBox: @unchecked Sendable {
    let utterance: AVSpeechUtterance
    init(_ utterance: AVSpeechUtterance) {
        self.utterance = utterance
    }
}

/// didStart 回调线程闸门评估结果。
enum SpeechUtteranceGateDecision {
    /// 活动请求：交回主线程按正常状态机处理。
    case active
    /// 过期 utterance：调用方已在回调线程同步停止。
    case stale
    /// 暂停保持中的当前请求：调用方已在回调线程同步停止（不得出声）。
    case heldCurrent
}

/// 线程安全的 utterance 身份闸门。
///
/// AVSpeechSynthesizer 的 delegate 回调不保证在主线程投递，而完整播放状态机位于
/// 主线程。实测（第一至三轮机制探针）：didStart 前 `stopSpeaking(.immediate)`
/// 返回 false 且不摘除已排队的 utterance，过期 utterance 仍会进入 didStart；
/// 若等跳回主线程再停止，合成器可能已把后续排队段提交到内部流水线。因此
/// didStart 回调在回调线程上先经本闸门单次锁下原子判定（`evaluateDidStart`，
/// 避免过期/保持两次分开加锁读到不一致快照的 TOCTOU）并同步停止过期/保持中的
/// utterance，再跳回主线程执行完整状态机处理（身份守卫忽略过期回调）。
/// 注意：didStart 内的 stop 只冲刷尚未提交的 utterance，已提交的当前请求会
/// 存活并自行发声——重复发声的根因是旧实现从过期 didStart 无条件重入队，
/// 现改由 finish()/终态回调按「didStart 是否到达 + 入队后确有冲刷停止 +
/// 未重试过」确认冲刷后至多重入队一次（第三轮评审发现 1/2）。
///
/// 闸门保存判定所需的身份快照与冲刷停止计数：主线程代码在 activeUtterances /
/// currentUtterance / isQueuedSpeechPauseHeld 变更后调用 `update(...)` 同步，
/// 回调线程在锁下读取。可变状态全部由 `lock` 保护，故可标记为 Sendable 供
/// nonisolated 回调访问。
final class SpeechUtteranceStaleGate: @unchecked Sendable {
    private let lock = NSLock()
    private var activeIDs: Set<ObjectIdentifier> = []
    private var currentID: ObjectIdentifier?
    private var holdActive = false
    /// 冲刷停止的在途/已完成两个计数（第四轮评审发现 1 的基线竞态修复）。
    /// 旧实现只在回调线程闸门判定时递增单一计数，而调用方的 `stopSpeaking`
    /// 在判定解锁之后才执行：主线程可能在「已计数、未停止」的空隙里入队新
    /// 请求并快照基线，随后那次停止把新请求冲刷掉，终态确认却因「计数未超过
    /// 基线」误判为无冲刷证据，假性失败/静默丢弃有效请求。
    /// - `inFlightFlushStops`：闸门判定（.stale/.heldCurrent）时递增，表示
    ///   「已判定要冲刷停止、调用方即将执行 stopSpeaking」；
    /// - `completedFlushStops`：调用方在回调线程 `stopSpeaking(at: .immediate)`
    ///   返回后经 `recordFlushStopCompleted()` 递增。
    /// 入队新请求时以 `completedFlushStops` 为基线；终态冲刷确认按
    /// `hasFlushStop(since:)` 判定——基线之后有已完成的冲刷停止，或仍有
    /// 在途的冲刷停止，二者任一成立即授权（在途停止必然冲刷其后入队的请求）。
    private var inFlightFlushStops = 0
    private var completedFlushStops = 0

    /// 主线程调用：状态变更后同步快照。必须在 `synthesizer.speak(...)` 之前调用，
    /// 否则新请求的 didStart 可能被误判为过期而被同步停止。
    func update(activeIDs: Set<ObjectIdentifier>, currentID: ObjectIdentifier?, holdActive: Bool) {
        lock.lock()
        self.activeIDs = activeIDs
        self.currentID = currentID
        self.holdActive = holdActive
        lock.unlock()
    }

    /// 回调线程调用：单次锁下原子判定过期与暂停保持状态。判定为 .stale/.heldCurrent
    /// 时调用方必须立即在回调线程同步停止该 utterance，并在 `stopSpeaking` 返回后
    /// 调用 `recordFlushStopCompleted()`（判定与在途计数原子一致，调用方不会在
    /// 判定后跳过停止）。
    func evaluateDidStart(_ utterance: AVSpeechUtterance) -> SpeechUtteranceGateDecision {
        let id = ObjectIdentifier(utterance)
        lock.lock()
        defer { lock.unlock() }
        guard activeIDs.contains(id) else {
            inFlightFlushStops += 1
            return .stale
        }
        if holdActive, currentID == id {
            inFlightFlushStops += 1
            return .heldCurrent
        }
        return .active
    }

    /// 回调线程调用：`stopSpeaking(at: .immediate)` 返回后记录一次冲刷停止完成，
    /// 与 `evaluateDidStart` 的在途递增一一对应。
    func recordFlushStopCompleted() {
        lock.lock()
        defer { lock.unlock() }
        inFlightFlushStops = max(0, inFlightFlushStops - 1)
        completedFlushStops += 1
    }

    /// 主线程调用：入队新请求前取冲刷停止基线（已完成的冲刷停止累计值）。
    /// 必须在 `synthesizer.speak(...)` 之前调用。
    var flushStopBaseline: Int {
        lock.lock()
        defer { lock.unlock() }
        return completedFlushStops
    }

    /// 主线程调用：自基线以来是否发生过冲刷停止（含仍在途、`stopSpeaking`
    /// 尚未返回的停止）。终态冲刷确认重入队判定使用。
    func hasFlushStop(since baseline: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return completedFlushStops > baseline || inFlightFlushStops > 0
    }
}

@MainActor
final class SpeechController: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    private static let pronounIPattern = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}])I(?![\p{L}\p{N}'’])"#
    )

    @Published private(set) var isSpeaking = false
    @Published private(set) var isPaused = false
    @Published private(set) var isReadingArticle = false
    @Published private(set) var currentSpokenWordIndex: Int?
    @Published private(set) var lastError: String?

    private let synthesizer = AVSpeechSynthesizer()
    private var activeUtterances: Set<ObjectIdentifier> = []
    /// 回调线程过期闸门：didStart 在回调线程同步判定并停止过期/保持中的
    /// utterance，阻止合成器把后续排队段提交到内部流水线。重复发声的根因
    /// 是旧实现从过期 didStart 无条件重入队，现改由 finish() 按「didStart
    /// 是否到达 + 入队后确有冲刷停止 + 未重试过」确认冲刷后至多重入队一次
    /// （见 handleDidStart 文档注释）。
    private let utteranceGate = SpeechUtteranceStaleGate()
    /// 当前入队的合成请求对象：用于识别躲过 didStart 前取消的过期 utterance，
    /// 以及在过期 utterance 冲刷队列后重新入队当前请求。
    private var currentUtterance: AVSpeechUtterance?
    /// 当前请求是否已收到 didStart 并开始发声。finish() 用它识别「当前请求被
    /// 过期 utterance 的 stop 冲刷且从未发声」：被冲刷（终态回调到达但无 didStart）
    /// 才需要重新入队；仍在队列中的当前请求会自行开始，重新入队反而造成重复
    /// 发声（第三轮探针场景 K 的重复根因）。currentUtterance 每次更换时置 false。
    private var currentUtteranceStarted = false
    /// 当前请求入队时的闸门冲刷停止基线（第三轮评审发现 1；第四轮评审发现 1 改为
    /// 「已完成冲刷停止」计数基线，消除判定与 stopSpeaking 执行之间的基线竞态）。
    /// 终态回调到达且 didStart 从未到达时，仅当「入队之后确有冲刷停止（含在途）」
    /// 且未重试过才授权重入队；重试副本保留已重试标记，每请求至多重试一次的上限
    /// 真实成立。无冲刷证据（如音频会话中断、语音资产损坏等非过期原因）时按失败
    /// 干净结束，不再无限重入队。
    private var currentUtteranceFlushBaseline = 0
    private var currentUtteranceRetried = false
    /// 直接单词点读请求的参数：单词点读没有文章/儿童词会话标志，需单独记录，
    /// 过期 utterance 冲刷队列后按原参数重新入队（见 `reEnqueueCurrentRequest()`）。
    private struct DirectWordRequest {
        let text: String
        let accent: EnglishAccent
    }
    private var directWordRequest: DirectWordRequest?
    private var childWords: [String] = []
    private var nextChildWordIndex = 0
    private var childWordPause = 1.0
    private var childAccent = EnglishAccent.american
    private var childSpeed = 0.45
    private var isChildSequenceActive = false
    private var pendingNextWord: DispatchWorkItem?
    private var normalText = ""
    private var normalWordOffset = 0
    private var isNormalSequenceActive = false
    private var normalBaseWordIndex = 0
    private var normalAccent = EnglishAccent.american
    private var normalSpeed = 0.45
    /// 排队未发声的朗读被暂停记录保持中：过期 utterance 的回调到达时保留会话，
    /// 等恢复朗读时从保持位置重启，而不是直接结束。
    private var isQueuedSpeechPauseHeld = false
    /// 暂停保持的 utterance 已在 didStart 被停止且队列被冲刷（其结束回调可能尚未到达）。
    private var heldUtteranceFlushed = false
    private var selectedVoiceIdentifier: String?
    private var elevenLabsSettings: ElevenLabsSpeechSettings?
    private var deepgramSettings: DeepgramSpeechSettings?
    private var elevenLabsPlayer: AVAudioPlayer?
    private var elevenLabsTask: Task<Void, Never>?
    private var elevenLabsActiveChildSynthesisTask: Task<ElevenLabsSpeechService.TimedAudio, Error>?
    private var elevenLabsPrefetchTask: Task<ElevenLabsSpeechService.TimedAudio, Error>?
    private var elevenLabsPrefetchStartIndex: Int?
    private var elevenLabsProgressTask: Task<Void, Never>?
    private var elevenLabsWordStartTimes: [TimeInterval] = []
    private var elevenLabsChunkBaseWordIndex = 0
    private var elevenLabsRequestID = UUID()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(
        _ text: String,
        accent: EnglishAccent,
        speed: Double,
        childMode: Bool = false,
        wordPause: Double = 1.0,
        voiceIdentifier: String? = nil,
        elevenLabsSettings: ElevenLabsSpeechSettings? = nil,
        deepgramSettings: DeepgramSpeechSettings? = nil
    ) {
        let content = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }

        resetChildSequence()
        isNormalSequenceActive = false
        isQueuedSpeechPauseHeld = false
        heldUtteranceFlushed = false
        currentUtterance = nil
        currentUtteranceStarted = false
        directWordRequest = nil
        activeUtterances.removeAll()
        updateUtteranceGate()
        synthesizer.stopSpeaking(at: .immediate)
        stopElevenLabsPlayback()
        isSpeaking = true
        isPaused = false
        isReadingArticle = true
        lastError = nil
        currentSpokenWordIndex = nil
        selectedVoiceIdentifier = voiceIdentifier
        self.elevenLabsSettings = elevenLabsSettings
        self.deepgramSettings = deepgramSettings

        if childMode {
            childWords = content.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).map(String.init)
            nextChildWordIndex = 0
            childWordPause = wordPause
            childAccent = accent
            childSpeed = speed
            isChildSequenceActive = true
            if elevenLabsSettings != nil || deepgramSettings != nil { startElevenLabsChildChunk() }
            else { speakNextChildWord() }
        } else {
            if let elevenLabsSettings { startElevenLabsSpeech(content, accent: accent, speed: speed, settings: elevenLabsSettings, baseWordIndex: 0) }
            else if let deepgramSettings { startDeepgramSpeech(content, accent: accent, speed: speed, settings: deepgramSettings, baseWordIndex: 0) }
            else { startNormalSpeech(content, accent: accent, speed: speed, baseWordIndex: 0) }
        }
    }

    func updatePlaybackSettings(accent: EnglishAccent, speed: Double, wordPause: Double, voiceIdentifier: String?) {
        guard isSpeaking else { return }
        selectedVoiceIdentifier = voiceIdentifier
        if elevenLabsSettings != nil || deepgramSettings != nil {
            if isChildSequenceActive {
                let synthesisChanged = childSpeed != speed || childWordPause != wordPause
                childAccent = accent
                childSpeed = speed
                childWordPause = wordPause
                if synthesisChanged {
                    elevenLabsPrefetchTask?.cancel()
                    elevenLabsPrefetchTask = nil
                    elevenLabsPrefetchStartIndex = nil
                }
                if pendingNextWord != nil {
                    scheduleNextElevenLabsChildChunk()
                }
            }
            // Audio already returned by ElevenLabs cannot change synthesis speed.
            return
        }
        if isChildSequenceActive {
            childAccent = accent
            childSpeed = speed
            childWordPause = wordPause
            pendingNextWord?.cancel()
            pendingNextWord = nil

            let hadActiveUtterance = !activeUtterances.isEmpty
            if isPaused {
                // 暂停中（含 didStart 前保持）：只记录参数与重启位置，绝不入队
                // 发声（第三轮评审发现 5.1）。清空队列与在途 utterance；被保持
                // utterance 的 didStart 稍后到达时因不在活动集合而被闸门判过期
                // 并同步停止，不会出声。恢复朗读经 togglePause 的儿童模式
                // 空队列分支 scheduleNextChildWord，从记录位置以新参数重启。
                activeUtterances.removeAll()
                synthesizer.stopSpeaking(at: .immediate)
                currentUtterance = nil
                currentUtteranceStarted = false
                if hadActiveUtterance || heldUtteranceFlushed {
                    // 在途/被保持的 utterance 对应词 nextChildWordIndex - 1：
                    // 回退一格，恢复时重读该词（仅此时回退；pendingNextWord
                    // 对应词尚未分配 utterance，不得回退）。
                    // heldUtteranceFlushed 覆盖「保持请求的终态回调已到达」的
                    // 形态（第五轮评审发现 1）：finish() 已把该词出队并置已冲刷，
                    // activeUtterances 已空，hadActiveUtterance 为 false——不回退
                    // 则恢复时非末词被静默跳过、末词会话永久挂起。重复设置变更
                    // 幂等：本分支末尾清除 heldUtteranceFlushed 且 activeUtterances
                    // 已空，不会二次回退。
                    nextChildWordIndex = max(0, nextChildWordIndex - 1)
                }
                isQueuedSpeechPauseHeld = false
                heldUtteranceFlushed = false
                // 闸门快照在全部状态变更之后同步（第五轮评审低严重度附注）：
                // 快照与恢复/结束路径读到的会话状态一致。activeUtterances 已空，
                // 被保持 utterance 的迟到 didStart 无论落在快照更新前后都判过期
                // 或保持并同步停止，不会出声。
                updateUtteranceGate()
                return
            }
            if hadActiveUtterance {
                activeUtterances.removeAll()
                updateUtteranceGate()
                synthesizer.stopSpeaking(at: .immediate)
                nextChildWordIndex = max(0, nextChildWordIndex - 1)
                speakNextChildWord()
            } else {
                scheduleNextChildWord()
            }
        } else if isNormalSequenceActive {
            let source = normalText as NSString
            let offset = min(normalWordOffset, source.length)
            let remaining = source.substring(from: offset)
            let baseWordIndex = currentSpokenWordIndex ?? normalBaseWordIndex
            activeUtterances.removeAll()
            updateUtteranceGate()
            synthesizer.stopSpeaking(at: .immediate)
            if isPaused {
                // 暂停中（含 didStart 前保持）：只记录参数与重启位置，绝不入队
                // 发声（第三轮评审发现 5.2）。标记保持 + 已冲刷：恢复朗读经
                // togglePause 的保持分支从记录位置以新参数重启；被保持
                // utterance 的 didStart 稍后到达时因不在活动集合而被闸门判
                // 过期并同步停止，不会双声。
                normalText = remaining
                normalWordOffset = 0
                normalBaseWordIndex = baseWordIndex
                normalAccent = accent
                normalSpeed = speed
                currentUtterance = nil
                currentUtteranceStarted = false
                isQueuedSpeechPauseHeld = true
                heldUtteranceFlushed = true
                return
            }
            startNormalSpeech(remaining, accent: accent, speed: speed, baseWordIndex: baseWordIndex)
        }
    }

    func speakWord(_ word: String, accent: EnglishAccent, voiceIdentifier: String? = nil, elevenLabsSettings: ElevenLabsSpeechSettings? = nil, deepgramSettings: DeepgramSpeechSettings? = nil) {
        resetChildSequence()
        isNormalSequenceActive = false
        isQueuedSpeechPauseHeld = false
        heldUtteranceFlushed = false
        currentUtterance = nil
        currentUtteranceStarted = false
        directWordRequest = nil
        activeUtterances.removeAll()
        updateUtteranceGate()
        synthesizer.stopSpeaking(at: .immediate)
        stopElevenLabsPlayback()
        isSpeaking = true
        isPaused = false
        isReadingArticle = false
        lastError = nil
        currentSpokenWordIndex = nil
        selectedVoiceIdentifier = voiceIdentifier
        self.elevenLabsSettings = elevenLabsSettings
        self.deepgramSettings = deepgramSettings
        if let elevenLabsSettings {
            startElevenLabsSpeech(word, accent: accent, speed: 0.42, settings: elevenLabsSettings, baseWordIndex: 0)
            return
        }
        if let deepgramSettings {
            startDeepgramSpeech(word, accent: accent, speed: 0.42, settings: deepgramSettings, baseWordIndex: 0)
            return
        }
        enqueueDirectWord(word, accent: accent)
    }

    /// 入队直接单词点读的 utterance，不触碰会话状态：也用于过期 utterance
    /// 冲刷队列后按原参数重新入队，避免递归调用会清空状态的公开 API。
    /// 单词点读是词典式发音，使用标准强读；弱读只用于句中有上下文的儿童模式逐词朗读。
    /// `isRetry`：冲刷确认重入队（第四轮评审发现 1）置 true，保留
    /// `currentUtteranceRetried = true` 使每请求至多一次的 Retry 上限真实生效；
    /// 仅全新请求入口（`speakWord` 等）以默认 false 重置重试标记。
    private func enqueueDirectWord(_ word: String, accent: EnglishAccent, isRetry: Bool = false) {
        let utterance = makeUtterance(word, accent: accent, speed: 0.42)
        directWordRequest = DirectWordRequest(text: word, accent: accent)
        activeUtterances.insert(ObjectIdentifier(utterance))
        currentUtterance = utterance
        currentUtteranceStarted = false
        currentUtteranceFlushBaseline = utteranceGate.flushStopBaseline
        if !isRetry {
            currentUtteranceRetried = false
        }
        updateUtteranceGate()
        synthesizer.speak(utterance)
    }

    func togglePause() {
        if let elevenLabsPlayer {
            if elevenLabsPlayer.isPlaying {
                elevenLabsPlayer.pause()
                isPaused = true
            } else if isPaused {
                elevenLabsPlayer.play()
                isPaused = false
            }
            return
        }
        // 普通模式在线 TTS 合成在途（尚未出声）：切换暂停/恢复；合成完成后由
        // isPaused 检查决定是否播放，避免合成结束在拼读等新播放上覆盖出声。
        if isNormalSequenceActive, elevenLabsTask != nil, elevenLabsPlayer == nil {
            isPaused.toggle()
            return
        }
        if isChildSequenceActive, elevenLabsSettings != nil || deepgramSettings != nil {
            if isPaused {
                isPaused = false
                if elevenLabsTask == nil { scheduleNextElevenLabsChildChunk() }
            } else {
                pendingNextWord?.cancel()
                pendingNextWord = nil
                isPaused = true
            }
            return
        }
        if synthesizer.isPaused {
            if synthesizer.continueSpeaking() {
                isPaused = false
            }
        } else if isPaused, isQueuedSpeechPauseHeld {
            // 恢复 didStart 前暂停保持的朗读。
            isQueuedSpeechPauseHeld = false
            isPaused = false
            // 用户恢复是播放控制动作，不消耗本请求的自动冲刷重试额度；若恢复
            // 与 heldCurrent 的主线程回调交错，finish() 仍可按冲刷证据恢复一次。
            currentUtteranceRetried = false
            updateUtteranceGate()
            if heldUtteranceFlushed {
                // 保持的 utterance 已在 didStart 被停止且队列被冲刷：从保持位置重启。
                heldUtteranceFlushed = false
                reEnqueueCurrentRequest(isRetry: false)
            }
            // 保持的 utterance 仍在队列中（didStart 尚未到达）：它会自然开始发声，无需重新入队。
        } else if isPaused, isChildSequenceActive, activeUtterances.isEmpty {
            isPaused = false
            scheduleNextChildWord()
        } else if synthesizer.isSpeaking {
            if synthesizer.pauseSpeaking(at: .immediate) {
                isPaused = true
            }
        } else if currentUtterance != nil {
            // 已入队但尚未发声（didStart 前）：实测无法暂停或取消该 utterance；
            // 记录暂停保持，待其 didStart 到达时停止，恢复时从保持位置重启。
            isPaused = true
            isQueuedSpeechPauseHeld = true
            updateUtteranceGate()
        } else if isChildSequenceActive, pendingNextWord != nil {
            pendingNextWord?.cancel()
            pendingNextWord = nil
            isPaused = true
        }
    }

    /// Restarts the current article at a word boundary so the reader can scrub
    /// through text progress without AVSpeechSynthesizer needing random access.
    func seek(
        toWordAt requestedIndex: Int,
        in text: String,
        accent: EnglishAccent,
        speed: Double,
        childMode: Bool,
        wordPause: Double,
        voiceIdentifier: String?,
        elevenLabsSettings: ElevenLabsSpeechSettings? = nil,
        deepgramSettings: DeepgramSpeechSettings? = nil
    ) {
        let words = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace || $0.isNewline })
            .map(String.init)
        guard !words.isEmpty else { return }

        let index = min(max(0, requestedIndex), words.count - 1)
        resetChildSequence()
        isNormalSequenceActive = false
        isQueuedSpeechPauseHeld = false
        heldUtteranceFlushed = false
        currentUtterance = nil
        currentUtteranceStarted = false
        directWordRequest = nil
        activeUtterances.removeAll()
        updateUtteranceGate()
        synthesizer.stopSpeaking(at: .immediate)
        stopElevenLabsPlayback()
        isSpeaking = true
        isPaused = false
        isReadingArticle = true
        lastError = nil
        currentSpokenWordIndex = index
        selectedVoiceIdentifier = voiceIdentifier
        self.elevenLabsSettings = elevenLabsSettings
        self.deepgramSettings = deepgramSettings

        if childMode {
            childWords = words
            nextChildWordIndex = index
            childWordPause = wordPause
            childAccent = accent
            childSpeed = speed
            isChildSequenceActive = true
            if elevenLabsSettings != nil || deepgramSettings != nil { startElevenLabsChildChunk() }
            else { speakNextChildWord() }
        } else {
            let content = words[index...].joined(separator: " ")
            if let elevenLabsSettings { startElevenLabsSpeech(content, accent: accent, speed: speed, settings: elevenLabsSettings, baseWordIndex: index) }
            else if let deepgramSettings { startDeepgramSpeech(content, accent: accent, speed: speed, settings: deepgramSettings, baseWordIndex: index) }
            else { startNormalSpeech(content, accent: accent, speed: speed, baseWordIndex: index) }
        }
    }

    func stop() {
        resetChildSequence()
        isNormalSequenceActive = false
        isQueuedSpeechPauseHeld = false
        heldUtteranceFlushed = false
        currentUtterance = nil
        currentUtteranceStarted = false
        directWordRequest = nil
        activeUtterances.removeAll()
        updateUtteranceGate()
        synthesizer.stopSpeaking(at: .immediate)
        stopElevenLabsPlayback()
        elevenLabsSettings = nil
        deepgramSettings = nil
        isSpeaking = false
        isPaused = false
        isReadingArticle = false
        currentSpokenWordIndex = nil
    }

    // AVSpeechSynthesizerDelegate 回调不保证主线程投递：按 nonisolated 实现，
    // 只触碰 Sendable 的闸门快照，完整状态机经 DispatchQueue.main.async 回主线程
    // （严格 FIFO）。此前缺少 nonisolated 时编译器按 main-actor 隔离处理，
    // 既产生 #ConformanceIsolation 警告，也不约束回调只访问非隔离状态
    // （第三轮评审发现 3）。
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let box = SendableUtteranceBox(utterance)
        DispatchQueue.main.async {
            self.finish(box.utterance)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        // 回调线程单次锁下原子判定并同步停止过期或保持中的 utterance：didStart 前
        // stopSpeaking 不摘除已排队段，过期段仍会进入 didStart；在回调线程立即停止
        // 可阻止合成器提交后续排队段。判定结果随 handleDidStart 传递：闸门已停止时
        // 主线程不得再次 stopSpeaking——stopSpeaking 不按 utterance 作用域生效，
        // 第二次调用可能杀死存活的或新开始的当前请求（第三轮评审发现 2）。
        let decision = utteranceGate.evaluateDidStart(utterance)
        if decision != .active {
            synthesizer.stopSpeaking(at: .immediate)
            utteranceGate.recordFlushStopCompleted()
        }
        let box = SendableUtteranceBox(utterance)
        DispatchQueue.main.async {
            self.handleDidStart(box.utterance, gateDecision: decision)
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === elevenLabsPlayer else { return }
        elevenLabsPlayer = nil
        finishElevenLabsPlayback()
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let box = SendableUtteranceBox(utterance)
        DispatchQueue.main.async {
            self.finish(box.utterance)
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let box = SendableUtteranceBox(utterance)
        let location = characterRange.location
        DispatchQueue.main.async {
            guard self.isNormalSequenceActive,
                  self.activeUtterances.contains(ObjectIdentifier(box.utterance)) else { return }
            self.normalWordOffset = location
            let source = self.normalText as NSString
            let safeLocation = min(location, source.length)
            let prefix = source.substring(to: safeLocation)
            let precedingWords = prefix.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
            self.currentSpokenWordIndex = self.normalBaseWordIndex + precedingWords
        }
    }

    private func makeUtterance(_ text: String, accent: EnglishAccent, speed: Double) -> AVSpeechUtterance {
        // Some system voices announce a standalone uppercase "I" as "capital I".
        // Annotate the pronoun in place so speech delegate ranges still match
        // the article text used for highlighting and seeking.
        let attributed = NSMutableAttributedString(string: text)
        let ipaKey = NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute)
        for match in Self.pronounIPattern.matches(in: text, range: NSRange(location: 0, length: attributed.length)) {
            attributed.addAttribute(ipaKey, value: "aɪ", range: match.range)
        }
        let utterance = AVSpeechUtterance(attributedString: attributed)
        if let selectedVoiceIdentifier,
           let selected = AVSpeechSynthesisVoice(identifier: selectedVoiceIdentifier),
           selected.language.caseInsensitiveCompare(accent.languageCode) == .orderedSame,
           !EnglishVoiceOption.isNoveltyVoice(selected) {
            utterance.voice = selected
        } else {
            utterance.voice = EnglishVoiceOption.fallbackVoice(for: accent)
        }
        utterance.rate = Float(speed)
        utterance.pitchMultiplier = 1.0
        return utterance
    }

    private func finish(_ utterance: AVSpeechUtterance) {
        let wasCurrent = utterance === currentUtterance
        let wasStarted = currentUtteranceStarted
        guard activeUtterances.remove(ObjectIdentifier(utterance)) != nil else { return }
        if wasCurrent {
            currentUtterance = nil
            currentUtteranceStarted = false
        }
        updateUtteranceGate()
        if activeUtterances.isEmpty {
            if isQueuedSpeechPauseHeld {
                // 暂停保持中：会话与位置保留，等恢复朗读时从保持位置重启，不在此结束。
                // 保持的请求终态回调到达且 didStart 从未到达：它已被过期 utterance
                // 的 stop 冲刷，标记已冲刷，恢复朗读时从保持位置重新入队。
                if wasCurrent, !wasStarted {
                    heldUtteranceFlushed = true
                }
                return
            }
            if wasCurrent, !wasStarted {
                // 冲刷确认重入队（第三轮评审发现 1；第四轮评审发现 1 使每请求
                // 至多一次的 Retry 上限与竞态安全的冲刷证据真实生效）：仅当本
                // 请求入队之后确有冲刷停止（已完成的，或仍在途、stopSpeaking
                // 尚未返回的）且本请求未重试过时，才从保持位置重新入队一次。
                // 无冲刷证据的终态（音频会话中断、语音资产损坏、合成失败等）
                // 或重试已耗尽时按失败干净结束。重试副本以新基线入队并保留
                // 已重试标记：不再授权第二次重试，上限真实成立。
                if utteranceGate.hasFlushStop(since: currentUtteranceFlushBaseline),
                   !currentUtteranceRetried {
                    currentUtteranceRetried = true
                    if reEnqueueCurrentRequest(isRetry: true) {
                        return
                    }
                }
                // 第四轮评审发现 5：重入队未获授权或重试耗尽时干净结束会话，
                // 不再落入 scheduleNextChildWord() 静默跳过剩余儿童词。
                endSpeechSession()
                return
            }
            if isChildSequenceActive, nextChildWordIndex < childWords.count {
                scheduleNextChildWord()
            } else {
                endSpeechSession()
            }
        }
    }

    /// 会话结束清理：清空全部会话语义状态。闸门冲刷计数不受会话影响
    /// （只增不减），故此处不重置。
    private func endSpeechSession() {
        resetChildSequence()
        isNormalSequenceActive = false
        directWordRequest = nil
        isSpeaking = false
        isPaused = false
        isReadingArticle = false
        currentSpokenWordIndex = nil
    }

    /// 主线程专用：闸门相关状态变更后同步回调线程快照。入队路径必须在
    /// `synthesizer.speak(...)` 之前调用；会话重置与结束路径在清空状态后调用。
    private func updateUtteranceGate() {
        utteranceGate.update(
            activeIDs: activeUtterances,
            currentID: currentUtterance.map { ObjectIdentifier($0) },
            holdActive: isQueuedSpeechPauseHeld)
    }

    /// didStart 到达时的竞态处理。实测（第一至三轮探针，Samantha/Daniel）：
    /// didStart 前 `stopSpeaking(.immediate)` 返回 false 且不摘除已排队的 utterance，
    /// 过期 utterance 仍会进入 didStart；didStart 内 `stopSpeaking` 返回 true，但只能
    /// 冲刷合成器尚未提交到内部流水线的 utterance——当前请求若已提交（例如在过期
    /// utterance 已开始发声之后入队），会存活冲刷并自行开始发声（第三轮机制探针
    /// R7/R8 与状态机探针场景 K 实测）。
    ///
    /// 停止只发生在回调线程：`speechSynthesizer(_:didStart:)` 按闸门决定同步停止
    /// 并把决定传入本方法。主线程**绝不**因「过期/保持判定」再次 `stopSpeaking`
    /// ——它不按 utterance 作用域生效，可能误杀已存活或新开始的当前请求
    /// （第三轮评审发现 2）。唯一例外（第四轮评审发现 3.2）：`.active` 判定与
    /// 主线程暂停保持之间的竞态路径中，仅当 `utterance === currentUtterance`
    /// 仍成立（不会有后继请求被误杀）且 `pauseSpeaking` 失败时，才在回调处理中
    /// 停止当前请求转入保持重启。
    /// 当前请求是否被冲刷由它自己的终态回调判定——`finish()` 仅当「是当前请求、
    /// didStart 从未到达、入队后确有冲刷停止且未重试过」时重新入队一次。
    private func handleDidStart(_ utterance: AVSpeechUtterance, gateDecision: SpeechUtteranceGateDecision) {
        switch gateDecision {
        case .active:
            // 活动请求：仅当前且仍在活动集合中的请求标记已开始发声。
            guard activeUtterances.contains(ObjectIdentifier(utterance)) else { return }
            if utterance === currentUtterance {
                if isQueuedSpeechPauseHeld {
                    // 第四轮评审发现 3.2：回调线程判定为活动与主线程 togglePause
                    // 记录暂停保持之间存在竞态——u1 判定为 .active 后、本回调到达
                    // 前，主线程已记录保持。此时 u1 不得出声：立即暂停转入保持。
                    if synthesizer.pauseSpeaking(at: .immediate) {
                        isQueuedSpeechPauseHeld = false
                        currentUtteranceStarted = true
                        updateUtteranceGate()
                    } else {
                        // 暂停失败：停止 u1 并标记已冲刷，恢复朗读时从保持位置
                        // 以当前参数重启（u1 仍是当前请求，此处停止不会误杀后继）。
                        synthesizer.stopSpeaking(at: .immediate)
                        heldUtteranceFlushed = true
                    }
                } else {
                    currentUtteranceStarted = true
                }
            }
        case .stale:
            // 闸门已在回调线程原子判定并同步停止；过期回调的终态会在 finish()
            // 被身份守卫忽略。主线程不再兜底停止（第三轮评审发现 2.1）。
            break
        case .heldCurrent:
            // 闸门已停止保持中的请求（不得出声）。暂停仍保持：标记已冲刷，
            // 恢复朗读时从保持位置以当前参数重启。
            // 身份守卫（第四轮评审发现 3.1）：仅当被停止的确实是当前保持中的
            // 请求时才标记——过期的保持回调不得污染后继请求的保持状态，否则
            // 恢复后继请求时会在已排队请求之上重复入队。
            // 恢复与回调竞态（isQueuedSpeechPauseHeld 已解除）：不标记、不置
            // started——终态回调的 finish() 按冲刷证据授权从保持位置重入队一次
            // （第三轮评审发现 3.1；置 started 会让 finish 静默结束会话）。
            if isQueuedSpeechPauseHeld, utterance === currentUtterance {
                heldUtteranceFlushed = true
            }
        }
    }

    /// 当前请求被冲刷后，按会话状态重建并入队正在进行的请求。
    /// 返回是否实际完成了入队（儿童序列分支的内部 guard 可能拒绝入队）。
    /// 自动冲刷重试以 `isRetry: true` 入队并保留重试上限；用户主动恢复以
    /// `false` 入队，不消耗本请求的自动重试额度。
    @discardableResult
    private func reEnqueueCurrentRequest(isRetry: Bool) -> Bool {
        if isChildSequenceActive {
            // 被冲刷的是 nextChildWordIndex - 1 对应的词，回退一格重新入队。
            nextChildWordIndex = max(0, nextChildWordIndex - 1)
            speakNextChildWord(isRetry: isRetry)
            return currentUtterance != nil
        } else if isNormalSequenceActive {
            startNormalSpeech(
                normalText, accent: normalAccent, speed: normalSpeed,
                baseWordIndex: normalBaseWordIndex, isRetry: isRetry)
            return currentUtterance != nil
        } else if let directWordRequest {
            enqueueDirectWord(directWordRequest.text, accent: directWordRequest.accent, isRetry: isRetry)
            return currentUtterance != nil
        }
        return false
    }

    /// `isRetry`：冲刷确认重入队（第四轮评审发现 1）置 true，保留
    /// `currentUtteranceRetried = true` 使每请求至多一次的 Retry 上限真实生效；
    /// 全新词（序列首词、下一词调度）以默认 false 重置重试标记。
    private func speakNextChildWord(isRetry: Bool = false) {
        pendingNextWord = nil
        guard isChildSequenceActive, !isPaused, nextChildWordIndex < childWords.count else { return }
        let word = childWords[nextChildWordIndex]
        let followingWord = nextChildWordIndex + 1 < childWords.count
            ? childWords[nextChildWordIndex + 1]
            : nil
        currentSpokenWordIndex = nextChildWordIndex
        nextChildWordIndex += 1
        let utterance = makeChildUtterance(
            word,
            followingWord: followingWord,
            accent: childAccent,
            speed: childSpeed
        )
        activeUtterances.insert(ObjectIdentifier(utterance))
        currentUtterance = utterance
        currentUtteranceStarted = false
        currentUtteranceFlushBaseline = utteranceGate.flushStopBaseline
        if !isRetry {
            currentUtteranceRetried = false
        }
        updateUtteranceGate()
        synthesizer.speak(utterance)
    }

    private func scheduleNextChildWord() {
        pendingNextWord?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.speakNextChildWord()
        }
        pendingNextWord = work
        DispatchQueue.main.asyncAfter(deadline: .now() + childWordPause, execute: work)
    }

    private func startElevenLabsChildChunk() {
        guard isChildSequenceActive, !isPaused,
              (elevenLabsSettings != nil || deepgramSettings != nil),
              nextChildWordIndex < childWords.count else { return }
        pendingNextWord = nil
        let start = nextChildWordIndex
        let end = childChunkEndIndex(startingAt: start)
        let words = Array(childWords[start..<end])
        let previousText = childChunkContext(before: start)
        let nextText = childChunkContext(after: end)
        nextChildWordIndex = end
        currentSpokenWordIndex = start
        let prefetched = elevenLabsPrefetchStartIndex == start ? elevenLabsPrefetchTask : nil
        if prefetched == nil { elevenLabsPrefetchTask?.cancel() }
        elevenLabsPrefetchTask = nil
        elevenLabsPrefetchStartIndex = nil
        stopElevenLabsPlayback(cancelPrefetch: false)
        elevenLabsActiveChildSynthesisTask = prefetched
        let requestID = UUID()
        elevenLabsRequestID = requestID
        elevenLabsTask = Task { [weak self] in
            do {
                let audio: ElevenLabsSpeechService.TimedAudio
                if let prefetched { audio = try await prefetched.value }
                else if let settings = elevenLabsSettings {
                    audio = try await ElevenLabsSpeechService.synthesizeChildWords(
                        words, pause: childWordPause, speed: childSpeed, settings: settings,
                        previousText: previousText, nextText: nextText
                    )
                } else if let settings = deepgramSettings {
                    let data = try await DeepgramSpeechService.synthesize(text: words.joined(separator: " "), speed: childSpeed, settings: settings)
                    audio = ElevenLabsSpeechService.TimedAudio(data: data, wordStartTimes: [], wordPausesApplied: false)
                } else {
                    throw ElevenLabsSpeechError.invalidResponse
                }
                guard !Task.isCancelled, let self, self.elevenLabsRequestID == requestID else { return }
                self.elevenLabsActiveChildSynthesisTask = nil
                let player = try AVAudioPlayer(data: audio.data)
                guard self.elevenLabsRequestID == requestID else { return }
                self.elevenLabsWordStartTimes = audio.wordStartTimes
                self.elevenLabsChunkBaseWordIndex = start
                if !audio.wordPausesApplied {
                    self.lastError = L10n.t(
                        "当前在线语音不支持逐词时间戳；本段将自然连读。",
                        "This online voice does not support word timestamps; this segment will play continuously."
                    )
                }
                player.delegate = self
                self.elevenLabsPlayer = player
                player.prepareToPlay()
                if !self.isPaused {
                    guard player.play() else { throw ElevenLabsSpeechError.invalidResponse }
                }
                self.startElevenLabsProgressTracking()
                if let settings = self.elevenLabsSettings { self.prefetchNextElevenLabsChildChunk(settings: settings) }
            } catch {
                guard !Task.isCancelled, let self, self.elevenLabsRequestID == requestID else { return }
                if self.isPaused {
                    // 暂停期间（如拼读接管）合成失败：不设置 lastError（会在词卡上
                    // 弹警报）、不回退系统语音、不重启儿童序列；静默结束本次会话，
                    // 与 startElevenLabsSpeech/startDeepgramSpeech 的暂停失败出口
                    // 一致（第三轮评审发现 5.3）。
                    self.stopElevenLabsPlayback()
                    self.elevenLabsSettings = nil
                    self.deepgramSettings = nil
                    self.resetChildSequence()
                    self.isNormalSequenceActive = false
                    self.isSpeaking = false
                    self.isPaused = false
                    self.isReadingArticle = false
                    self.currentSpokenWordIndex = nil
                    return
                }
                self.lastError = L10n.t(
                    "\(error.localizedDescription) 已改用系统语音。",
                    "\(error.localizedDescription) Switched to system speech."
                )
                self.stopElevenLabsPlayback()
                self.elevenLabsSettings = nil
                self.deepgramSettings = nil
                self.nextChildWordIndex = start
                self.speakNextChildWord()
            }
        }
    }

    private func prefetchNextElevenLabsChildChunk(settings: ElevenLabsSpeechSettings) {
        guard nextChildWordIndex < childWords.count else { return }
        let start = nextChildWordIndex
        let end = childChunkEndIndex(startingAt: start)
        let words = Array(childWords[start..<end])
        let previousText = childChunkContext(before: start)
        let nextText = childChunkContext(after: end)
        let pause = childWordPause
        let speed = childSpeed
        elevenLabsPrefetchStartIndex = start
        elevenLabsPrefetchTask = Task {
            try await ElevenLabsSpeechService.synthesizeChildWords(
                words, pause: pause, speed: speed, settings: settings,
                previousText: previousText, nextText: nextText
            )
        }
    }

    private func childChunkContext(before index: Int) -> String? {
        guard index > 0 else { return nil }
        return childWords[max(0, index - 8)..<index].joined(separator: " ")
    }

    private func childChunkContext(after index: Int) -> String? {
        guard index < childWords.count else { return nil }
        return childWords[index..<min(index + 8, childWords.count)].joined(separator: " ")
    }

    private func childChunkEndIndex(startingAt start: Int) -> Int {
        // Keep short sentences together so dialogue plays with natural prosody.
        let limit = min(start + 50, childWords.count)
        let candidate = childWords[start..<limit].joined(separator: " ")
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = candidate
        var wordCount = limit - start
        tokenizer.enumerateTokens(in: candidate.startIndex..<candidate.endIndex) { range, _ in
            let count = candidate[..<range.upperBound]
                .split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
            if count >= 25 { wordCount = count }
            return true
        }
        return start + max(1, wordCount)
    }

    private func scheduleNextElevenLabsChildChunk() {
        pendingNextWord?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.startElevenLabsChildChunk()
        }
        pendingNextWord = work
        DispatchQueue.main.asyncAfter(deadline: .now() + min(2.0, childWordPause), execute: work)
    }

    private func startElevenLabsProgressTracking() {
        elevenLabsProgressTask?.cancel()
        elevenLabsProgressTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let player = self.elevenLabsPlayer else { return }
                if player.isPlaying,
                   let index = self.elevenLabsWordStartTimes.lastIndex(where: { $0 <= player.currentTime }) {
                    let wordIndex = self.elevenLabsChunkBaseWordIndex + index
                    if self.currentSpokenWordIndex != wordIndex {
                        self.currentSpokenWordIndex = wordIndex
                    }
                }
                try? await Task.sleep(nanoseconds: 30_000_000)
            }
        }
    }

    private func resetChildSequence() {
        pendingNextWord?.cancel()
        pendingNextWord = nil
        childWords.removeAll()
        nextChildWordIndex = 0
        isChildSequenceActive = false
    }

    /// `isRetry`：冲刷确认重入队（第四轮评审发现 1）置 true，保留
    /// `currentUtteranceRetried = true` 使每请求至多一次的 Retry 上限真实生效；
    /// 全新请求（`speak`/`seek`/设置变更/在线 TTS 失败回退系统语音）以默认
    /// false 重置重试标记。
    private func startNormalSpeech(
        _ text: String,
        accent: EnglishAccent,
        speed: Double,
        baseWordIndex: Int,
        isRetry: Bool = false
    ) {
        normalText = text
        normalWordOffset = 0
        normalBaseWordIndex = baseWordIndex
        // 在入队源头记录本次请求的精确参数：过期 utterance 冲刷队列后，
        // 重新入队必须保持同一口音、语速、基准词位置与文本。
        normalAccent = accent
        normalSpeed = speed
        isNormalSequenceActive = true
        let utterance = makeUtterance(text, accent: accent, speed: speed)
        utterance.preUtteranceDelay = 0.05
        activeUtterances.insert(ObjectIdentifier(utterance))
        currentUtterance = utterance
        currentUtteranceStarted = false
        currentUtteranceFlushBaseline = utteranceGate.flushStopBaseline
        if !isRetry {
            currentUtteranceRetried = false
        }
        updateUtteranceGate()
        synthesizer.speak(utterance)
    }

    private func startElevenLabsSpeech(
        _ text: String,
        accent: EnglishAccent,
        speed: Double,
        settings: ElevenLabsSpeechSettings,
        baseWordIndex: Int
    ) {
        stopElevenLabsPlayback()
        let requestID = UUID()
        elevenLabsRequestID = requestID
        isNormalSequenceActive = !isChildSequenceActive
        elevenLabsTask = Task { [weak self] in
            do {
                let data = try await ElevenLabsSpeechService.synthesize(text: text, speed: speed, settings: settings)
                guard !Task.isCancelled, let self, self.elevenLabsRequestID == requestID else { return }
                let player = try AVAudioPlayer(data: data)
                guard self.elevenLabsRequestID == requestID else { return }
                player.delegate = self
                self.elevenLabsPlayer = player
                player.prepareToPlay()
                self.startElevenLabsProgressTracking()
                if self.isPaused {
                    // 合成期间收到了暂停（如拼读接管）：不播放，等待恢复。
                    return
                }
                guard player.play() else { throw ElevenLabsSpeechError.invalidResponse }
            } catch {
                guard !Task.isCancelled, let self, self.elevenLabsRequestID == requestID else { return }
                self.stopElevenLabsPlayback()
                self.elevenLabsSettings = nil
                if self.isPaused {
                    // 暂停期间合成失败：不回退系统语音，避免在拼读播放上覆盖出声；
                    // 结束本次会话，由用户重新开始朗读。
                    self.isNormalSequenceActive = false
                    self.isSpeaking = false
                    self.isPaused = false
                    self.isReadingArticle = false
                    self.currentSpokenWordIndex = nil
                    return
                }
                self.lastError = L10n.t(
                    "\(error.localizedDescription) 已改用系统语音。",
                    "\(error.localizedDescription) Switched to system speech."
                )
                self.startNormalSpeech(text, accent: accent, speed: speed, baseWordIndex: baseWordIndex)
            }
        }
    }

    private func startDeepgramSpeech(
        _ text: String,
        accent: EnglishAccent,
        speed: Double,
        settings: DeepgramSpeechSettings,
        baseWordIndex: Int
    ) {
        stopElevenLabsPlayback()
        let requestID = UUID()
        elevenLabsRequestID = requestID
        isNormalSequenceActive = !isChildSequenceActive
        elevenLabsTask = Task { [weak self] in
            do {
                let data = try await DeepgramSpeechService.synthesize(text: text, speed: speed, settings: settings)
                guard !Task.isCancelled, let self, self.elevenLabsRequestID == requestID else { return }
                let player = try AVAudioPlayer(data: data)
                player.delegate = self
                self.elevenLabsPlayer = player
                player.prepareToPlay()
                self.startElevenLabsProgressTracking()
                if self.isPaused {
                    // 合成期间收到了暂停（如拼读接管）：不播放，等待恢复。
                    return
                }
                guard player.play() else { throw ElevenLabsSpeechError.invalidResponse }
            } catch {
                guard !Task.isCancelled, let self, self.elevenLabsRequestID == requestID else { return }
                self.stopElevenLabsPlayback()
                self.elevenLabsSettings = nil
                self.deepgramSettings = nil
                if self.isPaused {
                    // 暂停期间合成失败：不回退系统语音，避免在拼读播放上覆盖出声；
                    // 结束本次会话，由用户重新开始朗读。
                    self.isNormalSequenceActive = false
                    self.isSpeaking = false
                    self.isPaused = false
                    self.isReadingArticle = false
                    self.currentSpokenWordIndex = nil
                    return
                }
                self.lastError = L10n.t(
                    "\(error.localizedDescription) 已改用系统语音。",
                    "\(error.localizedDescription) Switched to system speech."
                )
                self.startNormalSpeech(text, accent: accent, speed: speed, baseWordIndex: baseWordIndex)
            }
        }
    }

    private func finishElevenLabsPlayback() {
        elevenLabsTask = nil
        elevenLabsProgressTask?.cancel()
        elevenLabsProgressTask = nil
        if isChildSequenceActive, nextChildWordIndex < childWords.count {
            currentSpokenWordIndex = nextChildWordIndex - 1
            scheduleNextElevenLabsChildChunk()
            return
        }
        resetChildSequence()
        isNormalSequenceActive = false
        isSpeaking = false
        isPaused = false
        isReadingArticle = false
        currentSpokenWordIndex = nil
    }

    private func stopElevenLabsPlayback(cancelPrefetch: Bool = true) {
        elevenLabsRequestID = UUID()
        elevenLabsTask?.cancel()
        elevenLabsTask = nil
        elevenLabsActiveChildSynthesisTask?.cancel()
        elevenLabsActiveChildSynthesisTask = nil
        if cancelPrefetch {
            elevenLabsPrefetchTask?.cancel()
            elevenLabsPrefetchTask = nil
            elevenLabsPrefetchStartIndex = nil
        }
        elevenLabsProgressTask?.cancel()
        elevenLabsProgressTask = nil
        elevenLabsWordStartTimes = []
        elevenLabsPlayer?.delegate = nil
        elevenLabsPlayer?.stop()
        elevenLabsPlayer = nil
    }

    private func makeChildUtterance(
        _ word: String,
        followingWord: String?,
        accent: EnglishAccent,
        speed: Double
    ) -> AVSpeechUtterance {
        let cleaned = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
        let nextStartsWithVowel = followingWord?
            .lowercased()
            .trimmingCharacters(in: .punctuationCharacters)
            .first
            .map { "aeiou".contains($0) } ?? false

        let ipa: String?
        switch cleaned {
        case "a": ipa = "ə"
        case "an": ipa = "ən"
        case "the": ipa = nextStartsWithVowel ? "ði" : "ðə"
        // Do not attach an IPA annotation to "to". Some macOS voices parse
        // /tuː/ with an added /j/ glide, making the standalone word sound
        // like “to you”. The system's native dictionary pronunciation is
        // correct for an isolated word.
        case "to": ipa = nil
        case "of": ipa = "əv"
        case "and": ipa = "ənd"
        case "for": ipa = accent == .british ? "fə" : "fɚ"
        case "at": ipa = "ət"
        case "can": ipa = "kən"
        case "as": ipa = "əz"
        default: ipa = nil
        }

        guard let ipa else {
            return makeUtterance(word, accent: accent, speed: speed)
        }

        let ipaKey = NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute)
        let attributed = NSAttributedString(string: cleaned, attributes: [ipaKey: ipa])
        let utterance = AVSpeechUtterance(attributedString: attributed)
        if let selectedVoiceIdentifier,
           let selected = AVSpeechSynthesisVoice(identifier: selectedVoiceIdentifier),
           selected.language.caseInsensitiveCompare(accent.languageCode) == .orderedSame,
           !EnglishVoiceOption.isNoveltyVoice(selected) {
            utterance.voice = selected
        } else {
            utterance.voice = EnglishVoiceOption.fallbackVoice(for: accent)
        }
        utterance.rate = Float(speed)
        utterance.pitchMultiplier = 1.0
        return utterance
    }
}
