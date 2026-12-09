import Foundation
import AVFoundation

struct Sample: Codable { let id: String; let text: String }
struct Chunk: Codable { let arrivedSeconds: Double; let samples: Int; let peak: Float }
struct Record: Codable {
    let sampleID: String
    let mode: String
    let temperature: Float
    let run: Int
    let loadSeconds: Double
    let firstPCMSeconds: Double?
    let firstAboveAmplitudeThresholdChunkSeconds: Double?
    let completionSeconds: Double
    let durationSeconds: Double
    let sampleRate: Int
    let streamSamples: Int
    let returnedSamples: Int
    let requestedMaxAudioTokens: Int
    let chunks: [Chunk]
    let audioFile: String
}
final class Capture {
    let start = ProcessInfo.processInfo.systemUptime
    var chunks: [Chunk] = []
    var firstVoice: Double?
    var samples = 0
}
let callback: qwen3_tts_stream_callback = { pcm, count, context in
    guard let pcm, count > 0, let context else { return 1 }
    let capture = Unmanaged<Capture>.fromOpaque(context).takeUnretainedValue()
    let time = ProcessInfo.processInfo.systemUptime - capture.start
    var peak: Float = 0
    for value in UnsafeBufferPointer(start: pcm, count: Int(count)) { peak = max(peak, abs(value)) }
    capture.chunks.append(Chunk(arrivedSeconds: time, samples: Int(count), peak: peak))
    capture.samples += Int(count)
    if peak > 0.01, capture.firstVoice == nil { capture.firstVoice = time }
    return 1
}
func writeWAV(_ audio: Qwen3TtsAudio, to url: URL) throws {
    guard let format = AVAudioFormat(standardFormatWithSampleRate: Double(audio.sample_rate), channels: 1),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(audio.n_samples)),
          let target = buffer.floatChannelData?[0], let source = audio.samples else {
        throw NSError(domain: "Probe", code: 2)
    }
    buffer.frameLength = AVAudioFrameCount(audio.n_samples)
    target.update(from: source, count: Int(audio.n_samples))
    let file = try AVAudioFile(forWriting: url, settings: format.settings)
    try file.write(from: buffer)
}
let args = CommandLine.arguments
if args.count < 5 {
    fputs("usage: probe MODEL_DIR SAMPLES_JSON OUTPUT_DIR REPEATS\n", stderr)
    exit(2)
}
let samples = try JSONDecoder().decode([Sample].self, from: Data(contentsOf: URL(fileURLWithPath: args[2])))
let output = URL(fileURLWithPath: args[3], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let repeats = Int(args[4]) ?? 1
let reference = args.count > 5 ? args[5] : nil
let referenceText = args.count > 6 ? try String(contentsOfFile: args[6], encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines) : nil
let loadStart = ProcessInfo.processInfo.systemUptime
let engine = args[1].withCString { qwen3_tts_create($0, 6) }
guard let engine else { fputs("model loading failed\n", stderr); exit(3) }
defer { qwen3_tts_destroy(engine) }
let load = ProcessInfo.processInfo.systemUptime - loadStart
var params = Qwen3TtsParams()
qwen3_tts_default_params(&params)
params.temperature = Float(ProcessInfo.processInfo.environment["TTS_TEMPERATURE"] ?? "0.9") ?? 0.9
params.n_threads = 6
params.language_id = 2050
var records: [Record] = []
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
for sample in samples {
    params.max_audio_tokens = Int32(min(8192, max(256, sample.text.split(whereSeparator: \.isWhitespace).count * 7 + 96)))
    for run in 0..<repeats {
        let capture = Capture()
        let result = sample.text.withCString {
            text in
            if let reference, let referenceText {
                return reference.withCString { path in
                    referenceText.withCString { transcript in
                        qwen3_tts_synthesize_in_context_streaming(engine, text, path, transcript, &params, callback, Unmanaged.passUnretained(capture).toOpaque())
                    }
                }
            }
            return qwen3_tts_synthesize_streaming(engine, text, &params, callback, Unmanaged.passUnretained(capture).toOpaque())
        }
        let elapsed = ProcessInfo.processInfo.systemUptime - capture.start
        guard let result else {
            fputs("synthesis failed for \(sample.id): \(String(cString: qwen3_tts_get_error(engine)))\n", stderr)
            exit(4)
        }
        defer { qwen3_tts_free_audio(result) }
        let audio = result.pointee
        guard audio.n_samples > 0, audio.sample_rate > 0 else { exit(5) }
        let name = "\(sample.id)-\(run).wav"
        try writeWAV(audio, to: output.appendingPathComponent(name))
        let record = Record(sampleID: sample.id, mode: reference == nil ? "plain" : "in_context", temperature: params.temperature, run: run, loadSeconds: load,
            firstPCMSeconds: capture.chunks.first?.arrivedSeconds, firstAboveAmplitudeThresholdChunkSeconds: capture.firstVoice,
            completionSeconds: elapsed, durationSeconds: Double(audio.n_samples)/Double(audio.sample_rate),
            sampleRate: Int(audio.sample_rate), streamSamples: capture.samples, returnedSamples: Int(audio.n_samples),
            requestedMaxAudioTokens: Int(params.max_audio_tokens), chunks: capture.chunks, audioFile: name)
        records.append(record)
        try encoder.encode(records).write(to: output.appendingPathComponent("measurements.json"), options: .atomic)
        print("DONE \(sample.id) run=\(run) firstPCM=\(capture.chunks.first?.arrivedSeconds ?? -1) total=\(elapsed) duration=\(record.durationSeconds)")
        fflush(stdout)
    }
}
