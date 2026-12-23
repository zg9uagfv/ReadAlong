import AVFoundation
import CryptoKit
import Foundation

// Deterministic Phonicademy asset analysis and trimming tool.
//
// Subcommands:
//   stats  <manifest> <audioDir>
//       Per-file decode + RMS envelope statistics (threshold tuning aid).
//   bursts <manifest> <audioDir> [mergeMs] [thrScalePct] [thrFloorMult]
//       Per-file audible-occurrence (burst) detection report.
//   trim   <manifest> <srcDir> <outDir> <provenanceTsv> [mergeMs] [thrScalePct] [thrFloorMult]
//       Decode each source, detect bursts, keep the first complete audible
//       occurrence (with pre/post roll so consonant onsets and release tails
//       are not cut), write canonical mono Int16 WAV, and emit a provenance
//       TSV recording source SHA-256, burst count, and trim boundaries.
//       Review round 2 (Act On 3): when the post-roll would reach the next
//       occurrence (ng.wav cut into the second "ŋ" attack), the kept window
//       is clamped into the silent gap before the next burst onset and the
//       final 10 ms are faded out to avoid a click. Sources listed in
//       `excludedSources` (k.mp3 dedupe + four unreachable composite
//       phonemes) are skipped deterministically.
//   manifest <sourceManifest> <wavDir> <manifestOut>
//       Rebuild the bundled 7-column manifest from the trimmed WAVs:
//       file/grapheme/ipa/keyword/source_page from the source row, bytes +
//       SHA-256 of the WAV on disk. Excluded sources are skipped, so the
//       output always matches the trim output set.
//
// The algorithm is deterministic: same inputs and parameters always produce
// byte-identical WAV output (no resampling, no lossy re-encode).

/// Source files intentionally not bundled, with reasons (review rounds 1–2).
/// The raw originals stay byte-identical in the audio-candidate directory.
let excludedSources: [String: String] = [
    // Byte-identical duplicate of c.mp3 (sha256 7651cbb0...); deduped to c.wav.
    "k.mp3": "byte-identical duplicate of c.mp3 (deduped to c.wav)",
    // Unreachable composites: the strict US tokenizer never emits them as a
    // single token (it splits /ks/→k+s, /ŋk/→ŋ+k, /kw/→k+w, /ju/→j+u), so no
    // dictionary query can ever match their manifest rows. qu.wav was
    // additionally corrupted by merge-splitting: the 130 ms gap between the
    // /k/ and /w/ halves of /kw/ exceeded mergeMs=120, so only /k/ survived.
    "x.mp3": "unreachable composite /ks/ (tokenizer emits k+s)",
    "nk.mp3": "unreachable composite /ŋk/ (tokenizer emits ŋ+k)",
    "qu.mp3": "unreachable composite /kw/ (tokenizer emits k+w; merge-split also corrupted it)",
    "u-e.mp3": "unreachable composite /ju/ (tokenizer emits j+u)",
]

struct ManifestRow {
    let file: String
    let grapheme: String
    let ipa: String
    let keyword: String
    let sourcePage: String
    let bytes: Int
    let sha256: String
}

struct PhonicsAudioError: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { self.description = message }
}

func loadManifest(_ path: String) throws -> [ManifestRow] {
    let text = try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
    var rows: [ManifestRow] = []
    for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: true).enumerated() {
        if index == 0 { continue }
        let columns = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard columns.count >= 7 else { throw PhonicsAudioError("bad manifest row \(index + 1)") }
        rows.append(ManifestRow(
            file: columns[0], grapheme: columns[1], ipa: columns[2], keyword: columns[3],
            sourcePage: columns[4], bytes: Int(columns[5]) ?? -1, sha256: columns[6]))
    }
    return rows
}

