import SwiftUI

/// The default appearance of a digit pad.
public enum DigitPadStyle: Equatable, Sendable {
    /// A transparent drawing surface with no guides, border, or controls.
    case plain

    /// A rounded panel with center guides, a prediction, and a Clear button.
    case card
}

private struct StyleKey: EnvironmentKey {
    static let defaultValue = DigitPadStyle.plain
}

private struct LineWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    var digitPadStyle: DigitPadStyle {
        get { self[StyleKey.self] }
        set { self[StyleKey.self] = newValue }
    }

    var digitPadLineWidth: CGFloat? {
        get { self[LineWidthKey.self] }
        set { self[LineWidthKey.self] = newValue }
    }
}

public extension View {
    /// Sets the appearance of digit pads in this view hierarchy.
    ///
    /// Use `.card` for a ready-made input control. The default is `.plain`.
    func digitPadStyle(_ style: DigitPadStyle) -> some View {
        environment(\.digitPadStyle, style)
    }

    /// Sets the visible ink width in points without changing recognition.
    ///
    /// Pass `nil` to scale the stroke with the drawing area. Nonpositive
    /// and nonfinite widths also use automatic sizing.
    func digitPadLineWidth(_ width: CGFloat?) -> some View {
        environment(\.digitPadLineWidth, width.flatMap { $0.isFinite && $0 > 0 ? $0 : nil })
    }
}
