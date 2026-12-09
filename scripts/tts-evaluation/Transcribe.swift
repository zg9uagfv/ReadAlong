import Foundation
let args = CommandLine.arguments
if args.count < 5 {
    fputs("usage: transcribe COHERE_COREML_BIN MODEL_DIR OUTPUT_DIR AUDIO_DIR...\n", stderr)
    exit(2)
}
let runner = URL(fileURLWithPath: args[1])
let modelDir = URL(fileURLWithPath: args[2], isDirectory: true)
let output = URL(fileURLWithPath: args[3], isDirectory: true)
let audioDirs = Array(args.dropFirst(4))
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

var expectedIdentifiers: [String] = []
for folder in audioDirs {
    let directory = URL(fileURLWithPath: folder, isDirectory: true)
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension.lowercased() == "wav" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
    for file in files {
        expectedIdentifiers.append(directory.lastPathComponent + "__" + file.deletingPathExtension().lastPathComponent)
    }
}

let process = Process()
process.executableURL = runner
process.arguments = [modelDir.path, output.path] + audioDirs
try process.run()

let timeout = max(1, Double(ProcessInfo.processInfo.environment["ASR_TIMEOUT_SECONDS"] ?? "600") ?? 600)
let watchdog = DispatchWorkItem {
    if process.isRunning {
        fputs("ASR timeout after \(Int(timeout))s\n", stderr)
        process.terminate()
    }
}
DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
process.waitUntilExit()
watchdog.cancel()
guard process.terminationStatus == 0 else { exit(process.terminationStatus) }

for identifier in expectedIdentifiers {
    let url = output.appendingPathComponent(identifier + ".json")
    let result = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
    guard result?["text"] is String else {
        fputs("ASR output missing text: \(url.path)\n", stderr)
        exit(3)
    }
    print("VERIFIED \(url.path)")
    fflush(stdout)
}
