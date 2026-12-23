import Foundation

@main
struct OfflinePronunciationDictionarySmoke {
    static func main() async throws {
        let arguments = CommandLine.arguments.dropFirst()
        guard let path = arguments.first else {
            fputs("usage: OfflinePronunciationDictionarySmoke <openepd.json>\n", stderr)
            exit(2)
        }

        let dictionary = try OfflinePronunciationDictionary(data: Data(contentsOf: URL(fileURLWithPath: path)))
        var failures = 0
        var checks = 0

        func expect(_ label: String, _ condition: @autoclosure () -> Bool) {
            checks += 1
            if condition() {
                print("PASS \(label)")
            } else {
                failures += 1
                print("FAIL \(label)")
            }
        }

        let pin = dictionary.lookup("pin", isAmerican: true)
        expect("pin uses misaki_gold IPA", pin == .init(ipa: "pˈɪn", source: "misaki_gold"))

        let read = dictionary.lookup("read", isAmerican: true)
        expect("read uses verified present-tense IPA with length", read == .init(ipa: "ɹˈiːd", source: "cambridge-us-checked"))

        expect("beautiful uses verified US flap IPA", dictionary.lookup("beautiful", isAmerican: true) == .init(ipa: "ˈbjuːt̬əfəl", source: "cambridge-us-checked"))
        expect("playground uses verified US stress", dictionary.lookup("playground", isAmerican: true) == .init(ipa: "ˈpleɪɡɹaʊnd", source: "cambridge-us-checked"))
        expect("uncomfortable uses a verified complete US variant", dictionary.lookup("uncomfortable", isAmerican: true) == .init(ipa: "ʌnˈkʌmfɚt̬əbəl", source: "cambridge-us-checked"))
        expect("uncomfortable IPA splits without dropping phones", IPAPhonemeTokenizer.tokenize("ʌnˈkʌmfɚt̬əbəl") == ["ʌ", "n", "k", "ʌ", "m", "f", "ɚ", "t̬", "ə", "b", "ə", "l"])

        let traditionally = dictionary.lookup("traditionally", isAmerican: true)
        expect("traditionally keeps all dictionary phones", traditionally?.ipa == "tɹədˈɪʃənəli")
        expect("traditionally IPA splits without dropping phones", traditionally.flatMap { IPAPhonemeTokenizer.tokenize($0.ipa) } == ["t", "ɹ", "ə", "d", "ɪ", "ʃ", "ə", "n", "ə", "l", "i"])

        let listen = dictionary.lookup("listen", isAmerican: true)
        expect("listen keeps its schwa in IPA", listen == .init(ipa: "lˈɪsən", source: "misaki_gold"))

        let fallback = dictionary.lookup("ea", isAmerican: true)
        expect("source priority reaches a later variant", fallback == .init(ipa: "iə", source: "wikipron2"))

        expect("unknown word returns no IPA", dictionary.lookup("codexnotaword", isAmerican: true) == nil)
        expect("UK does not receive US OpenEPD data", dictionary.lookup("pin", isAmerican: false) == nil)
        expect("lookup trims and lowercases", dictionary.lookup("  PIN  ", isAmerican: true) == pin)

        // 弯撇号归一化（评审 Act On 6）：数据集 8,107 条含撇号词条全部为直撇号、
        // 0 条弯撇号，查询侧 ’/‘ 必须归一化为 '。
        let dontStraight = dictionary.lookup("don't", isAmerican: true)
        expect("don't has a dataset entry (non-nil baseline)", dontStraight != nil)
        expect("curly apostrophe (U+2019) lookup matches straight", dictionary.lookup("don\u{2019}t", isAmerican: true) == dontStraight)
        expect("left single quote (U+2018) lookup matches straight", dictionary.lookup("don\u{2018}t", isAmerican: true) == dontStraight)

        // 复审第三轮（Act On 5 测试强度缺口）：先证"UK 不初始化解码任务"，
        // 再证 US 解码可用。lookupBundled 经 Bundle.main 读取 openepd.json
        // ——CLI 工具的 Bundle.main 即可执行文件所在目录；测试自管理该文件
        // 生命周期（运行前删除、结束后清理），README 无需预拷贝步骤。
        // 证明逻辑：bundledTask 是静态 let，首次访问即启动 loadBundled；
        // 若 UK 查询（资源缺失时）错误触碰了它，loadBundled 因资源缺失把
        // nil 永久缓存，步骤 2 的 US 查询必为 nil。故步骤 2 PASS 即步骤 1
        // 守卫有效的证明（评审独立探针同款方法）。
        let stagedResource = Bundle.main.bundleURL.appendingPathComponent("openepd.json")
        let sourceResource = URL(fileURLWithPath: path).standardizedFileURL
        let selfManaged = stagedResource.standardizedFileURL != sourceResource
        if selfManaged {
            try? FileManager.default.removeItem(at: stagedResource)
        }
        // 步骤 1：资源缺失 + UK 查询 → nil，且不得触碰 bundledTask。
        let ukFirst = await OfflinePronunciationDictionary.lookupBundled("pin", isAmerican: false)
        expect("async UK lookup with resource absent returns nil (no task initialization)", ukFirst == nil)
        // 给（守卫若失效会启动的）后台任务留出失败时间窗，消除调度竞态：
        // 资源缺失时 loadBundled 的 url 查找即时失败，50 ms 远超所需。
        try? await Task.sleep(nanoseconds: 50_000_000)
        // 步骤 2：挂载资源后 US 查询必须解码成功。
        if selfManaged {
            try FileManager.default.copyItem(at: sourceResource, to: stagedResource)
        }
        let asyncPin = await OfflinePronunciationDictionary.lookupBundled("pin", isAmerican: true)
        expect("async lookupBundled decodes US after UK proved no task init", asyncPin == pin)
        // 词键守卫（共享任务侧）：并发查询不同词必须各自返回本词结果，
        // 不互相串写（WordDetailView 侧的过期写回守卫以词键比对实现）。
        async let concurrentPin = OfflinePronunciationDictionary.lookupBundled("pin", isAmerican: true)
        async let concurrentListen = OfflinePronunciationDictionary.lookupBundled("listen", isAmerican: true)
        let (concurrentPinResult, concurrentListenResult) = await (concurrentPin, concurrentListen)
        expect("concurrent async lookups stay word-keyed",
               concurrentPinResult == pin && concurrentListenResult == listen)
        if selfManaged {
            try? FileManager.default.removeItem(at: stagedResource)
        }

        print("\n\(checks - failures) passed, \(failures) failed")
        if failures > 0 { exit(1) }
    }
}