func sha256File(_ url: URL) throws -> String {
    let data = try Data(contentsOf: url)
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

// MARK: - Decode

/// Decodes an audio file to canonical Float32 mono at the file's native sample
/// rate via AVAudioFile.processingFormat. No resampling; all bundled sources
/// are already mono so no downmix decisions are needed.
func decodeMonoFloat32(_ url: URL) throws -> (samples: [Float], sampleRate: Double) {
    let file = try AVAudioFile(forReading: url)
    let sourceFormat = file.processingFormat
    guard let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: sourceFormat.sampleRate,
        channels: 1,
        interleaved: false) else {
        throw PhonicsAudioError("cannot build target format for \(url.lastPathComponent)")
    }
    guard sourceFormat.channelCount >= 1,
          let converter = AVAudioConverter(from: sourceFormat, to: targetFormat),
          let inputBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: 8192) else {
        throw PhonicsAudioError("cannot convert \(url.lastPathComponent)")
    }

    var samples: [Float] = []
    while true {
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: 8192) else {
            throw PhonicsAudioError("output buffer allocation failed")
        }
        var error: NSError?
        let consumed = converter.convert(to: outputBuffer, error: &error) { _, status in
            do {
                try file.read(into: inputBuffer, frameCount: 8192)
                if inputBuffer.frameLength == 0 {
                    status.pointee = .endOfStream
                    return nil
                }
                status.pointee = .haveData
                return inputBuffer
            } catch {
                // macOS 27 SDK reports end-of-file as an error instead of a
                // zero-length read; either way the input is exhausted.
                status.pointee = .endOfStream
                return nil
            }
        }
        if let error {
            throw PhonicsAudioError("convert error: \(error.localizedDescription)")
        }
        if consumed == .error {
            throw PhonicsAudioError("convert failed for \(url.lastPathComponent)")
        }
        if let channel = outputBuffer.floatChannelData?[0], outputBuffer.frameLength > 0 {
            samples.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(outputBuffer.frameLength)))
        }
        if consumed == .endOfStream || outputBuffer.frameLength == 0 { break }
    }
    return (samples, sourceFormat.sampleRate)
}

// MARK: - Envelope and burst detection

struct Burst {
    let startSample: Int
    let endSample: Int
    var startSeconds: Double { Double(startSample) / sampleRate }
    var endSeconds: Double { Double(endSample) / sampleRate }
    let sampleRate: Double
}

struct EnvelopeAnalysis {
    let windowRms: [Float]
    let windowSeconds: Double
    let hopSeconds: Double
    let sampleRate: Double
    let totalSamples: Int
    let floorRms: Float
    let peakRms: Float
}

func analyzeEnvelope(
    _ samples: [Float], sampleRate: Double,
    windowMs: Double = 10, hopMs: Double = 5
) -> EnvelopeAnalysis {
    let window = max(1, Int(sampleRate * windowMs / 1000))
    let hop = max(1, Int(sampleRate * hopMs / 1000))
    var windowRms: [Float] = []
    windowRms.reserveCapacity((samples.count - window) / hop + 1)
    var index = 0
    while index + window <= samples.count {
        var sum: Float = 0
        for offset in 0..<window {
            let value = samples[index + offset]
            sum += value * value
        }
        windowRms.append((sum / Float(window)).squareRoot())
        index += hop
        if index + window > samples.count { break }
    }
    let sorted = windowRms.sorted()
    let floorRms = sorted.isEmpty ? 0 : sorted[max(0, sorted.count / 5)]
    let peakRms = windowRms.max() ?? 0
    return EnvelopeAnalysis(
        windowRms: windowRms,
        windowSeconds: Double(window) / sampleRate,
        hopSeconds: Double(hop) / sampleRate,
        sampleRate: sampleRate,
        totalSamples: samples.count,
        floorRms: floorRms,
        peakRms: peakRms)
}

