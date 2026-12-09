import SwiftUI
import AVFoundation
import AppKit
import UniformTypeIdentifiers

struct AlignedWord: Decodable {
    let text: String
    let start: Double
    let end: Double
}
struct Alignment: Decodable {
    let text: String
    let words: [AlignedWord]
}

@MainActor
final class PlaybackModel: ObservableObject {
    @Published var alignment: Alignment?
    @Published var error: String?
    @Published var currentTime = 0.0
    @Published var duration = 0.0
    @Published var isPlaying = false
    @Published var interval = 0.03 { didSet { scheduleTimer() } }
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var completed = false

    init(arguments: [String]) {
        if arguments.count == 3 { load(arguments: arguments) }
    }

    func chooseFiles() {
        let audioPanel = NSOpenPanel()
        audioPanel.allowedContentTypes = [.audio]
        audioPanel.message = "Choose the generated audio file"
        guard audioPanel.runModal() == .OK, let audioURL = audioPanel.url else { return }
        let alignmentPanel = NSOpenPanel()
        alignmentPanel.allowedContentTypes = [.json]
        alignmentPanel.directoryURL = audioURL.deletingLastPathComponent().deletingLastPathComponent()
        alignmentPanel.message = "Choose its source-word alignment JSON"
        guard alignmentPanel.runModal() == .OK, let alignmentURL = alignmentPanel.url else { return }
        load(arguments: ["QwenHighlight", audioURL.path, alignmentURL.path])
    }

    private func load(arguments: [String]) {
        player?.stop()
        timer?.invalidate()
        completed = false
        currentTime = 0
        isPlaying = false
        error = nil
        alignment = nil
        do {
            guard arguments.count == 3 else {
                throw validationError("Usage: QwenHighlight AUDIO_WAV ALIGNMENT_JSON")
            }
            let data = try Data(contentsOf: URL(fileURLWithPath: arguments[2]))
            let alignment = try JSONDecoder().decode(Alignment.self, from: data)
            let audio = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: arguments[1]))
            let displayTokens = alignment.text.split(whereSeparator: \.isWhitespace).map(String.init)
            guard !displayTokens.isEmpty, displayTokens == alignment.words.map(\.text) else {
                throw validationError("Alignment entries must exactly match the whitespace-separated display tokens.")
            }
            var lastStart = 0.0
            for word in alignment.words {
                guard word.start.isFinite, word.end.isFinite, word.start >= lastStart,
                      word.start >= 0, word.end >= word.start, word.end <= audio.duration + 0.02 else {
                    throw validationError("Invalid or out-of-range timestamp for \(word.text).")
                }
                lastStart = word.start
            }
            self.alignment = alignment
            player = audio
            duration = audio.duration
            audio.prepareToPlay()
            scheduleTimer()
        } catch {
            self.error = error.localizedDescription
        }
    }

    var highlightedIndex: Int? {
        guard let alignment, currentTime < duration else { return nil }
        return alignment.words.lastIndex { $0.start <= currentTime + 0.05 }
    }
    func togglePlayback() {
        guard let player else { return }
        if player.isPlaying {
            player.pause()
        } else {
            if completed || player.currentTime >= duration - 0.01 { player.currentTime = 0 }
            completed = false
            if !player.play() { error = "Audio playback could not start." }
        }
        refresh()
    }
    func seek(to time: Double) {
        completed = false
        player?.currentTime = min(max(0, time), duration)
        refresh()
    }
    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }
    private func refresh() {
        guard let player else { return }
        if isPlaying && !player.isPlaying && player.currentTime == 0 { completed = true }
        currentTime = completed ? duration : player.currentTime
        isPlaying = player.isPlaying
    }
    private func validationError(_ message: String) -> NSError {
        NSError(domain: "QwenHighlight", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}

struct WordFlow: Layout {
    var spacing = 7.0
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? 700).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = arrange(subviews, width: bounds.width).positions
        for (view, position) in zip(subviews, positions) {
            view.place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }
    private func arrange(_ views: Subviews, width: Double) -> (size: CGSize, positions: [CGPoint]) {
        var x = 0.0, y = 0.0, height = 0.0
        var positions: [CGPoint] = []
        for view in views {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += height + spacing; height = 0 }
            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            height = max(height, size.height)
        }
        return (CGSize(width: width, height: y + height), positions)
    }
}

struct PreviewView: View {
    @ObservedObject var model: PlaybackModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Qwen audio alignment preview").font(.title2.bold())
            Text("Independent prototype · 50 ms highlight lead · no automatic playback")
                .font(.caption).foregroundStyle(.secondary)
            Button("Open audio and alignment…", action: model.chooseFiles)
            if let error = model.error {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            }
            if let alignment = model.alignment {
                HStack {
                    Button(model.isPlaying ? "Pause" : "Play", action: model.togglePlayback)
                        .keyboardShortcut(.space, modifiers: [])
                    Picker("Update interval", selection: $model.interval) {
                        Text("30 ms").tag(0.03)
                        Text("250 ms").tag(0.25)
                    }.pickerStyle(.segmented).frame(width: 180)
                    Spacer()
                    Text(String(format: "%.2f / %.2f s", model.currentTime, model.duration))
                        .monospacedDigit().accessibilityIdentifier("playbackClock")
                }
                Slider(value: Binding(get: { model.currentTime }, set: model.seek), in: 0...max(model.duration, 0.001))
                    .accessibilityLabel("Audio position")
                Text("\(alignment.words.count) mapped display tokens · active token \(model.highlightedIndex.map { String($0 + 1) } ?? "none")")
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    WordFlow {
                        ForEach(Array(alignment.words.enumerated()), id: \.offset) { index, word in
                            Text(word.text)
                                .font(.system(size: 23))
                                .padding(.horizontal, 3).padding(.vertical, 4)
                                .foregroundStyle(model.highlightedIndex == index ? Color.black : Color.primary)
                                .background(model.highlightedIndex == index ? Color.yellow : Color.clear, in: RoundedRectangle(cornerRadius: 4))
                                .accessibilityIdentifier("token-\(index)")
                        }
                    }.padding(2)
                }
            }
        }.padding(24).frame(minWidth: 740, minHeight: 480)
    }
}

@main
struct QwenHighlightApp: App {
    @StateObject private var model = PlaybackModel(arguments: CommandLine.arguments)
    var body: some Scene {
        WindowGroup { PreviewView(model: model) }
    }
}
