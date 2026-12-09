import CoreML
import FluidAudio
import Foundation

struct WordTimingJSON: Codable {
    let word: String
    let start: Double
    let end: Double
}

struct TranscriptJSON: Codable {
    let text: String
    let model: String
    let language: String
    let transcriptMode: String
    let audioDurationSeconds: Double
    let encoderSeconds: Double
    let decoderSeconds: Double
    let alignmentSeconds: Double
    let totalSeconds: Double
    let rtfx: Double
    let cappedWindows: Int
    let words: [WordTimingJSON]
}

@main
struct CohereCoreMLTranscribe {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.count >= 3 else {
            fputs("usage: cohere-coreml-transcribe MODEL_DIR OUTPUT_DIR AUDIO_DIR...\n", stderr)
            exit(2)
        }

        let modelDir = URL(fileURLWithPath: args[0], isDirectory: true)
        let outputDir = URL(fileURLWithPath: args[1], isDirectory: true)
        let audioDirs = Array(args.dropFirst(2))

        let encoderDir = ProcessInfo.processInfo.environment["COHERE_ENCODER_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) } ?? modelDir
        let decoderDir = ProcessInfo.processInfo.environment["COHERE_DECODER_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) } ?? modelDir
        let vocabDir = ProcessInfo.processInfo.environment["COHERE_VOCAB_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) } ?? modelDir

        do {
            try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

            let loadStart = CFAbsoluteTimeGetCurrent()
            let models = try await CoherePipeline.loadModels(
                encoderDir: encoderDir,
                decoderDir: decoderDir,
                vocabDir: vocabDir,
                model: .transcribe2Nano,
                wordTimestamps: true
            )
            let loadSeconds = CFAbsoluteTimeGetCurrent() - loadStart
            print(String(format: "LOADED cohere-transcribe-2.0-nano-coreml in %.3fs (encoder=%@, decoder=%@, alignment=%@)",
                         loadSeconds,
                         CoherePipeline.describe(models.encoderComputeUnits),
                         CoherePipeline.describe(models.decoderComputeUnits),
                         models.alignment != nil ? "on" : "off"))
            fflush(stdout)

            let pipeline = CoherePipeline()
            let converter = AudioConverter()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

            for folder in audioDirs {
                let directory = URL(fileURLWithPath: folder, isDirectory: true)
                let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                    .filter { $0.pathExtension.lowercased() == "wav" }
                    .sorted { $0.lastPathComponent < $1.lastPathComponent }

                for file in files {
                    let identifier = directory.lastPathComponent + "__" + file.deletingPathExtension().lastPathComponent
                    let samples = try converter.resampleAudioFile(path: file.path)
                    let duration = Double(samples.count) / Double(CohereAsrConfig.sampleRate)
                    let result = try await pipeline.transcribeLong(
                        audio: samples,
                        models: models,
                        language: .english,
                        transcriptMode: .verbatim,
                        chunking: .automatic
                    )
                    let rtfx = duration / max(result.totalSeconds, 1e-9)
                    let words = (result.wordTimings ?? []).map {
                        WordTimingJSON(word: $0.word, start: Double($0.startTime), end: Double($0.endTime))
                    }
                    let payload = TranscriptJSON(
                        text: result.text,
                        model: "FluidInference/cohere-transcribe-2.0-nano-coreml",
                        language: "en",
                        transcriptMode: "verbatim",
                        audioDurationSeconds: duration,
                        encoderSeconds: result.encoderSeconds,
                        decoderSeconds: result.decoderSeconds,
                        alignmentSeconds: result.alignmentSeconds,
                        totalSeconds: result.totalSeconds,
                        rtfx: rtfx,
                        cappedWindows: result.cappedWindows,
                        words: words
                    )
                    let outURL = outputDir.appendingPathComponent(identifier + ".json")
                    try encoder.encode(payload).write(to: outURL, options: .atomic)
                    print(String(format: "SAVED %@ (dur=%.2fs, infer=%.3fs, rtfx=%.1fx, words=%d)",
                                 outURL.path, duration, result.totalSeconds, rtfx, words.count))
                    fflush(stdout)
                }
            }
        } catch {
            fputs("ERROR: \(error)\n", stderr)
            exit(1)
        }
    }
}
