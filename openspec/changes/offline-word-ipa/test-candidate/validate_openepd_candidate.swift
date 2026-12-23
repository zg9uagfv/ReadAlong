// validate_openepd_candidate.swift
//
// Tester-prep harness for OpenSpec change `offline-word-ipa`.
// NOT app code, not part of any Xcode target. Standalone: Foundation +
// CryptoKit only, no package manifest, no third-party dependencies.
//
// Usage:
//   swift validate_openepd_candidate.swift
//   swift validate_openepd_candidate.swift [openepd.json-path] [--manifest manifest.tsv-path]
//
// Or compile once and run the binary:
//   swiftc -O validate_openepd_candidate.swift -o validate_openepd_candidate
//   ./validate_openepd_candidate [same arguments]
//
// Default inputs are resolved relative to THIS file's location (#filePath):
//   dataset  : ../data-candidate/openepd.json
//   manifest : ../../add-word-phonics/audio-candidate/phonicademy/manifest.tsv
//
// Exit codes:
//   0  every assertion passed
//   1  at least one assertion failed
//   2  fatal error (missing/unreadable input, unparsable JSON or TSV)

import Foundation
import CryptoKit

// MARK: - Pinned expectations
//
// Every value below was measured on the pinned artifact and must only change
// together with a deliberate re-pin of the dataset (new upstream commit and/or
// new SHA-256 recorded in data-candidate/README.md). The dataset SHA-256 check
// below already guarantees byte-identity; the remaining counts are readable
// regression guards on top of it.

enum Pin {
    static let upstreamCommit = "f701f62f724dcc57155e67fe963adb119a9c2451"
    static let sha256 = "0103a034659d7440c1fa6255a890be4804e139b6c13d419feda44dd2ef834d6c"
    static let byteSize = 28_972_934
    static let entryCount = 281_502
    static let rarityMax = 281_501

    // Complete set of IPA source keys observed in the pinned artifact.
    static let allowedIPaKeys: Set<String> = [
        "misaki_gold", "misaki_silver",
        "cmu", "cmu2", "cmu3", "cmu4",
        "wikipron", "wikipron2", "wikipron3",
    ]

    // Planned preferred-source policy: misaki_gold FIRST, then cmu, then
    // misaki_silver, then wikipron. Numbered variants (cmu2+, wikipron2+) are
    // a last-resort fallback; in the pinned dataset only "ea" and "awre"
    // (which carry nothing but a wikipron2 value) need it.
    static let preferredChain = ["misaki_gold", "cmu", "misaki_silver", "wikipron"]

    static let misakiGoldCount = 89_346

    static let sourceCounts: [String: Int] = [
        "cmu": 126_043,
        "misaki_gold": 89_346,
        "wikipron": 77_106,
        "misaki_silver": 77_025,
        "wikipron2": 18_037,
        "cmu2": 8_444,
        "wikipron3": 3_530,
        "cmu3": 513,
        "cmu4": 154,
    ]

    struct WordRecord {
        let word: String
        let rarity: Double
        let ipa: [String: String]
        let altDisplay: String
    }

    // Exact records for the three sample words used by the app's listening
    // material (pin / read / listen).
    static let expectedRecords = [
        WordRecord(word: "pin", rarity: 6404.0,
                   ipa: ["misaki_gold": "pˈɪn", "cmu": "pˈɪn", "wikipron": "pɪn"],
                   altDisplay: "PIN"),
        WordRecord(word: "read", rarity: 390.0,
                   ipa: ["misaki_gold": "ɹˈid", "cmu": "ɹˈɛd", "cmu2": "ɹˈid",
                         "wikipron": "ɹid", "wikipron2": "ɹɛd"],
                   altDisplay: "READ"),
        WordRecord(word: "listen", rarity: 1421.0,
                   ipa: ["misaki_gold": "lˈɪsən", "cmu": "lˈɪsən", "wikipron": "lɪsən"],
                   altDisplay: "LISTEN"),
    ]

    struct FallbackCase {
        let word: String
        let source: String
        let value: String
    }

    // The only entries in the pinned dataset that lack all four primary
    // sources and therefore exercise the fallback leg of the policy.
    static let expectedFallbacks = [
        FallbackCase(word: "ea", source: "wikipron2", value: "iə"),
        FallbackCase(word: "awre", source: "wikipron2", value: "ɔɹ"),
    ]

