import CoreGraphics

/// A single-character recognizer for a selectable alphabet or writing system.
public struct HandwritingRecognizer: Sendable, Identifiable {
    /// Use a different identifier for each configuration that needs a fresh pad.
    public let id: String

    /// Supported results in accessibility adjustment order, with duplicates removed.
    public let characters: [Character]

    private enum Engine: Sendable {
        case strokes(@Sendable ([[CGPoint]]) -> Character?)
        case image(@Sendable ([UInt8]) -> Character?)
    }

    private let engine: Engine

    /// Creates a recognizer called synchronously after each completed stroke.
    ///
    /// Each inner array is one stroke in drawing order. Points use the unit square
    /// with its origin at the top left. Return a listed character or `nil` to keep
    /// collecting ink without a prediction.
    public init(
        id: String,
        characters: [Character],
        recognize: @escaping @Sendable ([[CGPoint]]) -> Character?
    ) {
        self.init(id: id, characters: characters, engine: .strokes(recognize))
    }

    /// Runs an image classifier on the same centered 28×28 bitmap used for digits.
    package init(
        id: String,
        characters: [Character],
        classify: @escaping @Sendable ([UInt8]) -> Character?
    ) {
        self.init(id: id, characters: characters, engine: .image(classify))
    }

    private init(id: String, characters: [Character], engine: Engine) {
        self.id = id
        var seen = Set<Character>()
        self.characters = characters.filter { seen.insert($0).inserted }
        self.engine = engine
    }

    /// Returns a prediction for strokes in the unit square, or `nil` for invalid input.
    /// Taps and strokes shorter than 3.5% of the pad in both axes are ignored.
    public func recognize(_ strokes: [[CGPoint]]) -> Character? {
        guard strokes.allSatisfy(PadDrawing<Character>.isInBounds) else { return nil }
        let ink = strokes.filter(PadDrawing<Character>.isLongEnough)
        guard !ink.isEmpty else { return nil }
        return recognize(ink, path: nil)
    }

    /// Reuse the path already built for display when the pad supplies the drawing.
    func recognize(_ drawing: PadDrawing<Character>) -> Character? {
        recognize(drawing.strokes, path: drawing.path)
    }

    private func recognize(_ strokes: [[CGPoint]], path: CGPath?) -> Character? {
        let prediction: Character?
        switch engine {
        case .strokes(let recognize):
            prediction = recognize(strokes)
        case .image(let classify):
            let ink = path ?? Self.path(for: strokes)
            prediction = StrokeRasterizer.rasterize(ink).flatMap(classify)
        }
        guard let prediction, characters.contains(prediction) else { return nil }
        return prediction
    }

    private static func path(for strokes: [[CGPoint]]) -> CGPath {
        let path = CGMutablePath()
        for stroke in strokes { path.addLines(between: stroke) }
        return path
    }
}
