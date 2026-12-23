import Foundation

@main
struct OfflineIPAPlaybackSmoke {
    static func main() throws {
        var failures = 0
        var checks = 0
        func check(_ name: String, _ condition: Bool) {
            checks += 1
            if condition {
                print("PASS \(name)")
            } else {
                failures += 1
                print("FAIL \(name)")
            }
        }

        // MARK: 严格美式 tokenizer（评审 Act On 4）

        check("pin IPA tokenization", IPAPhonemeTokenizer.tokenize("pˈɪn") == ["p", "ɪ", "n"])
        check("read IPA tokenization", IPAPhonemeTokenizer.tokenize("ɹˈiːd") == ["ɹ", "iː", "d"])
        check("listen IPA tokenization", IPAPhonemeTokenizer.tokenize("lˈɪsən") == ["l", "ɪ", "s", "ə", "n"])
        check("affricate remains one phoneme", IPAPhonemeTokenizer.tokenize("tʃɪp") == ["tʃ", "ɪ", "p"])
        check("voiced alveolar tap stays with its IPA symbol", IPAPhonemeTokenizer.tokenize("t̬") == ["t̬"])
        check("diphthong remains one phoneme", IPAPhonemeTokenizer.tokenize("aɪ") == ["aɪ"])
        check("length mark stays on its vowel", IPAPhonemeTokenizer.tokenize("iː") == ["iː"])
        check("long mixed IPA tokenization", IPAPhonemeTokenizer.tokenize("haɪɡɹoʊθɝməl") != nil)
        check("unknown symbols do not make guessed segments", IPAPhonemeTokenizer.tokenize("p☃n") == nil)

        // 严格化的新断言（评审 Act On 4）：
        check("syllabic-n combining mark is fail-closed", IPAPhonemeTokenizer.tokenize("n̩") == nil)
        check("reduced-vowel phones tokenize", IPAPhonemeTokenizer.tokenize("pɚpəsədɪdi") != nil)
        check("ᵻ is fail-closed (100% silent synthesis)", IPAPhonemeTokenizer.tokenize("vᵻdi") == nil)
        check("glottal stop ʔ is fail-closed (100% silent synthesis)", IPAPhonemeTokenizer.tokenize("ʔæp") == nil)
        check("UK diphthong əʊ is rejected, not split", IPAPhonemeTokenizer.tokenize("ɡəʊ") == nil)
        check("UK diphthong eə is rejected, not split", IPAPhonemeTokenizer.tokenize("beə") == nil)
        check("parentheses are not silently dropped", IPAPhonemeTokenizer.tokenize("(pɪn)") == nil)
        check("j+stress+ʊɹ merges (the 372-word pattern)", IPAPhonemeTokenizer.tokenize("pjˈʊɹ") == ["p", "jʊɹ"])
        check("cross-stress sequences stay unmerged (sawicki ɔˈɪ)", IPAPhonemeTokenizer.tokenize("sɔˈɪk") == ["s", "ɔ", "ɪ", "k"])

        // 复审第二轮新增（Act On 4 边界瑕疵）：ː 仅附着单符号元音、至多一次。
        check("length mark on a consonant is fail-closed", IPAPhonemeTokenizer.tokenize("pːn") == nil)
        check("repeated length mark is fail-closed", IPAPhonemeTokenizer.tokenize("aːː") == nil)
        check("length mark still attaches to a single vowel once", IPAPhonemeTokenizer.tokenize("ʃiː") == ["ʃ", "iː"])
        // 复审第三轮（Act On 4 观察项）：重音符隔断元音与 ː 时不得产出畸形 token。
        check("stress between vowel and length mark is fail-closed", IPAPhonemeTokenizer.tokenize("aˈː") == nil)
        check("length mark after a diphthong is fail-closed", IPAPhonemeTokenizer.tokenize("aɪː") == nil)
        check("stress before a vowel does not block length attach", IPAPhonemeTokenizer.tokenize("ˈaː") == ["aː"])

        check("unrecorded IPA uses a non-empty synthesis label", IPAPhonemeTokenizer.synthesisText(spelling: "", ipa: "/ɹ/") == "ɹ")
        check("curated spelling is retained for synthesis", IPAPhonemeTokenizer.synthesisText(spelling: "sh", ipa: "/ʃ/") == "sh")

        // MARK: Apple 合成口径映射（评审 Act On 2）

        check("/ɚ/ synthesizes as əɹ (Apple drops the r on bare ɚ)", AppleSpeechIPAMapping.normalizedToken("ɚ") == "əɹ")
        check("/t̬/ synthesizes as ɾ (combining voicing is ignored)", AppleSpeechIPAMapping.normalizedToken("t̬") == "ɾ")
        check("/ʔ/ fails closed for synthesis", AppleSpeechIPAMapping.normalizedToken("ʔ") == nil)
        check("/ᵻ/ fails closed for synthesis", AppleSpeechIPAMapping.normalizedToken("ᵻ") == nil)
        // 复审第二轮：裸 /e/ 被 Samantha 误合成如 /ɝ/（逐字节一致 PCM），
        // 绝不发出错误元音 → 合成层 fail-closed。
        check("/e/ fails closed for synthesis (Samantha renders it as ɝ)", AppleSpeechIPAMapping.normalizedToken("e") == nil)
        // 复审第三轮：/eː/ 实测同样被 Samantha 合成为 /ɝ/（同一 sha
        // 28d1084e7e74），一并 fail-closed；OpenEPD 优选词条中 ː 出现 0 次。
        check("/eː/ fails closed for synthesis (same ɝ misrender)", AppleSpeechIPAMapping.normalizedToken("eː") == nil)
        check("/eː/ stays tokenizable (representation layer unchanged)", IPAPhonemeTokenizer.tokenize("eː") == ["eː"])
        check("/e/ stays tokenizable (representation vs synthesis are separate layers)", IPAPhonemeTokenizer.tokenize("he") == ["h", "e"])
        check("whole-word synthesis keeps stress marks", AppleSpeechIPAMapping.normalizedWholeWord("ˈbjuːt̬əfəl") == "ˈbjuːɾəfəl")

        // MARK: 清单等价匹配（评审 Act On 1）

        let manifestPath = CommandLine.arguments.dropFirst().first
            ?? "ReadAlong/PhonicsAudio/phonicademy-manifest.tsv"
        let manifest = try String(contentsOf: URL(fileURLWithPath: manifestPath), encoding: .utf8)
        check("exact /p/ recording is selected", PhonicademyAudioCatalog.resourceName(forIPA: "/p/", manifestContents: manifest) == "p")
        check("IPA script g selects the exact /g/ recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ɡ/", manifestContents: manifest) == "g")
        check("schwa has no approximate recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ə/", manifestContents: manifest) == nil)
        // chair 的 ipaUS 主键 /er/ 在清单中无对应行——必须有条件地为 nil，
        // WordPhonics 才会按设计回退 synthesisIPAUS /ɛɹ/ 命中 air。
        check("chair primary key /er/ has no direct row (fallback required)", PhonicademyAudioCatalog.resourceName(forIPA: "/er/", manifestContents: manifest) == nil)
        // 原 L38 断言错误：等价表要求 /ɹ/ 经 ɹ↔r 映射命中 r 录音，而非落空。
        check("/ɹ/ reaches the r recording via equivalence", PhonicademyAudioCatalog.resourceName(forIPA: "/ɹ/", manifestContents: manifest) == "r")
        check("/ɛɹ/ (chair vowel) reaches the air recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ɛɹ/", manifestContents: manifest) == "air")
        check("/ɜɹ/ reaches the ɝ recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ɜɹ/", manifestContents: manifest) == "ur")
        check("/ɝ/ reaches the same recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ɝ/", manifestContents: manifest) == "ur")
        check("/iː/ reaches the tree-vowel recording", PhonicademyAudioCatalog.resourceName(forIPA: "/iː/", manifestContents: manifest) == "ee")
        check("/ɪ/ stays distinct from /i/", PhonicademyAudioCatalog.resourceName(forIPA: "/ɪ/", manifestContents: manifest) == "i")
        check("/uː/ reaches the oo recording", PhonicademyAudioCatalog.resourceName(forIPA: "/uː/", manifestContents: manifest) == "oo")
        check("/ʊ/ stays distinct from /u/", PhonicademyAudioCatalog.resourceName(forIPA: "/ʊ/", manifestContents: manifest) == "oo-book")
        check("/ɑː/ reaches the father recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ɑː/", manifestContents: manifest) == "o")
        check("/ɔː/ reaches the aw recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ɔː/", manifestContents: manifest) == "aw")
        check("/ʌ/ reaches the u recording", PhonicademyAudioCatalog.resourceName(forIPA: "/ʌ/", manifestContents: manifest) == "u")

        // 复审第二轮（Act On 3）：四个不可达复合音素已从 bundle 移除。
        // 严格 tokenizer 从不把它们作为单 token 发出（/ks/→k+s、/ŋk/→ŋ+k、
        // /kw/→k+w、/ju/→j+u），任何词典查询都无法命中其清单行；
        // 原始 MP3 保留在 audio-candidate 审计目录。
        check("composite /ks/ (x.wav) removed from bundle", PhonicademyAudioCatalog.resourceName(forIPA: "/ks/", manifestContents: manifest) == nil)
        check("composite /ŋk/ (nk.wav) removed from bundle", PhonicademyAudioCatalog.resourceName(forIPA: "/ŋk/", manifestContents: manifest) == nil)
        check("composite /kw/ (qu.wav) removed from bundle", PhonicademyAudioCatalog.resourceName(forIPA: "/kw/", manifestContents: manifest) == nil)
        check("composite /ju/ (u-e.wav) removed from bundle", PhonicademyAudioCatalog.resourceName(forIPA: "/ju/", manifestContents: manifest) == nil)
        check("bundle ships exactly 44 recordings", manifest.split(whereSeparator: \.isNewline).count == 45)

        print("\n\(checks - failures) passed, \(failures) failed")
        if failures > 0 { exit(1) }
    }
}
