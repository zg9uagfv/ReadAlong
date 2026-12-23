import AVFoundation
import CoreAudio
import CryptoKit
import Foundation

// PCM probe for Apple en-US synthesis mapping (review Act On 2 verification).
//
// Renders IPA-annotated utterances through AVSpeechSynthesizer (en-US default
// voice) and captures this process's own output audio with a CoreAudio
// process tap (macOS 14.2+): tap -> private aggregate device -> IOProc.
// The tap is muted (silent rendering: nothing reaches the speakers) but the
// tap still receives the process stream. For each phoneme reports frame
// count, peak amplitude, and SHA-256 (first 6 bytes) of the captured Int16
// PCM, so byte-identity and silence claims can be reproduced.
//
// Usage: synth-probe <phoneme> [<phoneme> ...]

final class Capture: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = Data()
    func reset() { lock.lock(); storage = Data(); lock.unlock() }
    var data: Data { lock.lock(); defer { lock.unlock() }; return storage }
    func append(interleavedFloat32 pointer: UnsafePointer<Float>, frameCount: Int, channels: Int) {
        guard channels > 0 else { return }
        var bytes = [UInt8]()
        bytes.reserveCapacity(frameCount * 2)
        for frame in 0..<frameCount {
            // Mono mixdown: average across interleaved channels.
            var sum: Float = 0
            for channel in 0..<channels {
                sum += pointer[frame * channels + channel]
            }
            let mono = sum / Float(channels)
            let clamped = max(-1, min(1, mono))
            let value = Int16(clamped * 32767)
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { bytes.append(contentsOf: $0) }
        }
        lock.lock(); storage.append(contentsOf: bytes); lock.unlock()
    }
}

final class OneShot: @unchecked Sendable {
    static let shared = OneShot()
    var continuation: CheckedContinuation<Void, Never>?
}

final class ProbeDelegate: NSObject, AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        OneShot.shared.continuation?.resume()
        OneShot.shared.continuation = nil
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        OneShot.shared.continuation?.resume()
        OneShot.shared.continuation = nil
    }
}

@main
struct SynthProbe {
    static func main() async {
        let arguments = CommandLine.arguments.dropFirst()
        guard !arguments.isEmpty else {
            fputs("usage: synth-probe <phoneme> [<phoneme> ...]\n", stderr)
            exit(2)
        }

        // 1. Tap this process's own output audio, muted (silent rendering).
        // Translate PID to the CoreAudio process object id; fall back to the
        // raw pid if translation is unavailable.
        var processObjectID = AudioObjectID(kAudioObjectUnknown)
        var pid = pid_t(getpid())
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var dataSize = UInt32(MemoryLayout<AudioObjectID>.size)
        _ = withUnsafePointer(to: &pid) { pidPointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address,
                UInt32(MemoryLayout<pid_t>.size), pidPointer,
                &dataSize, &processObjectID)
        }
        if processObjectID == kAudioObjectUnknown {
            processObjectID = AudioObjectID(getpid())
        }

        let tapDescription = CATapDescription(
            stereoMixdownOfProcesses: [processObjectID])
        tapDescription.uuid = UUID()
        tapDescription.muteBehavior = .muted
        tapDescription.isPrivate = true
        tapDescription.name = "synth-probe-self-tap"
        let tapUID = tapDescription.uuid.uuidString

        var tapID = AudioObjectID(kAudioObjectUnknown)
        var status = AudioHardwareCreateProcessTap(tapDescription, &tapID)
        guard status == noErr else {
            fputs("process tap creation failed: \(status)\n", stderr)
            exit(3)
        }
        defer { AudioHardwareDestroyProcessTap(tapID) }