    static let manifestHeader = ["file", "grapheme", "ipa", "keyword", "source_page", "bytes", "sha256"]
    static let manifestRowCount = 49
    static let schwa = "\u{0259}" // ə
}

// MARK: - Assertion machinery

final class Harness {
    private(set) var passed = 0
    private(set) var failed = 0
    private var counter = 0

    func section(_ title: String) {
        print("\n== \(title) ==")
    }

    func ok(_ name: String, _ detail: String = "") {
        counter += 1
        passed += 1
        print("[ok \(pad(counter))] \(name)\(detail.isEmpty ? "" : " — \(detail)")")
    }

    func fail(_ name: String, _ detail: String) {
        counter += 1
        failed += 1
        print("[FAIL \(pad(counter))] \(name) — \(detail)")
    }

    func expect(_ condition: Bool, _ name: String, _ detail: String = "") {
        if condition {
            ok(name, detail)
        } else {
            fail(name, detail.isEmpty ? "condition not met" : detail)
        }
    }

    private func pad(_ n: Int) -> String { String(format: "%02d", n) }
}

func fatal(_ message: String) -> Never {
    FileHandle.standardError.write(Data("FATAL: \(message)\n".utf8))
    exit(2)
}

func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

// Preferred-source resolution: first non-empty value along the policy chain,
// falling back to any remaining non-empty source in sorted-key order.
func resolvePreferredSource(_ ipa: [String: String]) -> (source: String, value: String)? {
    for key in Pin.preferredChain {
        if let value = ipa[key], !value.isEmpty {
            return (key, value)
        }
    }
    for key in ipa.keys.sorted() {
        if let value = ipa[key], !value.isEmpty {
            return (key, value)
        }
    }
    return nil
}

// MARK: - Argument parsing

let arguments = Array(CommandLine.arguments.dropFirst())
var datasetArgument: String?
var manifestArgument: String?

var argumentIndex = 0
while argumentIndex < arguments.count {
    switch arguments[argumentIndex] {
    case "--manifest":
        guard argumentIndex + 1 < arguments.count else {
            fatal("--manifest requires a path argument")
        }
        manifestArgument = arguments[argumentIndex + 1]
        argumentIndex += 2
    case "--help", "-h":
        print("""
        Usage: swift validate_openepd_candidate.swift [openepd.json-path] [--manifest manifest.tsv-path]
        Defaults are resolved relative to the harness file location:
          dataset  : ../data-candidate/openepd.json
          manifest : ../../add-word-phonics/audio-candidate/phonicademy/manifest.tsv
        """)
        exit(0)
    default:
        guard datasetArgument == nil else {
            fatal("unexpected extra argument: \(arguments[argumentIndex])")
        }
        datasetArgument = arguments[argumentIndex]
        argumentIndex += 1
    }
}

// MARK: - Default input resolution
//
// `#filePath` records the source path exactly as handed to the compiler, so it
// can be relative. Defaults are therefore resolved against candidate base
// directories — the harness file's own directory first, then the process
// working directory, then the executable's directory — and the first base
// whose default dataset path exists wins. An explicit CLI argument always
// overrides the default (interpreted relative to the working directory).

let currentWorkingDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)

func absolutize(_ path: String) -> URL {
    path.hasPrefix("/") ? URL(fileURLWithPath: path) : currentWorkingDirectory.appendingPathComponent(path)
}

