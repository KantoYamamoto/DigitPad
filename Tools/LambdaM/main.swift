import Foundation

func read(_ path: String) throws -> [UInt8] {
    Array(try Data(contentsOf: URL(fileURLWithPath: path)))
}

let images = try read("images.raw")
let labels = try read("labels.raw")
let reference = try String(contentsOfFile: "original.txt", encoding: .utf8).split(separator: "\n")
precondition(labels.count == 10_000 && labels.allSatisfy { $0 < 10 })
precondition(images.count == labels.count * 784 && reference.count == labels.count)

var both = 0
var digitPadOnly = 0
var lambdaOnly = 0
var neither = 0
for i in labels.indices {
    guard let prediction = UInt8(reference[i]), prediction < 10 else {
        fatalError("Invalid λM prediction at image \(i)")
    }
    let start = i * 784
    let digit = NeoMNIST.predict(Array(images[start..<(start + 784)]))
    switch (digit == Int(labels[i]), prediction == labels[i]) {
    case (true, true): both += 1
    case (true, false): digitPadOnly += 1
    case (false, true): lambdaOnly += 1
    case (false, false): neither += 1
    }
}
print("DigitPad \(both + digitPadOnly)/\(labels.count), λM \(both + lambdaOnly)/\(labels.count)")
print("Both \(both), DigitPad only \(digitPadOnly), λM only \(lambdaOnly), neither \(neither)")
guard lambdaOnly > digitPadOnly else {
    print("No improvement on this test set. Skipping seed compression.")
    exit(1)
}

// Exercise both ends of the range, including the full 309-bit case.
for byte in [UInt8(ascii: " "), UInt8(ascii: "~")] {
    let seed = [UInt8](repeating: byte, count: Seed.characters)
    precondition(Seed.unpack(Seed.pack(seed)) == seed)
}

let program = try read("printable.lm")
precondition(program.starts(with: "M ".utf8), "Expected a leading space after M")
let seed = Array(program.dropFirst())
let packed = Seed.pack(seed)
precondition(packed.count == 39)
try Data(packed).write(to: URL(fileURLWithPath: "seed.bin"))
let restored = Seed.unpack(try read("seed.bin"))
precondition(restored == seed, "Decoded seed differs from the original")
try Data([UInt8(ascii: "M")] + restored).write(to: URL(fileURLWithPath: "restored.lm"))
print("Restored all \(restored.count) seed characters from \(packed.count) bytes.")
