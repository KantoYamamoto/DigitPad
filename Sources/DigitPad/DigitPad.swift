import SwiftUI

/// A square handwriting surface for one decimal digit.
///
/// The transparent drawing surface has an ideal size of 200 × 200 points.
/// It scales to fit the size proposed by its parent. Use `.tint(_:)` for the ink and
/// `.foregroundStyle(_:)` for the result in the optional controls.
///
///     @State private var digit: Int?
///
///     var body: some View {
///         DigitPad(value: $digit)
///             .tint(.indigo)
///             .frame(width: 240)
///     }
///
/// Each completed stroke updates the prediction using all the ink on the pad.
/// Set the binding to `nil` to clear the pad before entering another digit.
/// Use `.digitPadStyle(.card)` to include guides, a result, and an eraser.
public struct DigitPad: View {
    @Binding private var value: Int?
    private let showsGuides: Bool?
    private let showsControls: Bool?

    /// Creates a pad that writes its latest prediction to a binding.
    ///
    /// - Parameters:
    ///   - value: A digit from 0 through 9, or `nil` for an empty pad.
    ///   - showsGuides: Overrides the style's default visibility of the center lines.
    ///   - showsControls: Overrides the style's default visibility of the result and
    ///     Clear button. When hidden, provide your own way to reset the binding.
    public init(value: Binding<Int?>, showsGuides: Bool? = nil, showsControls: Bool? = nil) {
        _value = value
        self.showsGuides = showsGuides
        self.showsControls = showsControls
    }

    public var body: some View {
        PadSurface(
            value: $value, showsGuides: showsGuides, showsControls: showsControls,
            label: Text("Digit", bundle: .module), symbol: "number",
            recognize: PadDrawing.recognizeDigit,
            adjust: { digit, increment in
                let current = digit.map { min(max($0, 0), 9) }
                return increment ? min((current ?? -1) + 1, 9) : max((current ?? 10) - 1, 0)
            }
        )
        .onAppear { NeoMNIST.prepare() }
    }
}