var candidateBases: [URL] = []
func addCandidateBase(_ url: URL) {
    if !candidateBases.contains(url) {
        candidateBases.append(url)
    }
}
addCandidateBase(absolutize(#filePath).deletingLastPathComponent())
addCandidateBase(currentWorkingDirectory)
if let executableArgument = CommandLine.arguments.first {
    addCandidateBase(absolutize(executableArgument).deletingLastPathComponent())
}

func resolveDefaultInput(_ relativePath: String, description: String) -> URL {
    for base in candidateBases {
        let candidate = base.appendingPathComponent(relativePath)
        if FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }
    }
    let tried = candidateBases.map { $0.appendingPathComponent(relativePath).path }
    fatal("cannot find default \(description) (\(relativePath)); tried:\n  " + tried.joined(separator: "\n  ")
        + "\nPass the path explicitly as an argument instead.")
}

let datasetURL = datasetArgument.map { absolutize($0) }
    ?? resolveDefaultInput("../data-candidate/openepd.json", description: "dataset")
let manifestURL = manifestArgument.map { absolutize($0) }
    ?? resolveDefaultInput("../../add-word-phonics/audio-candidate/phonicademy/manifest.tsv", description: "manifest")

let harness = Harness()

print("OpenEPD offline-word-ipa candidate harness (tester prep; not app code)")
print("script   : \(absolutize(#filePath).path)")
print("dataset  : \(datasetURL.path)")
print("manifest : \(manifestURL.path)")
print("pinned upstream commit: \(Pin.upstreamCommit)")

// MARK: - 1. Dataset pin and integrity

harness.section("1. Dataset pin & integrity")

guard let datasetData = try? Data(contentsOf: datasetURL) else {
    fatal("cannot read dataset at \(datasetURL.path)")
}

harness.expect(datasetData.count == Pin.byteSize,
               "dataset byte size matches pin",
               "expected \(Pin.byteSize), actual \(datasetData.count)")

let datasetDigest = sha256Hex(datasetData)
harness.expect(datasetDigest == Pin.sha256,
               "dataset SHA-256 matches pin (CryptoKit)",
               "expected \(Pin.sha256), actual \(datasetDigest)")

// MARK: - 2. Dataset schema and counts

harness.section("2. Dataset schema & counts")

let parsedJSON: Any
do {
    parsedJSON = try JSONSerialization.jsonObject(with: datasetData, options: [])
} catch {
    fatal("dataset is not valid JSON: \(error)")
}

guard let root = parsedJSON as? [String: Any] else {
    harness.fail("top level is a JSON object", "got \(type(of: parsedJSON))")
    print("\n\(harness.passed) passed, \(harness.failed) failed — aborting: dataset root is not an object")
    exit(1)
}
harness.ok("top level is a JSON object")

harness.expect(root.count == Pin.entryCount,
               "entry count matches pin",
               "expected \(Pin.entryCount), actual \(root.count)")

var keySetViolations: [String] = []
var rarityViolations: [String] = []
var altDisplayViolations: [String] = []
var emptyIpaWords: [String] = []
var emptyValueWords: [String] = []
var ipaKeyViolations: [String] = []
var rarities: [Double] = []
var observedIPaKeys = Set<String>()
var sourceCounts: [String: Int] = [:]

// Policy evaluation accumulators
var unresolvedWords: [String] = []
var resolvedCount = 0
var misakiGoldPresent = 0
var misakiGoldChosen = 0
var fallbackHits: [Pin.FallbackCase] = []

for (word, rawEntry) in root {
    guard let entry = rawEntry as? [String: Any] else {
        keySetViolations.append("\(word): entry is not an object")
        continue
    }

    if Set(entry.keys) != ["rarity", "ipa", "alt_display"] {
        keySetViolations.append("\(word): keys \(entry.keys.sorted())")
    }

    if let rarityNumber = entry["rarity"] as? NSNumber {
        let rarity = rarityNumber.doubleValue
        if rarity.isFinite, rarity == rarity.rounded() {
            rarities.append(rarity)
        } else {
            rarityViolations.append("\(word): rarity \(rarity) is not an integral number")
        }
    } else {
        rarityViolations.append("\(word): rarity missing or not a number")
    }

    if let altDisplay = entry["alt_display"] as? String, !altDisplay.isEmpty {
        // ok
    } else {
        altDisplayViolations.append("\(word): alt_display missing or empty")
    }

    guard let ipa = entry["ipa"] as? [String: String] else {
        emptyIpaWords.append("\(word): ipa missing or not [String: String]")
        continue
    }
    if ipa.isEmpty {
        emptyIpaWords.append("\(word): ipa object is empty")
        continue
    }
    for (source, value) in ipa {
        observedIPaKeys.insert(source)
        sourceCounts[source, default: 0] += 1
        if value.isEmpty {
            emptyValueWords.append("\(word): source \(source) has an empty value")
        }
    }

    if let chosen = resolvePreferredSource(ipa) {
        resolvedCount += 1
        if ipa["misaki_gold"] != nil {
            misakiGoldPresent += 1
            if chosen.source == "misaki_gold" {
                misakiGoldChosen += 1
            }
        }
        if !Pin.preferredChain.contains(chosen.source) {
            fallbackHits.append(Pin.FallbackCase(word: word, source: chosen.source, value: chosen.value))
        }
    } else {
        unresolvedWords.append(word)
    }
}

harness.expect(keySetViolations.isEmpty,
               "every entry has exactly the keys {rarity, ipa, alt_display}",
               keySetViolations.isEmpty ? "checked \(root.count) entries" : keySetViolations.prefix(5).joined(separator: "; "))

harness.expect(rarityViolations.isEmpty,
               "every rarity is an integral number",
               rarityViolations.isEmpty ? "checked \(root.count) entries" : rarityViolations.prefix(5).joined(separator: "; "))

let sortedRarities = rarities.sorted()
let expectedRaritySequence = Array(0...Pin.rarityMax).map(Double.init)
harness.expect(sortedRarities == expectedRaritySequence,
               "rarity values are a bijection onto 0...\(Pin.rarityMax)",
               "count \(rarities.count), min \(sortedRarities.first ?? -1), max \(sortedRarities.last ?? -1)")

harness.expect(altDisplayViolations.isEmpty,
               "every alt_display is a non-empty string",
               altDisplayViolations.isEmpty ? "checked \(root.count) entries" : altDisplayViolations.prefix(5).joined(separator: "; "))

harness.expect(emptyIpaWords.isEmpty,
               "no missing IPA records (every entry has a non-empty ipa object)",
               emptyIpaWords.isEmpty ? "checked \(root.count) entries" : emptyIpaWords.prefix(5).joined(separator: "; "))

harness.expect(emptyValueWords.isEmpty,
               "no empty IPA values anywhere in the dataset",
               emptyValueWords.isEmpty ? "checked \(root.count) entries" : emptyValueWords.prefix(5).joined(separator: "; "))

harness.expect(observedIPaKeys == Pin.allowedIPaKeys,
               "observed IPA source keys equal the pinned key set",
               "observed \(observedIPaKeys.sorted())")

let countMismatches = Pin.sourceCounts.filter { (source, expected) in
    sourceCounts[source] != expected
}.map { (source, expected) in
    "\(source): expected \(expected), actual \(sourceCounts[source] ?? 0)"
}
let unexpectedSources = sourceCounts.keys.filter { !Pin.sourceCounts.keys.contains($0) }.sorted()
harness.expect(countMismatches.isEmpty && unexpectedSources.isEmpty,
               "per-source IPA counts match the pinned table",
               countMismatches.isEmpty && unexpectedSources.isEmpty
                   ? Pin.sourceCounts.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
                   : (countMismatches + unexpectedSources.map { "unexpected source \($0)" }).joined(separator: "; "))

// MARK: - 3. Exact sample records (pin / read / listen)

harness.section("3. Exact sample records")

for expected in Pin.expectedRecords {
    guard let rawEntry = root[expected.word] as? [String: Any] else {
        harness.fail("exact record '\(expected.word)'", "word missing from dataset")
        continue
    }
    var problems: [String] = []

    if let rarity = (rawEntry["rarity"] as? NSNumber)?.doubleValue {
        if rarity != expected.rarity {
            problems.append("rarity expected \(expected.rarity), got \(rarity)")
        }
    } else {
        problems.append("rarity missing or not a number")
    }

    if let ipa = rawEntry["ipa"] as? [String: String] {
        if ipa != expected.ipa {
            problems.append("ipa expected \(expected.ipa), got \(ipa)")
        }
    } else {
        problems.append("ipa missing or not [String: String]")
    }

    if let altDisplay = rawEntry["alt_display"] as? String {
        if altDisplay != expected.altDisplay {
            problems.append("alt_display expected '\(expected.altDisplay)', got '\(altDisplay)'")
        }
    } else {
        problems.append("alt_display missing or not a string")
    }

    if problems.isEmpty {
        harness.ok("exact record '\(expected.word)'",
                   "rarity=\(expected.rarity), alt_display=\(expected.altDisplay), ipa=\(expected.ipa.count) sources")
    } else {
        harness.fail("exact record '\(expected.word)'", problems.joined(separator: "; "))
    }
}

// MARK: - 4. Preferred-source policy (misaki_gold first)

harness.section("4. Preferred-source policy (misaki_gold first)")

harness.expect(unresolvedWords.isEmpty,
               "policy resolves a non-empty IPA for every entry",
               unresolvedWords.isEmpty
                   ? "\(resolvedCount)/\(root.count) entries resolve"
                   : "unresolved: \(unresolvedWords.prefix(5).joined(separator: ", "))")

harness.expect(misakiGoldPresent == Pin.misakiGoldCount && misakiGoldChosen == misakiGoldPresent,
               "misaki_gold is chosen for every entry that has it",
               "present \(misakiGoldPresent), chosen \(misakiGoldChosen)")

for expected in Pin.expectedRecords {
    guard let rawEntry = root[expected.word] as? [String: Any],
          let ipa = rawEntry["ipa"] as? [String: String],
          let chosen = resolvePreferredSource(ipa) else {
        harness.fail("policy picks misaki_gold for '\(expected.word)'", "could not resolve")
        continue
    }
    let expectedValue = expected.ipa["misaki_gold"] ?? ""
    harness.expect(chosen.source == "misaki_gold" && chosen.value == expectedValue,
                   "policy picks misaki_gold for '\(expected.word)'",
                   "source=\(chosen.source), value=\(chosen.value)")
}

let sortedFallbacks = fallbackHits.sorted { $0.word < $1.word }
let expectedFallbacks = Pin.expectedFallbacks.sorted { $0.word < $1.word }
harness.expect(sortedFallbacks.count == expectedFallbacks.count
                   && zip(sortedFallbacks, expectedFallbacks).allSatisfy {
                       $0.word == $1.word && $0.source == $1.source && $0.value == $1.value
                   },
               "fallback leg is exercised only by the pinned 'ea' and 'awre' cases",
               "actual \(sortedFallbacks.map { "\($0.word)->\($0.source):\"\($0.value)\"" })")

