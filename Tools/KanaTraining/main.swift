// Generate augmented training images using the app's actual stroke rasterizer.
import Foundation
import CoreGraphics

struct Generator: RandomNumberGenerator {
    var state: UInt64 = 72
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }

    mutating func jitter(_ amount: Double) -> Double {
        Double.random(in: -amount...amount, using: &self)
    }
}

typealias Strokes = [[CGPoint]]
let script = CommandLine.arguments[1]
let folder = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let contents = try String(contentsOfFile: "Tools/KanaTraining/\(script).txt", encoding: .utf8)
var labels = [String]()
var patterns = [String: [Strokes]]()
for line in contents.split(separator: "\n") {
    let fields = line.split(separator: " ")
    let letter = String(fields[0])
    let strokes = fields.dropFirst().map { field in
        let digits = field.compactMap(\.wholeNumberValue)
        precondition(digits.count == field.count && digits.count.isMultiple(of: 2))
        return stride(from: 0, to: digits.count, by: 2).map {
            CGPoint(x: digits[$0], y: digits[$0 + 1])
        }
    }
    if patterns[letter] == nil { labels.append(letter) }
    patterns[letter, default: []].append(strokes)
}

for mark in ["\u{3099}", "\u{309A}"] {
    for base in labels where !"ワヲ".contains(base) {
        let label = (base + mark).precomposedStringWithCanonicalMapping
        guard label.unicodeScalars.count == 1 else { continue }
        let accents: Strokes = mark == "\u{3099}" ? [
            [CGPoint(x: 7, y: 1), CGPoint(x: 8, y: 2)],
            [CGPoint(x: 8, y: 0), CGPoint(x: 9, y: 1)]
        ] : [(0...12).map { i in
            let angle = Double(i) * .pi / 6
            return CGPoint(x: 8 + cos(angle), y: 1 + sin(angle))
        }]
        labels.append(label)
        patterns[label] = patterns[base]!.map { $0 + accents }
    }
}

var rng = Generator()
func augment(_ strokes: Strokes, amount: Double) -> Strokes {
    let aspect = 1 + rng.jitter(0.19 * amount)
    let slant = rng.jitter(0.16 * amount)
    let tilt = rng.jitter(0.1 * amount)
    return strokes.map { stroke in
        let dx = rng.jitter(0.44 * amount)
        let dy = rng.jitter(0.44 * amount)
        return stroke.map { point in
            CGPoint(x: point.x * aspect + slant * point.y + dx + rng.jitter(0.28 * amount),
                    y: point.y + tilt * point.x + dy + rng.jitter(0.28 * amount))
        }
    }
}

var images = Data()
for i in 0..<240 {
    for letter in labels {
        let examples = patterns[letter]!
        var strokes = examples[i % examples.count]
        // A small circle and two short diagonal lines occupy almost the same
        // pixels after centering. Vary both placement and diameter independently.
        let mark = letter.decomposedStringWithCanonicalMapping.unicodeScalars.last!
        if i >= examples.count, mark == "\u{3099}" || mark == "\u{309A}" {
            let count = mark == "\u{3099}" ? 2 : 1
            let cx = 8.1 + rng.jitter(0.8)
            let cy = 1.1 + rng.jitter(0.85)
            let radius = 0.95 + rng.jitter(0.35)
            for j in (strokes.count - count)..<strokes.count {
                strokes[j] = strokes[j].map {
                    CGPoint(x: cx + ($0.x - 8) * radius, y: cy + ($0.y - 1) * radius)
                }
            }
        }
        let amount = i < examples.count ? 0 : 0.9 + rng.jitter(0.55)
        let path = CGMutablePath()
        for stroke in augment(strokes, amount: amount) { path.addLines(between: stroke) }
        images.append(contentsOf: StrokeRasterizer.rasterize(path)!)
    }
}
try images.write(to: folder.appendingPathComponent(script + ".bin"))
try labels.joined().write(to: folder.appendingPathComponent(script + ".txt"), atomically: true, encoding: .utf8)
