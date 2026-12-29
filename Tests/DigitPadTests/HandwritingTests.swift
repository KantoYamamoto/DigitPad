import SwiftUI
import XCTest

@testable import DigitPad

final class HandwritingTests: XCTestCase {
    private let down = [CGPoint(x: 0.25, y: 0.1), CGPoint(x: 0.25, y: 0.9)]
    private let across = [CGPoint(x: 0.25, y: 0.9), CGPoint(x: 0.8, y: 0.9)]

    func testCustomEngineReceivesAllStrokesInOrder() {
        let expected = [down, across]
        let recognizer = HandwritingRecognizer(id: "latin", characters: ["L", "I", "L"], recognize: {
            $0 == expected ? "L" : "I"
        })
        XCTAssertEqual(recognizer.characters, ["L", "I"])
        XCTAssertEqual(recognizer.recognize([down]), "I")
        XCTAssertEqual(recognizer.recognize(expected), "L")
        XCTAssertNil(recognizer.recognize([]))
        XCTAssertEqual(recognizer.recognize([down, [.zero]]), "I")
        let tap = [CGPoint.zero, CGPoint(x: 0.02, y: 0.01)]
        XCTAssertEqual(recognizer.recognize([down, tap, across]), "L")
        XCTAssertNil(recognizer.recognize([tap]))
        XCTAssertNil(recognizer.recognize([[.zero, .zero]]))
        XCTAssertNil(recognizer.recognize([[.zero, CGPoint(x: -1, y: 0)]]))
        XCTAssertNil(recognizer.recognize([[.zero, CGPoint(x: 0, y: CGFloat.nan)]]))
    }

    func testCustomPredictorCannotReturnAnUnlistedCharacter() {
        let recognizer = HandwritingRecognizer(id: "greek", characters: ["Γ"], recognize: { _ in "A" })
        XCTAssertNil(recognizer.recognize([down]))
    }

    func testImageClassifierReceivesTheDigitBitmapWithNoLineBetweenStrokes() throws {
        let strokes = [down, [CGPoint(x: 0.8, y: 0.1), CGPoint(x: 0.8, y: 0.9)]]
        var drawing = PadDrawing<Character>()
        for stroke in strokes {
            XCTAssertTrue(drawing.append(stroke, recognize: { _ in nil }))
        }
        let expected = try XCTUnwrap(StrokeRasterizer.rasterize(drawing.path))
        XCTAssertEqual(expected.count, 28 * 28)
        XCTAssertEqual(expected[14 * 28 + 14], 0)
        let recognizer = HandwritingRecognizer(id: "image", characters: ["Ⅱ"], classify: {
            $0 == expected ? "Ⅱ" : nil
        })
        XCTAssertEqual(recognizer.recognize(strokes), "Ⅱ")
        XCTAssertEqual(recognizer.recognize(drawing), "Ⅱ")
    }

    @MainActor
    func testPendingStrokesSurviveUntilPredictionOrClear() async {
        let recognizer = HandwritingRecognizer(id: "two-strokes", characters: ["L"], recognize: {
            $0.count == 2 ? "L" : nil
        })
        var input = PadInput<Character>()
        let result = Binding<Character?>.constant(nil)
        input.move(from: down[0], to: down[1])
        input.finish(at: down[1], value: result, recognize: recognizer.recognize)
        XCTAssertEqual(input.drawing.strokes, [down])
        XCTAssertNil(input.drawing.prediction)
        input.move(from: across[0], to: across[1])
        input.finish(at: across[1], value: .constant("L"), recognize: recognizer.recognize)
        XCTAssertEqual(input.drawing.prediction, "L")
        input.clear(value: result)
        XCTAssertTrue(input.drawing.strokes.isEmpty)
        input.move(from: down[0], to: down[1])
        input.finish(at: down[1], value: result, recognize: recognizer.recognize)
        input.clear(value: result)
        XCTAssertTrue(input.drawing.path.isEmpty)
    }
}
