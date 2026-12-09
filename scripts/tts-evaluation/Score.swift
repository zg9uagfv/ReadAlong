import Foundation
struct Sample: Decodable { let id: String; let text: String }
struct Edit: Codable { let kind: String; let expected: String?; let actual: String? }
struct Score: Codable { let sampleID: String; let sourceWordCount: Int; let recognizedWordCount: Int; let substitutions: Int; let deletions: Int; let insertions: Int; let wordErrorRate: Double; let edits: [Edit] }
func words(_ text: String) -> [String] {
    text.lowercased().replacingOccurrences(of: "’", with: "'")
        .components(separatedBy: .whitespacesAndNewlines)
        .map { String($0.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0 == "'" }) }
        .filter { !$0.isEmpty }
}
func score(_ sample: Sample, recognized: String) -> Score {
    let a = words(sample.text), b = words(recognized)
    let columns = b.count + 1
    var costs = [Int](repeating: 0, count: (a.count + 1) * columns)
    for i in 0...a.count { costs[i * columns] = i }
    for j in 0...b.count { costs[j] = j }
    if !a.isEmpty && !b.isEmpty {
        for i in 1...a.count {
            for j in 1...b.count {
                costs[i*columns+j] = min(costs[(i-1)*columns+j]+1, costs[i*columns+j-1]+1,
                    costs[(i-1)*columns+j-1] + (a[i-1] == b[j-1] ? 0 : 1))
            }
        }
    }
    var i=a.count, j=b.count
    var edits: [Edit] = []
    while i > 0 || j > 0 {
        if i > 0 && j > 0 && costs[i*columns+j] == costs[(i-1)*columns+j-1] + (a[i-1] == b[j-1] ? 0 : 1) {
            if a[i-1] != b[j-1] { edits.append(Edit(kind:"substitution", expected:a[i-1], actual:b[j-1])) }
            i -= 1; j -= 1
        } else if i > 0 && costs[i*columns+j] == costs[(i-1)*columns+j]+1 {
            edits.append(Edit(kind:"deletion", expected:a[i-1], actual:nil)); i -= 1
        } else {
            edits.append(Edit(kind:"insertion", expected:nil, actual:b[j-1])); j -= 1
        }
    }
    edits.reverse()
    return Score(sampleID:sample.id, sourceWordCount:a.count, recognizedWordCount:b.count,
        substitutions:edits.filter{$0.kind=="substitution"}.count,
        deletions:edits.filter{$0.kind=="deletion"}.count, insertions:edits.filter{$0.kind=="insertion"}.count,
        wordErrorRate:Double(edits.count)/Double(max(1,a.count)), edits:edits)
}
let args=CommandLine.arguments
if args.count != 5 { fputs("usage: score SAMPLES_JSON WHISPER_JSON SAMPLE_ID OUTPUT_JSON\n",stderr); exit(2) }
let samples=try JSONDecoder().decode([Sample].self,from:Data(contentsOf:URL(fileURLWithPath:args[1])))
guard let sample=samples.first(where:{$0.id==args[3]}) else { exit(3) }
let object=try JSONSerialization.jsonObject(with:Data(contentsOf:URL(fileURLWithPath:args[2]))) as? [String:Any]
guard let text=object?["text"] as? String else { exit(4) }
let result=score(sample,recognized:text)
let encoder=JSONEncoder(); encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
try encoder.encode(result).write(to:URL(fileURLWithPath:args[4]))
print("\(sample.id): ASR-proxy WER=\(result.wordErrorRate), S=\(result.substitutions), D=\(result.deletions), I=\(result.insertions)")
