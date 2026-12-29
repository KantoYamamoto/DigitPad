import SwiftUI

/// A handwriting surface for one character from a configurable writing system.
public struct HandwritingPad: View {
    @Binding private var value: Character?
    private let recognizer: HandwritingRecognizer
    private let showsGuides: Bool?
    private let showsControls: Bool?

    /// Changes to the recognizer's ID clear the ink and prediction.
    /// A custom recognizer can return `nil` until it has enough strokes.
    /// Set a prediction to `nil` to clear it. Use the card's eraser or change
    /// the view's identity to discard ink while the binding is already `nil`.
    public init(
        value: Binding<Character?>,
        recognizer: HandwritingRecognizer,
        showsGuides: Bool? = nil,
        showsControls: Bool? = nil
    ) {
        _value = value
        self.recognizer = recognizer
        self.showsGuides = showsGuides
        self.showsControls = showsControls
    }

    public var body: some View {
        PadSurface(
            value: $value, showsGuides: showsGuides, showsControls: showsControls,
            label: Text("Character", bundle: .module), symbol: "character",
            recognize: recognizer.recognize,
            adjust: { value, increment in
                let choices = recognizer.characters
                guard let value, let index = choices.firstIndex(of: value) else {
                    return increment ? choices.first : choices.last
                }
                return choices[increment ? min(index + 1, choices.count - 1) : max(index - 1, 0)]
            }
        )
        .id(recognizer.id)
        .observeChange(of: recognizer.id) { _ in value = nil }
    }
}

struct PadSurface<Value: Equatable>: View {
    @Binding var value: Value?
    let showsGuides: Bool?
    let showsControls: Bool?
    let label: Text
    let symbol: String
    let recognize: (PadDrawing<Value>) -> Value?
    let adjust: (Value?, Bool) -> Value?

    @Environment(\.digitPadStyle) private var style
    @Environment(\.digitPadLineWidth) private var lineWidth
    @Environment(\.isEnabled) private var isEnabled
    @State private var input = PadInput<Value>()
    @GestureState private var isDrawing = false

    var body: some View {
        VStack(spacing: 0) {
            surface
            if showsControls ?? (style == .card) {
                Divider().foregroundStyle(Color.primary).padding(.horizontal, 12)
                controls
            }
        }
        .modifier(CardAppearance(isActive: style == .card))
        .opacity(isEnabled ? 1 : 0.5)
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
                            path.addPath(Path(PadDrawing<Value>.path(for: input.currentStroke)), transform: scale)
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
            .accessibilityLabel(label)
            .accessibilityValue(value.map { Text(verbatim: String(describing: $0)) } ?? Text("Empty", bundle: .module))
            .accessibilityAdjustableAction { direction in
                guard isEnabled else { return }
                switch direction {
                case .increment: value = adjust(value, true)
                case .decrement: value = adjust(value, false)
                @unknown default: break
                }
            }
            .accessibilityAction(named: Text("Clear", bundle: .module)) { if isEnabled { clear() } }
    }

    private var controls: some View {
        HStack {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.secondary)
                .accessibilityHidden(true)
            Text(value.map { String(describing: $0) } ?? "–")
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
            .disabled(value == nil && input.drawing.path.isEmpty)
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
                input.finish(at: normalize(drag.location, side: side), value: $value, recognize: recognize)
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
