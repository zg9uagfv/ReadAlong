import Foundation
#if os(macOS)
import FluidAudio
#endif

struct TimedTranscriptWord: Sendable { let text: String; let start: Double; let end: Double }
struct WhisperTranscription: Sendable { let text: String; let words: [TimedTranscriptWord] }

@MainActor
final class LocalWhisperConfiguration: ObservableObject {
    @Published var localWhisperEnabled: Bool { didSet { UserDefaults.standard.set(localWhisperEnabled, forKey: "localWhisperEnabled") } }
    init() { localWhisperEnabled = UserDefaults.standard.bool(forKey: "localWhisperEnabled") }
}

protocol LocalTranscriptionBackend { func transcribe(audioURL: URL) async throws -> WhisperTranscription }
enum LocalWhisperService { static let backend: any LocalTranscriptionBackend = CohereCoreMLTranscriptionBackend() }

#if os(macOS)
private actor CohereModelStore {
    static let shared = CohereModelStore()

    private static let bundledSubpath = "Models/cohere-transcribe-2.0-nano-coreml"
    private var cachedModels: CoherePipeline.LoadedModels?
    private var cachedModelDirectory: URL?

    func loadedModels() async throws -> CoherePipeline.LoadedModels {
        let modelDirectory = try resolveBundledModelDirectory()
        if let cachedModels, cachedModelDirectory == modelDirectory {
            return cachedModels
        }
        let fm = FileManager.default
        let missingFiles = ModelNames.CohereTranscribe.requiredModelsWithWordTimestamps.filter { name in
            !fm.fileExists(atPath: modelDirectory.appendingPathComponent(name).path)
        }
        guard missingFiles.isEmpty else {
            throw LocalTranscriptionError.missingBundledModel(missingFiles.sorted().joined(separator: ", "))
        }
        let models = try await CoherePipeline.loadModels(
            encoderDir: modelDirectory,
            decoderDir: modelDirectory,
            vocabDir: modelDirectory,
            model: .transcribe2Nano,
            wordTimestamps: true
        )
        cachedModels = models
        cachedModelDirectory = modelDirectory
        return models
    }

    private func resolveBundledModelDirectory() throws -> URL {
        if let overridePath = ProcessInfo.processInfo.environment["READALONG_COHERE_MODEL_DIR"],
           !overridePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: overridePath, isDirectory: true)
        }
        guard let resourceURL = Bundle.main.resourceURL else {
            throw LocalTranscriptionError.missingBundledModel(Self.bundledSubpath)
        }
        return resourceURL.appendingPathComponent(Self.bundledSubpath, isDirectory: true)
    }
}
#endif

private struct CohereCoreMLTranscriptionBackend: LocalTranscriptionBackend {
    func transcribe(audioURL: URL) async throws -> WhisperTranscription {
        #if os(macOS)
        let models = try await CohereModelStore.shared.loadedModels()
        let samples = try AudioConverter().resampleAudioFile(path: audioURL.path)
        let result = try await CoherePipeline().transcribeLong(
            audio: samples,
            models: models,
            language: .english,
            transcriptMode: .verbatim,
            chunking: .automatic
        )
        let words = (result.wordTimings ?? []).map {
            TimedTranscriptWord(text: $0.word, start: Double($0.startTime), end: Double($0.endTime))
        }
        return WhisperTranscription(text: result.text, words: words)
        #else
        throw LocalTranscriptionError.unavailable
        #endif
    }
}

private enum LocalTranscriptionError: LocalizedError {
    case unavailable
    case missingBundledModel(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return L10n.t("本地高精度转写仅适用于 macOS。", "Local high-accuracy transcription is only available on macOS.")
        case .missingBundledModel(let detail):
            return L10n.t("应用内置的本地转写模型不完整（缺少：\(detail)）。", "Bundled local transcription model is incomplete (missing: \(detail)).")
        }
    }
}
