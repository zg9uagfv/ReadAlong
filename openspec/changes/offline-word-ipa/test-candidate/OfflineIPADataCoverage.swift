import Foundation

@main
struct OfflineIPADataCoverage {
    private struct Entry: Decodable {
        let ipa: [String: String]
    }

    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first ?? "ReadAlong/openepd.json"
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let entries = try JSONDecoder().decode([String: Entry].self, from: data)
        let sourcePriority = [
            "misaki_gold", "cmu", "misaki_silver", "wikipron", "wikipron2",
            "cmu2", "wikipron3", "cmu3", "cmu4",
        ]
        var supported = 0
        var unsupported: [(String, String)] = []
        for (word, entry) in entries {
            guard let ipa = sourcePriority.compactMap({ entry.ipa[$0] }).first else { continue }
            if IPAPhonemeTokenizer.tokenize(ipa) != nil {
                supported += 1
            } else if unsupported.count < 12 {
                unsupported.append((word, ipa))
            }
        }
        print("Tokenized IPA: \(supported)/\(entries.count)")
        for (word, ipa) in unsupported {
            print("Unsupported sample: \(word) /\(ipa)/")
        }
        for (word, ipa) in [("pin", "pˈɪn"), ("read", "ɹˈid"), ("listen", "lˈɪsən")] {
            guard IPAPhonemeTokenizer.tokenize(ipa) != nil else {
                fputs("Required sample failed: \(word)\n", stderr)
                exit(1)
            }
        }
    }
}
