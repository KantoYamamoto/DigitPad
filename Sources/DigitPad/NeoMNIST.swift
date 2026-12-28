import Foundation

/// A classifier for handwritten digits in 28×28 grayscale images.
///
/// The algorithm and weight string come from [Miles Cranmer's NumPy classifier](https://x.com/MilesCranmer/status/2137236204248764563).
/// The lookup table follows the approach in [Yasuhiro Matsumoto's Go port](https://github.com/mattn/go-neo-mnist).
/// Adapted from https://github.com/KantoYamamoto/swift-neo-mnist
enum NeoMNIST {
    private static let seed = "+0GZe1hI-YUmra./_J&UyWxx=xq3f+2_e|#p&fw&0 &SsG-R.b%]Ho@9P"

    // Start once at first appearance. Prediction can still initialize the table
    // synchronously if used without a view.
    private static let warmup = Task.detached(priority: .userInitiated) { _ = table }

    static func prepare() {
        _ = warmup
    }

    // Flattened in the order [pixel][derivative axis (3)][gradient component (2)][digit (10)].
    private static let table: [Double] = {
        var result = [Double](repeating: 0, count: 784 * 6 * 10)
        for (i, byte) in seed.utf8.enumerated() {
            var power: Int64 = 1
            var weights = [Double]()
            for exponent in 1...20 {
                power = power &* Int64(byte)
                if exponent >= 11 { weights.append(Double(power)) }
            }

            // Map index i in the transposed slice back to the original
            // irfftn output coordinates for shape (3, 2, 28, 54).
            let fx = i / 18, fy = i / 6 % 3, component = i / 3 % 2, axis = i % 3
            for pixel in 0..<784 {
                let x = pixel % 28, y = pixel / 28
                let phase = Double(fx * x) / 54 + Double(fy * y) / 28
                let scale = (x == 0 || x == 27) ? 1.0 : 2.0
                for channel in 0..<6 {
                    let offset = Double(axis * (channel / 2)) / 3 + Double(component * (channel % 2)) / 2
                    let factor = scale * cos(2 * .pi * (phase + offset))
                    let base = (pixel * 6 + channel) * 10
                    for d in 0..<10 { result[base + d] += weights[d] * factor }
                }
            }
        }
        return result
    }()

    // Match numpy.gradient with one-sided differences at the edges and central differences elsewhere.
    private static func derivative(_ values: [Double], _ i: Int, stride: Int) -> Double {
        let position = (i / stride) % 28
        if position == 0 { return values[i + stride] - values[i] }
        if position == 27 { return values[i] - values[i - stride] }
        return (values[i + stride] - values[i - stride]) / 2
    }

    /// Predicts the digit in a 28×28 grayscale image.
    ///
    /// - Parameter pixels: A bright digit on a black background, in row-major order
    ///   starting at the top left. Values range from 0 (black) to 255 (white).
    /// - Precondition: `pixels` must contain exactly 784 values.
    /// - Returns: A digit from 0 to 9. The smallest digit wins a tie.
    static func predict(_ pixels: [UInt8]) -> Int {
        precondition(pixels.count == 784, "Expected 784 pixels for a 28×28 image")
        let values = pixels.map(Double.init)
        let dy = values.indices.map { derivative(values, $0, stride: 28) }
        let dx = values.indices.map { derivative(values, $0, stride: 1) }
        var scores = [Double](repeating: 0, count: 10)
        let coefficients = table
        for i in values.indices where values[i] != 0 {
            let delta = dx[i] - dy[i]
            let features = [
                delta, delta,
                derivative(dy, i, stride: 28), derivative(dx, i, stride: 28),
                derivative(dy, i, stride: 1), derivative(dx, i, stride: 1)
            ]
            for channel in 0..<6 {
                let value = values[i] * features[channel]
                let base = (i * 6 + channel) * 10
                for d in 0..<10 { scores[d] += value * coefficients[base + d] }
            }
        }
        return scores.indices.min { scores[$0] < scores[$1] }!
    }
}
