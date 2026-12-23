import Foundation

/// 美式英语 IPA 音素切分。
///
/// 设计契约（design.md）：只承认数据实测存在的美式英语 IPA 符号，遇到未知、
/// 畸形或非美式符号一律 fail-closed 返回 nil，不静默丢弃括号、不近似替换。
///
/// 符号集合的依据（2026-12-22 全量扫描 `ReadAlong/openepd.json` 281,502 条
/// 优选词条）：
/// - 单符号集合 = misaki_gold / cmu / misaki_silver 三个美式来源实测出现的
///   符号（实测 42 个中剔除 `ʔ`：其存在 396 次但 AVSpeechSynthesizer 对其
///   100% 静音，见评审 Act On 2/4；`ɡ` 保留，宽严式 `ɹ↔r` 由等价表处理）。
/// - 多符号音素 = 美式塞擦音、双元音、r 控元音（`ɹ` 与无 `ɹ` 两种正字法）。
/// - `ː` 长音符与 `t̬` 组合浊化符服务于人工校对覆盖层
///   （`validatedAmericanIPA`），为实测存在的合法美式记法。`ː` 仅可附着于
///   单符号元音、至多一次（复审第二轮：辅音后或重复的 `ː` fail-closed）。
/// - 非美式来源（wikipron*）独有的符号（`ɒ x ɫ ʍ ʰ ʲ ˞ ᵻ ɐ q (` 等外语/
///   英式/错字记法）一律不在集合内，对应词条 fail-closed，头部整词音标
///   仍正常展示。
/// - 英式双元音 `əʊ`/`eə` 显式拒绝（OpenEPD 优选词条含 996/8 条），
///   不拆碎成两个音素。
enum IPAPhonemeTokenizer {
    /// 美式实测单符号集合：辅音 23 个（含 ɡ、ɹ、ɾ；不含裸 r/g——数据中
    /// r 仅出现在多符号 r 控音素内，g 仅以 ɡ 出现）+ 元音 16 个。
    /// `ʔ` 虽在美式来源出现 396 次，但合成 100% 静音，按评审要求剔除。
    /// 裸 `e` 保留在集合内（可表示），但合成层 fail-closed（见
    /// `AppleSpeechIPAMapping`：Samantha 将其误合成如 `/ɝ/`）。
    private static let consonantPhones: Set<Character> =
        Set("bdfɡhjklmnpstvwzŋʃʒθðɹɾ")
    private static let vowelPhones: Set<Character> =
        Set("aeiouɪʊɛæɑɔʌəɚɝɜ")
    private static let singleSymbolPhones: Set<Character> =
        consonantPhones.union(vowelPhones)

    /// 多符号音素：塞擦音、双元音、r 控元音（ɹ 正字法 + 无 ɹ 正字法）。
    /// 排序保证最长优先匹配（jʊɹ 先于 ʊɹ）。
    private static let multiSymbolPhones = [
        "tʃ", "dʒ", "t̬",
        "aɪ", "aʊ", "eɪ", "oʊ", "ɔɪ",
        "ɑɹ", "ɔɹ", "ɜɹ", "ɛɹ", "ɪɹ", "ʊɹ", "jʊɹ",
        "ɑr", "ɔr", "ɜr", "ɛr", "ɪr", "ʊr", "jʊr",
    ].sorted { $0.count > $1.count }

    /// 数据中唯一实测存在、且教学上属于同一音节的跨重音合并：
    /// `jˈʊɹ` / `jˌʊɹ`（372 词，如 pure `pjˈʊɹ`、europe `jˈʊɹəp`）。
    /// 其余任何跨重音的多符号序列（如 sawicki 的 `ɔˈɪ`）一律不合并：
    /// 重音符天然阻断相邻字符的连续性匹配，只有此白名单显式放行。
    private static let stressInternalGlideTails: [String] = ["ʊɹ", "ʊr"]

