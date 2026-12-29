import CoreGraphics

/// A single-character recognizer for a selectable alphabet or writing system.
public struct HandwritingRecognizer: Sendable, Identifiable {
    /// Use a different identifier for each configuration that needs a fresh pad.
    public let id: String

    /// Supported results in accessibility adjustment order.
    public let characters: [Character]

    private let predict: @Sendable ([[CGPoint]]) -> Character?

    /// Creates a recognizer called synchronously after each completed stroke.
    ///
    /// Each inner array is one stroke in drawing order. Points use the unit square
    /// with its origin at the top left. Return nil to keep collecting ink.
    public init(
        id: String,
        characters: [Character],
        recognize: @escaping @Sendable ([[CGPoint]]) -> Character?
    ) {
        self.id = id
        var seen = Set<Character>()
        self.characters = characters.filter { seen.insert($0).inserted }
        self.predict = recognize
    }

    /// Returns the current prediction for a complete set of strokes.
    public func recognize(_ strokes: [[CGPoint]]) -> Character? {
        guard !strokes.isEmpty, strokes.allSatisfy({ stroke in
            stroke.count >= 2 && stroke.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) }
        }), let result = predict(strokes), characters.contains(result) else { return nil }
        return result
    }
}
