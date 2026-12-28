import SwiftUI

/// Keeps the accepted ink separate from the gesture currently in progress.
struct DigitInput {
    private(set) var drawing = DigitDrawing()
    private(set) var currentStroke: [CGPoint] = []
    private var ignoresDrag = false

    mutating func move(from start: CGPoint, to point: CGPoint) {
        guard !ignoresDrag else { return }
        if currentStroke.isEmpty { currentStroke.append(start) }
        if point != currentStroke.last { currentStroke.append(point) }
    }

    mutating func finish(at point: CGPoint, value: Binding<Int?>) {
        defer { endDrag() }
        guard !currentStroke.isEmpty else { return }
        if point != currentStroke.last { currentStroke.append(point) }

        // A custom binding may reject or transform a prediction.
        var candidate = drawing
        guard let digit = candidate.append(currentStroke) else { return }
        value.wrappedValue = digit
        if value.wrappedValue == digit { drawing = candidate }
    }

    mutating func endDrag() {
        currentStroke = []
        ignoresDrag = false
    }

    mutating func valueChanged(to digit: Int?) {
        if !currentStroke.isEmpty || digit != drawing.prediction { reset() }
    }

    mutating func clear(value: Binding<Int?>) {
        value.wrappedValue = nil
        if value.wrappedValue == nil { reset() }
    }

    private mutating func reset() {
        // DragGesture keeps reporting the original startLocation until lift-off.
        if !currentStroke.isEmpty { ignoresDrag = true }
        currentStroke = []
        drawing = DigitDrawing()
    }
}
