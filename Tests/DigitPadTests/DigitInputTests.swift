import SwiftUI
import XCTest

@testable import DigitPad

final class DigitInputTests: XCTestCase {
    private let top = CGPoint(x: 0.5, y: 0.1)
    private let bottom = CGPoint(x: 0.5, y: 0.9)
    private let middle = CGPoint(x: 0.5, y: 0.5)

    private final class Model {
        var digit: Int?
        var acceptsChanges = true

        var binding: Binding<Int?> {
            Binding(get: { self.digit }, set: { if self.acceptsChanges { self.digit = $0 } })
        }
    }

    func testExternalEditCancelsDragUntilLiftAndAllowsNextStroke() {
        for replacement: Int? in [nil, 3] {
            let model = Model()
            var input = DigitInput()
            input.move(from: top, to: middle)
            input.finish(at: bottom, value: model.binding)
            XCTAssertEqual(model.digit, 1)

            input.move(from: top, to: middle)
            model.digit = replacement
            input.valueChanged(to: replacement)
            input.move(from: top, to: bottom)
            input.finish(at: bottom, value: model.binding)
            XCTAssertEqual(model.digit, replacement)
            XCTAssertTrue(input.drawing.path.isEmpty)
            XCTAssertTrue(input.currentStroke.isEmpty)

            input.move(from: top, to: middle)
            input.finish(at: bottom, value: model.binding)
            XCTAssertEqual(model.digit, 1)
        }
    }

    func testResetOfPresetValueCancelsFirstStroke() {
        let model = Model()
        model.digit = 3
        var input = DigitInput()
        input.move(from: top, to: middle)
        model.digit = nil
        input.valueChanged(to: nil)
        input.move(from: top, to: bottom)
        input.finish(at: bottom, value: model.binding)
        XCTAssertNil(model.digit)
        XCTAssertTrue(input.drawing.path.isEmpty)
    }

    func testRejectedPredictionLeavesNoInk() {
        var input = DigitInput()
        input.move(from: top, to: middle)
        input.finish(at: bottom, value: .constant(nil))
        XCTAssertTrue(input.drawing.path.isEmpty)
        XCTAssertNil(input.drawing.prediction)
        XCTAssertTrue(input.currentStroke.isEmpty)
    }

    func testRejectedSecondStrokePreservesFirstStroke() {
        let model = Model()
        var input = DigitInput()
        input.move(from: top, to: bottom)
        input.finish(at: bottom, value: model.binding)
        let previous = input.drawing.path

        model.acceptsChanges = false
        let right = CGPoint(x: 0.95, y: 0.5)
        input.move(from: CGPoint(x: 0.05, y: 0.5), to: right)
        input.finish(at: right, value: model.binding)
        XCTAssertEqual(input.drawing.prediction, 1)
        XCTAssertEqual(input.drawing.path, previous)
    }

    func testRejectedClearPreservesAcceptedInk() {
        let model = Model()
        var input = DigitInput()
        input.move(from: top, to: middle)
        input.finish(at: bottom, value: model.binding)
        let previous = input.drawing.path
        model.acceptsChanges = false
        input.clear(value: model.binding)
        XCTAssertEqual(input.drawing.path, previous)
        XCTAssertEqual(model.digit, 1)
        model.acceptsChanges = true
        input.clear(value: model.binding)
        XCTAssertNil(model.digit)
        XCTAssertTrue(input.drawing.path.isEmpty)
    }

    func testCancelledGestureDoesNotJoinTheNextStroke() {
        var input = DigitInput()
        input.move(from: .zero, to: middle)
        input.endDrag()
        input.move(from: top, to: bottom)
        input.finish(at: bottom, value: .constant(1))
        XCTAssertEqual(input.drawing.path, DigitDrawing.path(for: [top, bottom]))
    }
}
