import Foundation
struct Sample: Codable { let id: String; let text: String }
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let text = try String(contentsOf: root.appendingPathComponent("long.txt"), encoding: .utf8)
let encoder = JSONEncoder()
try encoder.encode([Sample(id: "long_whole", text: text)]).write(to: root.appendingPathComponent("long-whole.json"))
let paragraphs = text.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
try encoder.encode(paragraphs.enumerated().map { Sample(id: "long_part_\($0.offset)", text: $0.element) }).write(to: root.appendingPathComponent("long-parts.json"))
