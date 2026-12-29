import Foundation

/// Compare the Swift classifier to the NumPy predictions from training.
@main
struct Check {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        for name in ["hiragana", "katakana"] {
            func read(_ suffix: String) throws -> [UInt8] {
                Array(try Data(contentsOf: folder.appendingPathComponent(name + suffix)))
            }
            let labels = String(decoding: try read(".txt"), as: UTF8.self)
            let model = NeoClassifier(labels: labels.count, seeds: try read(".model"))
            let images = try read(".images")
            let expected = try read(".predictions")
            precondition(!expected.isEmpty && images.count == expected.count * 784)
            for (index, prediction) in expected.enumerated() {
                let start = index * 784
                let result = model.predict(Array(images[start..<(start + 784)]))
                precondition(result == Int(prediction), "Mismatch for \(name) image \(index)")
            }
            print("Swift matched all \(expected.count) NumPy predictions for \(name).")
        }
    }
}