        // 2. Private aggregate device wrapping the tap.
        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "synth-probe-aggregate",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: tapUID,
                kAudioSubTapDriftCompensationKey: true,
            ]],
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
        ]
        var aggregateID = AudioObjectID(kAudioObjectUnknown)
        status = AudioHardwareCreateAggregateDevice(
            aggregateDescription as CFDictionary, &aggregateID)
        guard status == noErr else {
            fputs("aggregate device creation failed: \(status)\n", stderr)
            exit(3)
        }
        defer { AudioHardwareDestroyAggregateDevice(aggregateID) }

        // 3. Read the aggregate with an IOProc.
        let capture = Capture()
        var procID: AudioDeviceIOProcID?
        status = AudioDeviceCreateIOProcIDWithBlock(
            &procID, aggregateID, DispatchQueue(label: "synth-probe-io")) {
                _, inputData, _, _, _ in
            let abl = inputData.pointee
            // A stereo-mixdown tap delivers interleaved Float32; read the first
            // buffer (both channels are the same mono mixdown).
            let buffer = abl.mBuffers
            guard let data = buffer.mData else { return }
            let channels = Int(buffer.mNumberChannels)
            let frameCount = Int(buffer.mDataByteSize) / (4 * max(channels, 1))
            data.withMemoryRebound(to: Float.self, capacity: frameCount * max(channels, 1)) {
                capture.append(interleavedFloat32: $0, frameCount: frameCount, channels: channels)
            }
        }
        guard status == noErr, let procID else {
            fputs("IOProc creation failed: \(status)\n", stderr)
            exit(3)
        }
        status = AudioDeviceStart(aggregateID, procID)
        guard status == noErr else {
            fputs("aggregate device start failed: \(status)\n", stderr)
            exit(3)
        }
        defer {
            AudioDeviceStop(aggregateID, procID)
            AudioDeviceDestroyIOProcID(aggregateID, procID)
        }

        // 4. Speak each phoneme and report.
        let delegate = ProbeDelegate()
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.delegate = delegate

        for phoneme in arguments {
            try? await Task.sleep(nanoseconds: 200_000_000)
            capture.reset()

            let ipaKey = NSAttributedString.Key(rawValue: AVSpeechSynthesisIPANotationAttribute)
            let attributed = NSAttributedString(
                string: phoneme,
                attributes: [ipaKey: phoneme.trimmingCharacters(in: CharacterSet(charactersIn: "/"))])
            let utterance = AVSpeechUtterance(attributedString: attributed)
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            utterance.rate = 0.45

            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                OneShot.shared.continuation = cont
                synthesizer.speak(utterance)
            }
            try? await Task.sleep(nanoseconds: 300_000_000)

            let pcm = capture.data
            let frames = pcm.count / 2
            var samples = [Int16](repeating: 0, count: frames)
            pcm.withUnsafeBytes { raw in
                raw.bindMemory(to: Int16.self).prefix(frames).enumerated().forEach {
                    samples[$0.offset] = $0.element
                }
            }
            // Trim leading/trailing silence so the hash reflects speech content
            // only, not capture-window timing jitter. Threshold: |sample| > 160
            // (about 0.005 full scale).
            let threshold: Int16 = 160
            var start = 0
            while start < frames && abs(samples[start]) <= threshold { start += 1 }
            var end = frames - 1
            while end > start && abs(samples[end]) <= threshold { end -= 1 }
            var peak: Float = 0
            var trimmed = Data()
            if start < frames {
                for i in start...end {
                    let amplitude = abs(Float(samples[i]) / 32768)
                    if amplitude > peak { peak = amplitude }
                }
                trimmed = pcm.subdata(in: start * 2 ..< (end + 1) * 2)
            }
            let digest = SHA256.hash(data: trimmed)
            let shortHash = digest.prefix(6).map { String(format: "%02x", $0) }.joined()
            // Anchor hash: fixed ±8000-frame window (≈±167 ms at 48 kHz) around
            // the loudest frame. Immune to threshold-trim boundary jitter, so
            // content-identical renderings hash identically across runs.
            var maxIndex = 0
            var maxAmplitude: Int16 = 0
            for i in 0..<frames {
                let amplitude = abs(samples[i])
                if amplitude > maxAmplitude {
                    maxAmplitude = amplitude
                    maxIndex = i
                }
            }
            let anchorStart = max(0, maxIndex - 8000)
            let anchorEnd = min(frames - 1, maxIndex + 8000)
            let anchor = pcm.subdata(in: anchorStart * 2 ..< (anchorEnd + 1) * 2)
            let anchorDigest = SHA256.hash(data: anchor)
            let anchorHash = anchorDigest.prefix(6).map { String(format: "%02x", $0) }.joined()
            let speechFrames = start < frames ? end - start + 1 : 0
            print("\(phoneme)\tspeech_frames=\(speechFrames)\tpeak=\(String(format: "%.3f", peak))\tpcm_sha=\(shortHash)\tanchor_sha=\(anchorHash)")
        }
    }
}
