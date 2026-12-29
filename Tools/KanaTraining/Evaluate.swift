import DigitPad
import DigitPadKana
import Foundation

typealias Ink = [[CGPoint]]

struct Sample: Decodable {
    let label: String
    let strokes: Ink
}

struct References: Decodable {
    let handwriting: [Sample]
    let kanjivg: [String: Ink]
    let animcjk: [String: Ink]
}

struct Result {
    let label: String
    let prediction: Character?

    init(_ sample: Sample, using recognizer: HandwritingRecognizer) {
        label = sample.label
        prediction = recognizer.recognize(sample.strokes)
    }
}

func report(_ name: String, _ samples: [Result]) {
    var correct = 0
    var missing = 0
    for sample in samples {
        guard let prediction = sample.prediction else {
            missing += 1
            continue
        }
        if String(prediction) == sample.label { correct += 1 }
    }
    let labels = Set(samples.map(\.label)).count
    print("\(name)  \(correct)/\(samples.count) correct, \(missing) nil, \(labels) distinct labels")
}

let references = try JSONDecoder().decode(References.self, from: FileHandle.standardInput.readDataToEndOfFile())
// Count every capture in the hiragana export, including invalid or unrecognized input.
report("Handwritten Stroke LOD (hiragana)", references.handwriting.map { Result($0, using: .hiragana) })

let scripts: [(name: String, recognizer: HandwritingRecognizer, basic: String, voiced: String, other: String)] = [
    ("Hiragana", .hiragana, "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん",
     "がぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽゔ", ""),
    ("Katakana", .katakana, "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン",
     "ガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポヴ", "ー")
]

for (name, entries) in [("KanjiVG", references.kanjivg), ("AnimCJK", references.animcjk)] {
    for script in scripts {
        print("\n\(name) / \(script.name)")
        var samples = [Result]()
        let groups = [("Basic", script.basic), ("Voiced and semi-voiced", script.voiced), ("Long vowel", script.other)]
        for (group, letters) in groups {
            let subset = letters.compactMap { c in
                entries[String(c)].map { Result(Sample(label: String(c), strokes: $0), using: script.recognizer) }
            }
            if !subset.isEmpty { report(group, subset) }
            samples += subset
        }
        report("All available full-size references", samples)
    }
}
