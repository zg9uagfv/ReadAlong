import CryptoKit
import Foundation

// Packaged-audio manifest validator (review round 2, Act On 3 test gap).
//
// The existing validate_openepd_candidate harness only checks the raw
// 49-MP3 audit copy; nothing verified the WAV bundle that actually ships.
// This check validates a PhonicsAudio directory — the repo one or the one
// inside a built .app — against its phonicademy-manifest.tsv:
//   - header + 7-column schema on every row
//   - unique canonical IPA keys (via the production equivalence table)
//   - expected row count (default: every listed row must exist on disk)
//   - per-file bytes + SHA-256 match
//   - no unlisted or missing .wav files
//
// Compile together with ReadAlong/OfflineIPAPlayback.swift (the canonical
// key check uses PhonicademyAudioCatalog.canonicalIPAToken):
//
//   swiftc ReadAlong/OfflineIPAPlayback.swift \
//     openspec/changes/offline-word-ipa/test-candidate/OfflinePackagedAudioManifest.swift \
//     -o <out>
//   <out> <PhonicsAudioDir> [expectedWavCount]

private struct Row {
    let file: String
    let ipa: String
    let bytes: Int
    let sha256: String
}

@main
struct OfflinePackagedAudioManifest {
    static func main() throws {
        let arguments = CommandLine.arguments.dropFirst()
        guard let directoryArgument = arguments.first else {
            fputs("usage: OfflinePackagedAudioManifest <PhonicsAudioDir> [expectedWavCount]\n", stderr)
            exit(2)
        }
        let directory = URL(fileURLWithPath: directoryArgument, isDirectory: true)
        let manifestURL = directory.appendingPathComponent("phonicademy-manifest.tsv")
        let text = try String(contentsOf: manifestURL, encoding: .utf8)

        var failures = 0
        func fail(_ message: String) {
            failures += 1
            print("FAIL \(message)")
        }

        var rows: [Row] = []
        var canonicalKeys: [String: String] = [:]
        for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: true).enumerated() {
            if index == 0 {
                if line != "file\tgrapheme\tipa\tkeyword\tsource_page\tbytes\tsha256" {
                    fail("header mismatch: \(line)")
                }
                continue
            }
            let columns = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard columns.count == 7 else {
                fail("row \(index + 1): expected 7 columns, got \(columns.count)")
                continue
            }
            rows.append(Row(
                file: columns[0], ipa: columns[2],
                bytes: Int(columns[5]) ?? -1, sha256: columns[6]))
            let key = PhonicademyAudioCatalog.canonicalIPAToken(
                columns[2].trimmingCharacters(in: CharacterSet(charactersIn: "/")))
            if let existing = canonicalKeys[key] {
                fail("duplicate canonical IPA key \(key): \(existing) and \(columns[0])")
            } else {
                canonicalKeys[key] = columns[0]
            }
        }

        if let expected = arguments.dropFirst().first.flatMap(Int.init), rows.count != expected {
            fail("expected \(expected) manifest rows, got \(rows.count)")
        }

        let wavFiles = (try FileManager.default.contentsOfDirectory(atPath: directory.path))
            .filter { $0.hasSuffix(".wav") }
            .sorted()
        let listedFiles = rows.map(\.file).sorted()
        let extra = wavFiles.filter { !listedFiles.contains($0) }
        let missing = listedFiles.filter { !wavFiles.contains($0) }
        if !extra.isEmpty { fail("unlisted WAVs in bundle: \(extra.joined(separator: ", "))") }
        if !missing.isEmpty { fail("listed but absent on disk: \(missing.joined(separator: ", "))") }

        for row in rows where !missing.contains(row.file) {
            let url = directory.appendingPathComponent(row.file)
            let data = try Data(contentsOf: url)
            let actualSha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            if actualSha != row.sha256 {
                fail("\(row.file): sha256 mismatch")
            }
            if data.count != row.bytes {
                fail("\(row.file): bytes \(data.count) != manifest \(row.bytes)")
            }
        }

        print("\(rows.count) manifest rows, \(wavFiles.count) WAVs on disk")
        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("ALL PASS")
    }
}
