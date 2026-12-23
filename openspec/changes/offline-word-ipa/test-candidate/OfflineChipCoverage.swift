import Foundation

/// 复审第三轮：实际可播放拼读芯片覆盖率。
///
/// 区分两层口径：
/// - **可切分**（tokenizable）：优选 IPA 能被严格 tokenizer 切分；
/// - **可生成芯片**（chip-generatable）：切分后每个音素都能通过
///   `AppleSpeechIPAMapping.normalizedToken`（无裸 /e/、/eː/、/ʔ/、/ᵻ/），
///   即整词条至少有一个可发声芯片，不会整词退回无芯片状态。
///
/// 同时统计可生成芯片词条中无录音、走系统 TTS 的音素出现次数
/// （录音判定与 App 相同的 `PhonicademyAudioCatalog` 等价表）。
///
/// 用法：OfflineChipCoverage <openepd.json> <phonicademy-manifest.tsv>
@main
struct OfflineChipCoverage {
    private struct Entry: Decodable { let ipa: [String: String] }

    static func main() throws {
        let arguments = CommandLine.arguments.dropFirst()
        guard let datasetPath = arguments.first,
              let manifestPath = arguments.dropFirst().first else {
            fputs("usage: OfflineChipCoverage <openepd.json> <phonicademy-manifest.tsv>\n", stderr)
            exit(2)
        }
        // 注意：arguments 是 dropFirst() 后的 ArraySlice（起始下标为 1），
        // 不能用 arguments[0] 取值（会越界崩溃）。
        let data = try Data(contentsOf: URL(fileURLWithPath: datasetPath))
        let entries = try JSONDecoder().decode([String: Entry].self, from: data)
        let manifest = try String(contentsOf: URL(fileURLWithPath: manifestPath), encoding: .utf8)
        // 清单索引只解析一次（manifestIndex 为公开 API；resourceName 的
        // manifestContents 重载每次调用都会重解析全表，批量扫描不可用）。
        let recordingIndex = PhonicademyAudioCatalog.manifestIndex(manifestContents: manifest)
        func hasRecording(_ token: String) -> Bool {
            let normalized = PhonicademyAudioCatalog.canonicalIPAToken(
                token.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
            return recordingIndex[normalized] != nil
        }
        let priority = ["misaki_gold", "cmu", "misaki_silver", "wikipron", "wikipron2",
                        "cmu2", "wikipron3", "cmu3", "cmu4"]

        var total = 0
        var tokenizable = 0
        var chipGeneratable = 0
        var blockedByE = 0
        var blockedOther = 0
        var ttsPhones: [String: Int] = [:]

        for (_, entry) in entries {
            total += 1
            guard let ipa = priority.compactMap({ entry.ipa[$0] }).first else { continue }
            let normalized = ipa.replacingOccurrences(of: "/", with: "")
            guard let phones = IPAPhonemeTokenizer.tokenize(normalized) else { continue }
            tokenizable += 1
            var blockedBy: String?
            for phone in phones {
                if AppleSpeechIPAMapping.normalizedToken(phone) == nil {
                    blockedBy = phone
                    break
                }
            }
            if let blockedBy {
                if blockedBy == "e" || blockedBy == "eː" { blockedByE += 1 } else { blockedOther += 1 }
                continue
            }
            chipGeneratable += 1
            for phone in phones {
                let mapped = AppleSpeechIPAMapping.normalizedToken(phone)!
                if !hasRecording(mapped), !hasRecording(phone) {
                    ttsPhones[mapped, default: 0] += 1
                }
            }
        }

        print("total entries: \(total)")
        print("tokenizable: \(tokenizable)")
        print("chip-generatable: \(chipGeneratable) (\(String(format: "%.2f", Double(chipGeneratable) * 100 / Double(total)))%)")
        print("blocked by /e/ or /eː/: \(blockedByE)")
        print("blocked by other unmappable: \(blockedOther)")
        print("TTS-fallback phone occurrences (chip-generatable entries):")
        for (phone, count) in ttsPhones.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
            print("  /\(phone)/ \(count)")
        }
    }
}