    static func tokenize(_ ipa: String) -> [String]? {
        let normalized = ipa.replacingOccurrences(of: "/", with: "")
        // 英式双元音显式拒绝，不拆碎（评审 Act On 4）。
        if normalized.contains("əʊ") || normalized.contains("eə") {
            return nil
        }
        let characters = Array(normalized)
        var result: [String] = []
        var index = 0
        // 复审第三轮：`ː` 只允许附着于**紧邻**的单符号元音。重音符跳过时
        // 置位此标志，阻断 `aˈː` → `["aː"]` 的畸形产出（任何 token 消费
        // 即复位）。
        var stressSkipped = false

        while index < characters.count {
            let character = characters[index]
            // 重音符：跳过并在逻辑上阻断跨重音合并；`.`/`·`/`-`/括号/空白
            // 等不再静默丢弃，落入下方未知符号 fail-closed。
            if character == "ˈ" || character == "ˌ" {
                stressSkipped = true
                index += 1
                continue
            }
            // 唯一的跨重音白名单合并：j + 重音 + ʊɹ/ʊr → jʊɹ/jʊr。
            // 内层越界检查须与切片起点一致：切片为
            // [(index + 2)..<(index + 2 + tail.count)]，故上界是
            // index + 2 + tail.count（复审第二轮修正 index + 1 笔误）。
            if character == "j", index + 3 < characters.count,
               characters[index + 1] == "ˈ" || characters[index + 1] == "ˌ",
               let tail = stressInternalGlideTails.first(where: {
                   index + 2 + $0.count <= characters.count
                       && String(characters[(index + 2)..<(index + 2 + $0.count)]) == $0
               }) {
                result.append("j" + tail)
                index += 2 + tail.count
                stressSkipped = false
                continue
            }
            if character == "ː" {
                // 长音符仅可附着于紧邻的单符号元音、至多一次（复审第二/
                // 三轮）：`pː`（辅音后）、`aːː`（重复）与 `aˈː`（重音符
                // 隔断）均 fail-closed，不再产出畸形 token。已带 ː 的
                // token 长度为 2，天然被拒。
                guard !stressSkipped,
                      let last = result.popLast(),
                      last.count == 1,
                      vowelPhones.contains(Character(last)) else { return nil }
                result.append(last + "ː")
                index += 1
                continue
            }

            var matched: String?
            for phone in multiSymbolPhones where index + phone.count <= characters.count {
                let end = index + phone.count
                if String(characters[index..<end]) == phone {
                    matched = phone
                    break
                }
            }
            if let matched {
                result.append(matched)
                index += matched.count
                stressSkipped = false
            } else if singleSymbolPhones.contains(character) {
                result.append(String(character))
                index += 1
                stressSkipped = false
            } else {
                return nil
            }
        }

        return result.isEmpty ? nil : result
    }

