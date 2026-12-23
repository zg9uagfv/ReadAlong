import Foundation

struct OfflinePronunciationDictionary {
    struct Pronunciation: Equatable {
        let ipa: String
        let source: String
    }

    private struct Entry: Decodable {
        let ipa: [String: String]
    }

    private static let sourcePriority = [
        "misaki_gold", "cmu", "misaki_silver", "wikipron", "wikipron2",
        "cmu2", "wikipron3", "cmu3", "cmu4",
    ]

    private static let validatedAmericanIPA: [String: String] = [
        "read": "ɹˈiːd",
        "beautiful": "ˈbjuːt̬əfəl",
        "playground": "ˈpleɪɡɹaʊnd",
        "uncomfortable": "ʌnˈkʌmfɚt̬əbəl",
    ]

    private let entries: [String: Entry]

    init(data: Data) throws {
        entries = try JSONDecoder().decode([String: Entry].self, from: data)
    }

    func lookup(_ word: String, isAmerican: Bool) -> Pronunciation? {
        guard isAmerican else { return nil }
        // 弯撇号归一化（评审 Act On 6）：排版文本的 `’`（U+2019）/`‘`（U+2018）
        // 统一为直撇号 `'`。数据集 8,107 条含撇号词条全部使用直撇号、0 条弯撇号，
        // 因此只需归一化查询侧；与 DictionaryService 的合法词正则口径一致。
        let key = word
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
        guard !key.isEmpty else { return nil }
        if let ipa = Self.validatedAmericanIPA[key] {
            return Pronunciation(ipa: ipa, source: "cambridge-us-checked")
        }
        guard let entry = entries[key] else { return nil }
        for source in Self.sourcePriority {
            if let ipa = entry.ipa[source], !ipa.isEmpty {
                return Pronunciation(ipa: ipa, source: source)
            }
        }
        return nil
    }

    /// 共享后台加载任务（评审 Act On 5）：28.97 MB JSON 解码约 1.05s，
    /// 绝不在 MainActor 上同步执行。`Task.detached` 在协作线程池解码，
    /// 静态 `let` 保证全局仅一个任务/一份缓存；后续 await 立即取回结果。
    /// 首次加载完成前调用方得到 nil（优雅占位，见 WordDetailView）。
    private static func loadBundled() -> OfflinePronunciationDictionary? {
        guard let url = Bundle.main.url(forResource: "openepd", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? OfflinePronunciationDictionary(data: data)
    }

    private static let bundledTask: Task<OfflinePronunciationDictionary?, Never> =
        Task.detached(priority: .userInitiated, operation: loadBundled)

    static func lookupBundled(_ word: String, isAmerican: Bool) async -> Pronunciation? {
        // 复审第二轮：英式查询立即返回，绝不触碰共享后台解码任务
        //（访问 bundledTask 即会触发 28.97 MB JSON 的解码）。
        guard isAmerican else { return nil }
        return await bundledTask.value?.lookup(word, isAmerican: isAmerican)
    }
}
