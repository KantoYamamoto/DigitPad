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
    @Environment(\.digitPadStyle) private var style
    @Environment(\.digitPadLineWidth) private var lineWidth
    @Environment(\.isEnabled) private var isEnabled
    @State private var input = DigitInput()
    @GestureState private var isDrawing = false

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
        VStack(spacing: 0) {
            surface
            if showsControls ?? (style == .card) {
                Divider().foregroundStyle(Color.primary).padding(.horizontal, 12)
                controls
            }
        }
        .modifier(CardAppearance(isActive: style == .card))
        .opacity(isEnabled ? 1 : 0.5)
        .onAppear { NeoMNIST.prepare() }
        .observeChange(of: value) { input.valueChanged(to: $0) }
        .observeChange(of: isDrawing) { active in
            if !active { input.endDrag() }
        }
    }

    private var surface: some View {
        Color.clear
            // Apply the ideal size inside the aspect ratio so either dimension can set the square.
            .frame(idealWidth: 200, idealHeight: 200)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height)
                    ZStack {
                        if showsGuides ?? (style == .card) {
                            Path { path in
                                path.move(to: CGPoint(x: side / 2, y: 0))
                                path.addLine(to: CGPoint(x: side / 2, y: side))
                                path.move(to: CGPoint(x: 0, y: side / 2))
                                path.addLine(to: CGPoint(x: side, y: side / 2))
                            }
                            .stroke(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                        }
                        Path { path in
                            let scale = CGAffineTransform(scaleX: side, y: side)
                            path.addPath(Path(input.drawing.path), transform: scale)
                            path.addPath(Path(DigitDrawing.path(for: input.currentStroke)), transform: scale)
                        }
                        .stroke(.tint, style: StrokeStyle(
                            lineWidth: lineWidth ?? side * 0.046, lineCap: .round, lineJoin: .round
                        ))
                    }
                    .contentShape(Rectangle())
                    .gesture(gesture(side: side))
                    // Ink follows physical coordinates even when the controls read right to left.
                    .environment(\.layoutDirection, .leftToRight)
                }
            }
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Digit", bundle: .module))
            .accessibilityValue(value.map { Text(verbatim: String($0)) } ?? Text("Empty", bundle: .module))
            .accessibilityAdjustableAction { direction in
                guard isEnabled else { return }
                let digit = value.map { min(max($0, 0), 9) }
                switch direction {
                case .increment: value = min((digit ?? -1) + 1, 9)
                case .decrement: value = max((digit ?? 10) - 1, 0)
                @unknown default: break
                }
            }
            .accessibilityAction(named: Text("Clear", bundle: .module)) { if isEnabled { clear() } }
    }

    private var controls: some View {
        HStack {
            Image(systemName: "number")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.secondary)
                .accessibilityHidden(true)
            Text(value.map(String.init) ?? "–")
                .font(.title2.weight(.semibold).monospacedDigit())
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Button(action: clear) {
                Label { Text("Clear", bundle: .module) } icon: { Image(systemName: "eraser") }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(value == nil)
        }
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .padding(.vertical, 2)
    }

    private func gesture(side: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDrawing) { _, active, _ in active = true }
            .onChanged { drag in
                guard isEnabled, side > 0 else { return }
                input.move(
                    from: normalize(drag.startLocation, side: side),
                    to: normalize(drag.location, side: side)
                )
            }
            .onEnded { drag in
                guard isEnabled, side > 0 else {
                    input.endDrag()
                    return
                }
                input.finish(at: normalize(drag.location, side: side), value: $value)
            }
    }

    private func normalize(_ point: CGPoint, side: CGFloat) -> CGPoint {
        CGPoint(x: min(max(point.x / side, 0), 1), y: min(max(point.y / side, 0), 1))
    }

    private func clear() {
        input.clear(value: $value)
    }
}

private struct CardAppearance: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            let outline = RoundedRectangle(cornerRadius: 18, style: .continuous)
            content
                .background(Color.primary.opacity(0.035))
                .clipShape(outline)
                .overlay(outline.strokeBorder(Color.primary.opacity(0.15)))
        } else {
            content
        }
    }
}

private extension View {
    @ViewBuilder
    func observeChange<T: Equatable>(of value: T, perform: @escaping (T) -> Void) -> some View {
        if #available(iOS 17, macOS 14, watchOS 10, visionOS 1, *) {
            onChange(of: value) { _, newValue in perform(newValue) }
        } else {
            onChange(of: value, perform: perform)
        }
    }
}