    static func synthesisText(spelling: String, ipa: String) -> String {
        let trimmedSpelling = spelling.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSpelling.isEmpty { return trimmedSpelling }
        return ipa.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

/// Apple en-US 合成口径映射（评审 Act On 2）。
///
/// 实测（AVSpeechSynthesizer.write 静默渲染 en-US Samantha PCM 对比）：
/// - `/ɚ/` 与 `/ə/` 生成逐字节一致的 PCM，r 卷舌完全丢失 → 合成用 `/əɹ/`
///   （实测正常生成卷舌音）；
/// - `/t̬/` 的组合浊化符 U+032C 被 Apple 合成器忽略，与 `/t/` 逐字节一致且
///   近无声（peak=0.034）→ 合成用美式闪音 `/ɾ/`；
/// - `/ʔ/`、`/ᵻ/` 生成 100% 静音 → fail-closed 返回 nil，调用方不得生成
///   静音芯片（严格 tokenizer 已将其挡在词条之外，此处为双保险）；
/// - 裸 `/e/` 被 en-US Samantha 合成为与 `/ɝ/` 逐字节一致的 PCM
///   （sha 28d1084e7e74，复审第二轮独立实测）——属误读而非静音，
///   同样 fail-closed：宁可整词条无芯片，绝不发出错误元音。
///   全量数据中 79 个 wikipron 词条含裸 /e/（83 次出现，如 sete 含 2 个），
///   均在 `WordDetailView` 的逐符号映射处整词 fail-closed；
///   `/eː/` 实测同样被合成为 `/ɝ/`（同一 sha），一并 fail-closed
///   （复审第三轮；OpenEPD 优选词条中 `ː` 出现 0 次，无覆盖率影响）。
///
/// 展示 IPA 保持原样；本映射只作用于 `PhonicsSegment.synthesisIPA` 与
/// `PhonicsEntry.wholeWordSynthesisIPA`。
enum AppleSpeechIPAMapping {
    static func normalizedToken(_ token: String) -> String? {
        switch token {
        case "ɚ": return "əɹ"
        case "t̬": return "ɾ"
        case "ʔ", "ᵻ", "e", "eː": return nil
        default: return token
        }
    }

    /// 整词合成音标：在保留重音记号的前提下做同样的单符号替换。
    static func normalizedWholeWord(_ ipa: String) -> String {
        ipa
            .replacingOccurrences(of: "t̬", with: "ɾ")
            .replacingOccurrences(of: "ɚ", with: "əɹ")
    }
}

enum PhonicademyAudioCatalog {
    /// 显式、有理据的美式宽/严式 IPA 等价规范化（评审 Act On 1）。
    /// 仅映射公认美式英语同一音素的记法差异，禁止音素近似（如 `/ə/`→`/ʌ/`）：
    /// - `ː` 长音符：同一音素的长短标记，录音按音素归档，去除后匹配；
    /// - `ɡ`（U+0261）→ `g`：清单使用 ASCII 正字法；
    /// - `ɹ` → `r`：清单 r 控音素使用无 ɹ 正字法（`/ɑr/` 等）；
    /// - `ɜr` → `ɝ`：上一步 `ɜɹ`→`ɜr` 后归并为美式 `ɝ`（ur.mp3）。
    /// 查询侧与清单侧同时规范化后比较。
    static func canonicalIPAToken(_ token: String) -> String {
        token
            .replacingOccurrences(of: "ː", with: "")
            .replacingOccurrences(of: "ɡ", with: "g")
            .replacingOccurrences(of: "ɹ", with: "r")
            .replacingOccurrences(of: "ɜr", with: "ɝ")
    }

    /// 预解析索引：规范化 token → 资源名（复审第二轮）。此前每次查询都
    /// 重新 split 全表 TSV，而查询发生在 UI 交互路径上；现改为每份清单
    /// 文本只解析一次。规范化键重复时首行胜出，与原线性扫描语义一致。
    static func manifestIndex(manifestContents: String) -> [String: String] {
        var index: [String: String] = [:]
        for row in manifestContents.split(whereSeparator: \.isNewline).dropFirst() {
            let columns = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard columns.count == 7 else { continue }
            let key = canonicalIPAToken(columns[2].trimmingCharacters(
                in: CharacterSet(charactersIn: "/")))
            guard !key.isEmpty, index[key] == nil else { continue }
            index[key] = URL(fileURLWithPath: String(columns[0]))
                .deletingPathExtension().lastPathComponent
        }
        return index
    }

    private static let bundledManifest: String? = {
        guard let manifestURL = Bundle.main.url(
            forResource: "phonicademy-manifest",
            withExtension: "tsv",
            subdirectory: "PhonicsAudio"
        ) else { return nil }
        return try? String(contentsOf: manifestURL, encoding: .utf8)
    }()

    private static let bundledIndex: [String: String]? =
        bundledManifest.map(manifestIndex)

    static func resourceName(forIPA ipa: String) -> String? {
        resourceName(forIPA: ipa, index: bundledIndex)
    }

    static func resourceName(forIPA ipa: String, manifestContents: String) -> String? {
        resourceName(forIPA: ipa, index: manifestIndex(manifestContents: manifestContents))
    }

    private static func resourceName(
        forIPA ipa: String, index: [String: String]?
    ) -> String? {
        guard let index else { return nil }
        let token = canonicalIPAToken(
            ipa.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        guard !token.isEmpty else { return nil }
        return index[token]
    }
}
