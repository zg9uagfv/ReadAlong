import Foundation

// Reject classifier for OpenEPD US IPA coverage (review Act On 4 evidence).
//
// Uses the production IPAPhonemeTokenizer for the supported/unsupported
// decision, then attributes each unsupported entry to its first unconsumed
// symbol via an inventory scan mirroring the production inventory. Compile
// together with ReadAlong/OfflineIPAPlayback.swift:
//
//   swiftc ReadAlong/OfflineIPAPlayback.swift \
//     openspec/changes/offline-word-ipa/test-candidate/OfflineIPARejectClassify.swift \
//     -o <out>
//   <out> ReadAlong/openepd.json
//
// UK diphthongs (əʊ/eə) are reported separately because the production
// tokenizer rejects them as a class before symbol scanning.

private struct Entry: Decodable { let ipa: [String: String] }

/// Mirrors IPAPhonemeTokenizer.singleSymbolPhones / multiSymbolPhones and the
/// round-2 restrictions (ː attaches to a single-symbol vowel at most once).
private let singleInventory = Set(
    Array("bdfɡhjklmnpstvwzŋʃʒθðɹɾ") + Array("aeiouɪʊɛæɑɔʌəɚɝɜ"))
private let singleVowelInventory = Set(Array("aeiouɪʊɛæɑɔʌəɚɝɜ"))
private let multiInventory = ["tʃ", "dʒ", "t̬", "aɪ", "aʊ", "eɪ", "oʊ", "ɔɪ",
                              "ɑɹ", "ɔɹ", "ɜɹ", "ɛɹ", "ɪɹ", "ʊɹ", "jʊɹ",
                              "ɑr", "ɔr", "ɜr", "ɛr", "ɪr", "ʊr", "jʊr"]
    .sorted { $0.count > $1.count }

/// Returns the first symbol the production inventory cannot consume.
private func firstUnsupportedSymbol(_ normalized: String) -> Character? {
    let characters = Array(normalized)
    var index = 0
    var lastToken: String?
    while index < characters.count {
        let character = characters[index]
        if character == "ˈ" || character == "ˌ" { index += 1; continue }
        if character == "j", index + 3 < characters.count,
           characters[index + 1] == "ˈ" || characters[index + 1] == "ˌ",
           let tail = ["ʊɹ", "ʊr"].first(where: {
               index + 2 + $0.count <= characters.count
                   && String(characters[(index + 2)..<(index + 2 + $0.count)]) == $0
           }) {
            lastToken = "j" + tail
            index += 2 + tail.count
            continue
        }
        if character == "ː" {
            // Mirror production: ː attaches to a single-symbol vowel once.
            if let last = lastToken, last.count == 1,
               singleVowelInventory.contains(Character(last)) {
                lastToken = last + "ː"
            } else {
                return character
            }
            index += 1
            continue
        }
        if let phone = multiInventory.first(where: {
            index + $0.count <= characters.count
                && String(characters[index..<(index + $0.count)]) == $0
        }) {
            lastToken = phone
            index += phone.count
            continue
        }
        if singleInventory.contains(character) {
            lastToken = String(character)
            index += 1
            continue
        }
        return character
    }
    return nil
}

@main
struct OfflineIPARejectClassify {
    static func main() throws {
        let arguments = CommandLine.arguments.dropFirst()
        let datasetPath = arguments.first ?? "ReadAlong/openepd.json"
        let data = try Data(contentsOf: URL(fileURLWithPath: datasetPath))
        let entries = try JSONDecoder().decode([String: Entry].self, from: data)
        let priority = ["misaki_gold", "cmu", "misaki_silver", "wikipron", "wikipron2",
                        "cmu2", "wikipron3", "cmu3", "cmu4"]

        var reasons: [String: Int] = [:]
        var total = 0
        for (_, entry) in entries {
            guard let ipa = priority.compactMap({ entry.ipa[$0] }).first else { continue }
            let normalized = ipa.replacingOccurrences(of: "/", with: "")
            guard IPAPhonemeTokenizer.tokenize(normalized) == nil else { continue }
            total += 1
            if normalized.contains("əʊ") || normalized.contains("eə") {
                reasons["UK diphthong əʊ/eə", default: 0] += 1
                continue
            }
            if let symbol = firstUnsupportedSymbol(normalized) {
                let reason = symbol == "ʔ"
                    ? "glottal stop ʔ (silent synthesis)"
                    : "symbol \(symbol) (non-US/wikipron-only)"
                reasons[reason, default: 0] += 1
            } else {
                // Tokenizer rejected but every symbol is inventoried: a structural
                // rejection (e.g. leading ː). Report explicitly instead of hiding it.
                reasons["structural rejection (inventoried symbols only)", default: 0] += 1
            }
        }
        print("unsupported total: \(total)")
        // 复审第三轮：次级按 reason 字典序，保证同频次行跨运行完全确定
        //（Swift Dictionary 哈希随机化会让仅按 value 排序的输出每次不同）。
        for (reason, count) in reasons.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) {
            print("\(count)\t\(reason)")
        }
    }
}