// MARK: - 5. Phonicademy manifest integrity and schwa absence

harness.section("5. Phonicademy manifest integrity & /ə/ absence")

guard let manifestData = try? Data(contentsOf: manifestURL) else {
    fatal("cannot read manifest at \(manifestURL.path)")
}
guard let manifestText = String(data: manifestData, encoding: .utf8) else {
    fatal("manifest at \(manifestURL.path) is not valid UTF-8")
}

let manifestLines = manifestText
    .split(separator: "\n", omittingEmptySubsequences: true)
    .map { $0.hasSuffix("\r") ? String($0.dropLast()) : String($0) }

guard let headerLine = manifestLines.first else {
    fatal("manifest at \(manifestURL.path) is empty")
}
harness.expect(headerLine.components(separatedBy: "\t") == Pin.manifestHeader,
               "manifest header is exactly file/grapheme/ipa/keyword/source_page/bytes/sha256",
               "actual \(headerLine)")

let manifestRows = Array(manifestLines.dropFirst())
harness.expect(manifestRows.count == Pin.manifestRowCount,
               "manifest row count matches pin",
               "expected \(Pin.manifestRowCount), actual \(manifestRows.count)")

let manifestDirectory = manifestURL.deletingLastPathComponent()
var fieldCountViolations: [String] = []
var missingFileViolations: [String] = []
var byteMismatchViolations: [String] = []
var hashMismatchViolations: [String] = []
var schwaIPAViolations: [String] = []
var schwaMentionViolations: [String] = []
var manifestFileSet = Set<String>()

