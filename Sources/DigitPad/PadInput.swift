import SwiftUI

/// Keeps the accepted ink separate from the gesture currently in progress.
struct PadInput<Value: Equatable> {
    private(set) var drawing = PadDrawing<Value>()
    private(set) var currentStroke: [CGPoint] = []
    private var ignoresDrag = false

    mutating func move(from start: CGPoint, to point: CGPoint) {
        guard !ignoresDrag else { return }
        if currentStroke.isEmpty { currentStroke.append(start) }
        if point != currentStroke.last { currentStroke.append(point) }
    }

    mutating func finish(
        at point: CGPoint,
        value: Binding<Value?>,
        recognize: (PadDrawing<Value>) -> Value?
    ) {
        defer { endDrag() }
        guard !currentStroke.isEmpty else { return }
        if point != currentStroke.last { currentStroke.append(point) }

        // A custom binding may reject or transform a prediction.
        var candidate = drawing
        guard candidate.append(currentStroke, recognize: recognize) else { return }
        value.wrappedValue = candidate.prediction
        if value.wrappedValue == candidate.prediction { drawing = candidate }
    }

    mutating func endDrag() {
        currentStroke = []
        ignoresDrag = false
    }

    mutating func valueChanged(to result: Value?) {
        if !currentStroke.isEmpty || result != drawing.prediction { reset() }
    }

    mutating func clear(value: Binding<Value?>) {
        value.wrappedValue = nil
        if value.wrappedValue == nil { reset() }
    }

    private mutating func reset() {
        // DragGesture keeps reporting the original startLocation until lift-off.
        if !currentStroke.isEmpty { ignoresDrag = true }
        currentStroke = []
        drawing = PadDrawing<Value>()
    }
}