/// Deterministic burst detection.
///
/// - A window is active when rms >= threshold, threshold =
///   max(thrFloorMult * floorRms, thrScalePct/100 * peakRms).
/// - Active windows separated by a gap <= mergeMs belong to the same
///   occurrence; larger gaps split occurrences.
/// - A burst shorter than minBurstMs is dropped as an artifact.
func detectBursts(
    _ analysis: EnvelopeAnalysis,
    mergeMs: Double = 120,
    thrScalePct: Double = 8,
    thrFloorMult: Double = 4,
    minBurstMs: Double = 15
) -> [Burst] {
    let threshold = max(
        Float(thrFloorMult) * analysis.floorRms,
        Float(thrScalePct / 100) * analysis.peakRms)
    let mergeWindows = Int(mergeMs / 1000 / analysis.hopSeconds)
    let minBurstWindows = Int(ceil(minBurstMs / 1000 / analysis.hopSeconds))

    var rawRuns: [(start: Int, end: Int)] = []
    var runStart: Int?
    for (index, rms) in analysis.windowRms.enumerated() {
        if rms >= threshold {
            if runStart == nil { runStart = index }
        } else if let start = runStart {
            rawRuns.append((start, index - 1))
            runStart = nil
        }
    }
    if let start = runStart { rawRuns.append((start, analysis.windowRms.count - 1)) }
    guard !rawRuns.isEmpty else { return [] }

    // Merge runs separated by <= mergeMs of silence.
    var merged: [(start: Int, end: Int)] = [rawRuns[0]]
    for run in rawRuns.dropFirst() {
        let gap = run.start - merged[merged.count - 1].end - 1
        if gap <= mergeWindows {
            merged[merged.count - 1].end = run.end
        } else {
            merged.append(run)
        }
    }

    return merged.compactMap { run in
        guard run.end - run.start + 1 >= minBurstWindows else { return nil }
        let startSample = max(0, Int((Double(run.start) * analysis.hopSeconds) * analysis.sampleRate))
        let endSample = min(
            analysis.totalSamples,
            Int((Double(run.end) * analysis.hopSeconds + analysis.windowSeconds) * analysis.sampleRate))
        guard endSample > startSample else { return nil }
        return Burst(startSample: startSample, endSample: endSample, sampleRate: analysis.sampleRate)
    }
}

// MARK: - WAV writing

/// Writes canonical mono Int16 RIFF/WAVE directly (44-byte header + raw PCM).
/// Deterministic and lossless: no encoder, no converter. An earlier
/// AVAudioFile(forWriting:) implementation crashed inside the ExtAudioFile
/// Float32→Int16 write converter (CAAssertRtn/SIGTRAP on this toolchain),
/// so the container is emitted by hand instead.
func writeWavInt16Mono(_ samples: [Float], sampleRate: Double, to url: URL) throws {
    var data = Data()
    data.reserveCapacity(44 + samples.count * 2)

    func appendUInt32(_ value: UInt32) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
    }
    func appendUInt16(_ value: UInt16) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
    }
    func appendASCII(_ text: String) {
        data.append(contentsOf: Array(text.utf8))
    }

    let rate = UInt32(sampleRate.rounded())
    appendASCII("RIFF")
    appendUInt32(UInt32(36 + samples.count * 2))
    appendASCII("WAVE")
    appendASCII("fmt ")
    appendUInt32(16)
    appendUInt16(1) // PCM
    appendUInt16(1) // mono
    appendUInt32(rate)
    appendUInt32(rate * 2) // byteRate = sampleRate * blockAlign
    appendUInt16(2) // blockAlign
    appendUInt16(16) // bitsPerSample
    appendASCII("data")
    appendUInt32(UInt32(samples.count * 2))
    for sample in samples {
        let finite = sample.isFinite ? sample : 0
        let clamped = max(-1, min(1, finite))
        let value = Int16(clamped * 32767)
        appendUInt16(UInt16(bitPattern: value))
    }
    try data.write(to: url)
}

/// Linear fade-out over the final `fadeSamples` samples (review round 2,
/// Act On 3). Applied only when the trim window was clamped into a gap, so
/// the abrupt stop does not click.
func applyFadeOut(_ samples: inout [Float], fadeSamples: Int) {
    guard fadeSamples > 0, samples.count > 0 else { return }
    let fadeCount = min(fadeSamples, samples.count)
    let start = samples.count - fadeCount
    for offset in 0..<fadeCount {
        let gain = Float(fadeCount - offset) / Float(fadeCount)
        samples[start + offset] *= gain
    }
}

// MARK: - Subcommands

func requireArgs(_ arguments: [String], _ count: Int, _ usage: String) {
    guard arguments.count >= count else {
        fputs("usage: \(usage)\n", stderr)
        exit(2)
    }
}

