import Foundation
struct RawWord: Decodable { let text: String; let start: Double; let end: Double }
struct Raw: Decodable { let text: String; let words: [RawWord] }
struct Word: Codable { let text: String; let start: Double; let end: Double }
struct Alignment: Codable { let text: String; let words: [Word] }
func normalize(_ text: String) -> String {
    String(text.lowercased().replacingOccurrences(of: "’", with: "'").unicodeScalars.filter {
        CharacterSet.alphanumerics.contains($0) || $0 == "'"
    })
}
let args = CommandLine.arguments
if args.count != 3 { fputs("usage: align-format RAW_JSON OUTPUT_JSON\n",stderr); exit(2) }
let raw = try JSONDecoder().decode(Raw.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let tokens = raw.text.split(whereSeparator: \.isWhitespace).map(String.init)
guard tokens.count == raw.words.count else { fputs("alignment token count mismatch\n",stderr); exit(3) }
var words: [Word] = []
var last = 0.0
for (text, word) in zip(tokens,raw.words) {
    guard normalize(text) == normalize(word.text), word.start.isFinite, word.end.isFinite,
          word.start >= last, word.end >= word.start else {
        fputs("invalid alignment token or timestamp\n",stderr); exit(4)
    }
    words.append(Word(text:text,start:word.start,end:word.end)); last = word.start
}
let encoder=JSONEncoder(); encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
try encoder.encode(Alignment(text:raw.text,words:words)).write(to:URL(fileURLWithPath:args[2]))
print("Mapped \(words.count)/\(tokens.count) source tokens. Zero durations: \(words.filter{$0.start == $0.end}.count). Structural validation only.")