for line in manifestRows {
    let fields = line.components(separatedBy: "\t")
    guard fields.count == 7 else {
        fieldCountViolations.append("expected 7 columns, got \(fields.count): \(line)")
        continue
    }
    let (file, _, ipa, keyword, sourcePage, bytes, expectedHash) =
        (fields[0], fields[1], fields[2], fields[3], fields[4], fields[5], fields[6])
    manifestFileSet.insert(file)

    if file.isEmpty || ipa.isEmpty || expectedHash.isEmpty {
        fieldCountViolations.append("empty required field in row: \(line)")
        continue
    }

    let audioURL = manifestDirectory.appendingPathComponent(file)
    guard let audioData = try? Data(contentsOf: audioURL) else {
        missingFileViolations.append(file)
        continue
    }
    if let declaredBytes = Int(bytes), declaredBytes != audioData.count {
        byteMismatchViolations.append("\(file): declared \(declaredBytes), actual \(audioData.count)")
    }
    if sha256Hex(audioData) != expectedHash {
        hashMismatchViolations.append(file)
    }

    if ipa.contains(Pin.schwa) {
        schwaIPAViolations.append("\(file): ipa column '\(ipa)' contains schwa")
    }
    let mentionText = "\(file) \(keyword) \(sourcePage)".lowercased()
    if mentionText.contains("schwa") {
        schwaMentionViolations.append("\(file): schwa mentioned in row metadata")
    }
}