func runCommand(_ arguments: [String]) throws {
    guard let command = arguments.first else {
        fputs("""
        usage:
          PhonicsAudioTrim stats <manifest> <audioDir>
          PhonicsAudioTrim bursts <manifest> <audioDir> [mergeMs thrScalePct thrFloorMult]
          PhonicsAudioTrim trim <manifest> <srcDir> <outDir> <provenanceTsv> [mergeMs thrScalePct thrFloorMult]
          PhonicsAudioTrim manifest <sourceManifest> <wavDir> <manifestOut>

        """, stderr)
        exit(2)
    }

    switch command {
    case "stats":
        requireArgs(arguments, 3, "PhonicsAudioTrim stats <manifest> <audioDir>")
        let rows = try loadManifest(arguments[1])
        let dir = URL(fileURLWithPath: arguments[2], isDirectory: true)
        print("file\tduration_s\tfloorRms\tpeakRms\twindows")
        for row in rows {
            let url = dir.appendingPathComponent(row.file)
            let (samples, rate) = try decodeMonoFloat32(url)
            let analysis = analyzeEnvelope(samples, sampleRate: rate)
            print(String(format: "%@\t%.3f\t%.5f\t%.5f\t%d",
                         row.file, Double(samples.count) / rate,
                         analysis.floorRms, analysis.peakRms, analysis.windowRms.count))
        }

    case "bursts":
        requireArgs(arguments, 3, "PhonicsAudioTrim bursts <manifest> <audioDir> [mergeMs thrScalePct thrFloorMult]")
        let rows = try loadManifest(arguments[1])
        let dir = URL(fileURLWithPath: arguments[2], isDirectory: true)
        let mergeMs = arguments.count > 3 ? Double(arguments[3]) ?? 120 : 120
        let thrScale = arguments.count > 4 ? Double(arguments[4]) ?? 8 : 8
        let thrFloor = arguments.count > 5 ? Double(arguments[5]) ?? 4 : 4
        print("file\tduration_s\tbursts\tburst_spans_s")
        for row in rows {
            let url = dir.appendingPathComponent(row.file)
            let (samples, rate) = try decodeMonoFloat32(url)
            let analysis = analyzeEnvelope(samples, sampleRate: rate)
            let bursts = detectBursts(analysis, mergeMs: mergeMs, thrScalePct: thrScale, thrFloorMult: thrFloor)
            let spans = bursts.map { String(format: "%.3f-%.3f", $0.startSeconds, $0.endSeconds) }.joined(separator: ",")
            print(String(format: "%@\t%.3f\t%d\t%@",
                         row.file, Double(samples.count) / rate, bursts.count, spans))
        }

    case "trim":
        requireArgs(arguments, 5, "PhonicsAudioTrim trim <manifest> <srcDir> <outDir> <provenanceTsv> [mergeMs thrScalePct thrFloorMult]")
        let rows = try loadManifest(arguments[1])
        let srcDir = URL(fileURLWithPath: arguments[2], isDirectory: true)
        let outDir = URL(fileURLWithPath: arguments[3], isDirectory: true)
        let provenanceURL = URL(fileURLWithPath: arguments[4])
        let mergeMs = arguments.count > 5 ? Double(arguments[5]) ?? 120 : 120
        let thrScale = arguments.count > 6 ? Double(arguments[6]) ?? 8 : 8
        let thrFloor = arguments.count > 7 ? Double(arguments[7]) ?? 4 : 4

        // Roll windows keep consonant onsets (pre-roll covers sub-threshold
        // fricative/stop onset energy) and release tails (post-roll) intact.
        let preRollMs = 50.0
        let postRollMs = 120.0
        // Review round 2 (Act On 3): ng.wav's post-roll (120 ms) reached
        // exactly the second "ŋ" onset (gap_to_b2 = 0.000 s), cutting into
        // the next occurrence. Clamp the kept window into the silent gap
        // before the next burst (never before the first burst's end) and
        // fade the final samples out to avoid a click at the clamp point.
        let nextOnsetGuardMs = 20.0
        let fadeOutMs = 10.0

        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        var provenance = "file\tgrapheme\tipa\tkeyword\tsource_page\tbytes\tsha256\tsource_sha256\tburst_count\ttrim_start_seconds\ttrim_end_seconds\n"

        for row in rows {
            if let reason = excludedSources[row.file] {
                print("skip \(row.file) (excluded: \(reason))")
                continue
            }
            let sourceURL = srcDir.appendingPathComponent(row.file)
            let sourceSha = try sha256File(sourceURL)
            guard sourceSha == row.sha256 else {
                throw PhonicsAudioError("\(row.file): source sha256 mismatch (expected \(row.sha256), got \(sourceSha))")
            }
            let (samples, rate) = try decodeMonoFloat32(sourceURL)
            let analysis = analyzeEnvelope(samples, sampleRate: rate)
            let bursts = detectBursts(analysis, mergeMs: mergeMs, thrScalePct: thrScale, thrFloorMult: thrFloor)
            let totalSamples = samples.count

            var keptStart = 0
            var keptEnd = totalSamples
            var burstCount = bursts.count
            var clamped = false
            if bursts.count >= 2 {
                // Keep the first complete audible occurrence only.
                let first = bursts[0]
                let preRoll = Int(preRollMs / 1000 * rate)
                let postRoll = Int(postRollMs / 1000 * rate)
                let guardSamples = Int(nextOnsetGuardMs / 1000 * rate)
                keptStart = max(0, first.startSample - preRoll)
                keptEnd = min(totalSamples, first.endSample + postRoll)
                let nextOnset = bursts[1].startSample
                if keptEnd > nextOnset - guardSamples {
                    // Clamp into the gap before the next occurrence; never
                    // cut into the first occurrence itself.
                    keptEnd = max(first.endSample, nextOnset - guardSamples)
                    clamped = true
                }
            } else if bursts.count == 1 {
                burstCount = 1
            } else {
                burstCount = 0
            }

            let outputName = URL(fileURLWithPath: row.file).deletingPathExtension().lastPathComponent + ".wav"
            let outputURL = outDir.appendingPathComponent(outputName)
            var kept = Array(samples[keptStart..<keptEnd])
            if clamped {
                applyFadeOut(&kept, fadeSamples: Int(fadeOutMs / 1000 * rate))
            }
            try writeWavInt16Mono(kept, sampleRate: rate, to: outputURL)
            let outputSha = try sha256File(outputURL)
            let outputBytes = try FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? Int ?? -1

            provenance += [
                outputName, row.grapheme, row.ipa, row.keyword, row.sourcePage,
                String(outputBytes), outputSha, sourceSha, String(burstCount),
                String(format: "%.4f", Double(keptStart) / rate),
                String(format: "%.4f", Double(keptEnd) / rate),
            ].joined(separator: "\t") + "\n"
            print("\(row.file) -> \(outputName) bursts=\(burstCount) kept=\(String(format: "%.3f-%.3f", Double(keptStart) / rate, Double(keptEnd) / rate))")
        }
        try provenance.write(to: provenanceURL, atomically: true, encoding: .utf8)
        print("provenance written: \(provenanceURL.path)")

    case "manifest":
        requireArgs(arguments, 4, "PhonicsAudioTrim manifest <sourceManifest> <wavDir> <manifestOut>")
        let rows = try loadManifest(arguments[1])
        let wavDir = URL(fileURLWithPath: arguments[2], isDirectory: true)
        let manifestURL = URL(fileURLWithPath: arguments[3])
        var out = "file\tgrapheme\tipa\tkeyword\tsource_page\tbytes\tsha256\n"
        var written = 0
        for row in rows {
            if excludedSources[row.file] != nil { continue }
            let outputName = URL(fileURLWithPath: row.file).deletingPathExtension().lastPathComponent + ".wav"
            let outputURL = wavDir.appendingPathComponent(outputName)
            let outputSha = try sha256File(outputURL)
            let outputBytes = try FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? Int ?? -1
            out += [
                outputName, row.grapheme, row.ipa, row.keyword, row.sourcePage,
                String(outputBytes), outputSha,
            ].joined(separator: "\t") + "\n"
            written += 1
        }
        try out.write(to: manifestURL, atomically: true, encoding: .utf8)
        print("manifest written: \(manifestURL.path) (\(written) rows)")

    default:
        fputs("unknown command: \(command)\n", stderr)
        exit(2)
    }
}

do {
    try runCommand(Array(CommandLine.arguments.dropFirst()))
} catch {
    fputs("error: \(error)\n", stderr)
    exit(1)
}
