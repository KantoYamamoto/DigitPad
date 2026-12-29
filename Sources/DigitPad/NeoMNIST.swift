import Accelerate
import Foundation

/// A classifier for handwritten digits in 28×28 grayscale images.
///
/// The algorithm and weight string come from [Miles Cranmer's NumPy classifier](https://x.com/MilesCranmer/status/2137236204248764563).
/// The lookup table follows the approach in [Yasuhiro Matsumoto's Go port](https://github.com/mattn/go-neo-mnist).
/// Adapted from https://github.com/KantoYamamoto/swift-neo-mnist
enum NeoMNIST {
    // The 57 printable ASCII characters are base-95 digits (space = 0).
    // Store their value as one big-endian integer. Only the digit seed uses this format.
    static var packedSeed: [UInt8] {
        [
            0x0a, 0x82, 0xd3, 0xea, 0x3c, 0x30, 0x00, 0x47, 0x09, 0x29, 0x36, 0x90,
            0xa7, 0xe0, 0x04, 0x74, 0x0b, 0x29, 0xab, 0x38, 0x9d, 0x15, 0xc7, 0x7a,
            0x04, 0x53, 0x24, 0xc7, 0x41, 0xac, 0x6d, 0x18, 0x14, 0xfe, 0xb2, 0xcd,
            0x6e, 0xf4, 0x6c, 0xd5, 0x13, 0x32, 0x72, 0x49, 0x3f, 0x71, 0x5b,
        ]
    }

    static func unpackSeed() -> [UInt8] {
        var quotient = packedSeed
        var seed = [UInt8](repeating: 0, count: 57)
        // Each division by 95 recovers the last remaining character.
        // Keep the original width so leading spaces survive.
        for i in seed.indices.reversed() {
            var remainder = 0
            for j in quotient.indices {
                let value = remainder * 256 + Int(quotient[j])
                quotient[j] = UInt8(value / 95)
                remainder = value % 95
            }
            seed[i] = UInt8(remainder + 32)
        }
        return seed
    }

    private static let classifier = NeoClassifier(labels: 10, seeds: unpackSeed())

    static func predict(_ pixels: [UInt8]) -> Int {
        classifier.predict(pixels)
    }

    // Start once at first appearance. Prediction can still initialize the table
    // synchronously if used without a view.
    private static let warmup = Task.detached(priority: .userInitiated) { _ = classifier }

    static func prepare() {
        _ = warmup
    }
}

/// The same image features and byte-to-ten-weight decoder serve every alphabet.
package struct NeoClassifier: Sendable {
    private let labels: Int
    private let coefficients: [Double]

    // Seeds are ordered by refinement pass, then feature, then group of ten labels.
    // The digit model uses one pass and one group. Later passes correct the
    // approximation error of the earlier ones for the larger kana alphabets.
    package init(labels: Int, seeds: [UInt8]) {
        let groups = (labels + 9) / 10
        let stride = 57 * groups
        precondition(labels > 0 && !seeds.isEmpty && seeds.count.isMultiple(of: stride))
        self.labels = labels
        var weights = [Double](repeating: 0, count: 57 * labels)
        var scale = 1.0
        for pass in 0..<(seeds.count / stride) {
            for feature in 0..<57 {
                for group in 0..<groups {
                    let byte = seeds[pass * stride + feature * groups + group]
                    var power: Int64 = 1
                    for exponent in 1...20 {
                        power = power &* Int64(byte)
                        let label = 10 * group + exponent - 11
                        if exponent >= 11, label < labels {
                            weights[feature * labels + label] += scale * Double(power)
                        }
                    }
                }
            }
            scale *= 0.7
        }
        coefficients = Self.fold(weights: weights, labels: labels)
        _ = Self.spatial
    }

    // The first 57 values of the transposed irfftn slice share just ten
    // spatial frequencies. Split cos(phase + offset) into its sine and cosine
    // products so the spatial table is shared by all scripts.
    private static let spatial: [Double] = {
        var matrix = [Double](repeating: 0, count: 20 * 784)
        for frequency in 0..<10 {
            let fx = frequency / 3, fy = frequency % 3
            for pixel in 0..<784 {
                let x = pixel % 28, y = pixel / 28
                let phase = 2 * Double.pi * (Double(fx * x) / 54 + Double(fy * y) / 28)
                let scale = (x == 0 || x == 27) ? 1.0 : 2.0
                matrix[pixel * 20 + 2 * frequency] = scale * cos(phase)
                matrix[pixel * 20 + 2 * frequency + 1] = -scale * sin(phase)
            }
        }
        return matrix
    }()

    private static func fold(weights: [Double], labels: Int) -> [Double] {
        var result = [Double](repeating: 0, count: 20 * 6 * labels)
        for i in 0..<57 {
            let frequency = i / 6, component = i / 3 % 2, axis = i % 3
            for channel in 0..<6 {
                let offset = Double(axis * (channel / 2)) / 3 + Double(component * (channel % 2)) / 2
                let phase = 2 * Double.pi * offset
                let base = (channel * 20 + 2 * frequency) * labels
                for d in 0..<labels {
                    let weight = weights[i * labels + d]
                    result[base + d] += weight * cos(phase)
                    result[base + labels + d] += weight * sin(phase)
                }
            }
        }
        return result
    }

    // Match numpy.gradient with one-sided differences at the edges and central differences elsewhere.
    private static func derivative(_ values: [Double], _ i: Int, stride: Int) -> Double {
        let position = (i / stride) % 28
        if position == 0 { return values[i + stride] - values[i] }
        if position == 27 { return values[i] - values[i - stride] }
        return (values[i + stride] - values[i - stride]) / 2
    }

    /// Returns the label index with the lowest score, breaking ties in label order.
    package func predict(_ pixels: [UInt8]) -> Int {
        precondition(pixels.count == 784, "Expected 784 pixels for a 28×28 image")
        let values = pixels.map(Double.init)
        let dy = values.indices.map { Self.derivative(values, $0, stride: 28) }
        let dx = values.indices.map { Self.derivative(values, $0, stride: 1) }
        var products = [Double](repeating: 0, count: 784 * 6)
        for i in values.indices where values[i] != 0 {
            let value = values[i]
            products[i] = value * (dx[i] - dy[i])
            products[1 * 784 + i] = products[i]
            products[2 * 784 + i] = value * Self.derivative(dy, i, stride: 28)
            products[3 * 784 + i] = value * Self.derivative(dx, i, stride: 28)
            products[4 * 784 + i] = value * Self.derivative(dy, i, stride: 1)
            products[5 * 784 + i] = value * Self.derivative(dx, i, stride: 1)
        }

        // [6, 784] × [784, 20], then [1, 120] × [120, labels].
        var projected = [Double](repeating: 0, count: 120)
        var scores = [Double](repeating: 0, count: labels)
        vDSP_mmulD(products, 1, Self.spatial, 1, &projected, 1, 6, 20, 784)
        vDSP_mmulD(projected, 1, coefficients, 1, &scores, 1, 1, vDSP_Length(labels), 120)
        return scores.indices.min { scores[$0] < scores[$1] }!
    }
}