harness.expect(fieldCountViolations.isEmpty,
               "every manifest row has 7 well-formed columns",
               fieldCountViolations.isEmpty ? "checked \(manifestRows.count) rows" : fieldCountViolations.prefix(5).joined(separator: "; "))

harness.expect(missingFileViolations.isEmpty,
               "every manifest-listed mp3 exists next to the manifest",
               missingFileViolations.isEmpty ? "checked \(manifestRows.count) files" : missingFileViolations.prefix(5).joined(separator: ", "))

harness.expect(byteMismatchViolations.isEmpty,
               "every mp3 byte size matches the manifest bytes column",
               byteMismatchViolations.isEmpty ? "checked \(manifestRows.count) files" : byteMismatchViolations.prefix(5).joined(separator: "; "))

harness.expect(hashMismatchViolations.isEmpty,
               "every mp3 SHA-256 matches the manifest sha256 column",
               hashMismatchViolations.isEmpty ? "checked \(manifestRows.count) files" : hashMismatchViolations.prefix(5).joined(separator: ", "))

harness.expect(schwaIPAViolations.isEmpty,
               "ASSERT: manifest has NO /ə/ (U+0259) audio — no ipa column contains schwa",
               schwaIPAViolations.isEmpty
                   ? "checked \(manifestRows.count) ipa labels"
                   : schwaIPAViolations.prefix(5).joined(separator: "; "))

harness.expect(schwaMentionViolations.isEmpty,
               "no manifest row mentions schwa in file/grapheme/keyword/source_page",
               schwaMentionViolations.isEmpty ? "checked \(manifestRows.count) rows" : schwaMentionViolations.prefix(5).joined(separator: "; "))

let onDiskMP3s = ((try? FileManager.default.contentsOfDirectory(at: manifestDirectory, includingPropertiesForKeys: nil)) ?? [])
    .filter { $0.pathExtension == "mp3" }
    .map { $0.lastPathComponent }
let onDiskMP3Set = Set(onDiskMP3s)
harness.expect(onDiskMP3Set == manifestFileSet,
               "mp3 files on disk exactly match the manifest file set (no unlisted audio)",
               "disk \(onDiskMP3Set.count), manifest \(manifestFileSet.count)")

// MARK: - 6. 'listen' playability conclusion

harness.section("6. 'listen' playability conclusion")

guard let listenRaw = root["listen"] as? [String: Any],
      let listenIPA = listenRaw["ipa"] as? [String: String],
      let listenChosen = resolvePreferredSource(listenIPA) else {
    harness.fail("'listen' record resolvable", "could not resolve 'listen' IPA")
    print("\n\(harness.passed) passed, \(harness.failed) failed")
    exit(harness.failed == 0 ? 0 : 1)
}

let listenContainsSchwa = listenChosen.value.contains(Pin.schwa)
harness.expect(listenContainsSchwa,
               "'listen' preferred IPA contains schwa /ə/",
               "preferred IPA \"\(listenChosen.value)\" (source \(listenChosen.source))")

harness.expect(schwaIPAViolations.isEmpty,
               "manifest provides no /ə/ clip to cover that schwa",
               "0 of \(manifestRows.count) manifest rows carry schwa")

harness.expect(listenContainsSchwa && schwaIPAViolations.isEmpty,
               "ASSERT: 'listen' CANNOT be declared fully playable with the Phonicademy candidate",
               "preferred IPA \"\(listenChosen.value)\" needs /ə/, but the candidate manifest has no /ə/ audio")

// MARK: - Summary

print("")
print("\(harness.passed) passed, \(harness.failed) failed")
let exitCode: Int32 = harness.failed == 0 ? 0 : 1
print("exit code: \(exitCode)")
exit(exitCode)
