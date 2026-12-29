import CoreGraphics

public extension HandwritingRecognizer {
    /// Matches handwritten characters to examples in a top-left coordinate system.
    ///
    /// Each template contains one or more strokes. Use any consistent scale and
    /// repeat a character to support alternative ways of writing it. The first
    /// occurrence determines its position in the accessibility character list.
    init(id: String, templates: [(character: Character, strokes: [[CGPoint]])]) {
        var shapes = [(Character, StrokeShape)]()
        for (letter, strokes) in templates {
            guard let shape = StrokeShape(strokes) else { continue }
            shapes.append((letter, shape))
        }
        let references = shapes
        self.init(id: id, characters: references.map { $0.0 }) { strokes in
            guard let input = StrokeShape(strokes) else { return nil }
            var best = Float.infinity
            var result: Character?
            for (letter, shape) in references {
                let distance = input.distance(to: shape, limit: best)
                if distance < best {
                    result = letter
                    best = distance
                }
            }
            return result
        }
    }
}

/// Directional point clouds, centered and scaled without rotating the character.
private struct StrokeShape: Sendable {
    private struct Sample: Sendable {
        let position: SIMD2<Float>
        let direction: SIMD2<Float>

        func cost(to other: Sample) -> Float {
            let delta = position - other.position
            let angle = direction - other.direction
            return delta.x * delta.x + delta.y * delta.y
                + 0.012 * (angle.x * angle.x + angle.y * angle.y)
        }
    }

    private let samples: [Sample]
    private let ends: [SIMD4<Float>]

    init?(_ strokes: [[CGPoint]]) {
        var bounds = CGRect.null
        var lengths = [CGFloat]()
        for stroke in strokes {
            var length: CGFloat = 0
            for (a, b) in zip(stroke, stroke.dropFirst()) {
                bounds = bounds.union(CGRect(origin: a, size: .zero))
                length += hypot(b.x - a.x, b.y - a.y)
            }
            if let last = stroke.last { bounds = bounds.union(CGRect(origin: last, size: .zero)) }
            guard length.isFinite, length > 0 else { return nil }
            lengths.append(length)
        }

        let scale = max(bounds.width, bounds.height)
        let total = lengths.reduce(0, +)
        guard scale.isFinite, scale > 0, total.isFinite, total > 0 else { return nil }
        ends = strokes.compactMap { stroke in
            guard let a = stroke.first, let b = stroke.last else { return nil }
            return SIMD4(Float((a.x - bounds.midX) / scale), Float((a.y - bounds.midY) / scale),
                         Float((b.x - bounds.midX) / scale), Float((b.y - bounds.midY) / scale))
        }

        // Sample at uniform arc lengths, independent of drag event frequency.
        // Give short strokes at least two samples so accents remain visible.
        var points = [Sample]()
        for (stroke, length) in zip(strokes, lengths) {
            let count = max(2, Int((length / total * 36).rounded()))
            let step = length / CGFloat(count)
            var next = step / 2
            var remaining = count
            for (a, b) in zip(stroke, stroke.dropFirst()) {
                let dx = b.x - a.x, dy = b.y - a.y
                let segment = hypot(dx, dy)
                guard segment > 0 else { continue }
                while remaining > 0, next < segment {
                    let x = a.x + next * dx / segment
                    let y = a.y + next * dy / segment
                    let position = SIMD2(Float((x - bounds.midX) / scale), Float((y - bounds.midY) / scale))
                    let direction = SIMD2(Float(dx / segment), Float(dy / segment))
                    points.append(Sample(position: position, direction: direction))
                    remaining -= 1
                    next += step
                }
                next -= segment
            }
        }
        samples = points
    }

    func distance(to other: StrokeShape, limit: Float) -> Float {
        var score: Float = 0
        // Start and end positions distinguish similar shapes such as シ and ツ.
        if ends.count == other.ends.count {
            var penalty: Float = 0
            for (a, b) in zip(ends, other.ends) {
                let delta = a - b
                penalty += min(0.8, (delta * delta).sum())
            }
            score += 0.05 * penalty / Float(ends.count)
        } else {
            score += 0.022 * Float(abs(ends.count - other.ends.count))
        }
        // All remaining costs are nonnegative. Skip templates that cannot win.
        guard score < limit else { return .infinity }

        // Symmetric nearest-neighbor cost penalizes both missing and extra ink.
        var reverse = [Float](repeating: .infinity, count: other.samples.count)
        var forward: Float = 0
        for point in samples {
            var nearest = Float.infinity
            for (index, target) in other.samples.enumerated() {
                let cost = point.cost(to: target)
                nearest = min(nearest, cost)
                reverse[index] = min(reverse[index], cost)
            }
            forward += nearest
        }
        return score + forward / Float(samples.count) + reverse.reduce(0, +) / Float(reverse.count)
    }
}
