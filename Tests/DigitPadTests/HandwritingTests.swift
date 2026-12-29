import SwiftUI
import XCTest

@testable import DigitPad

final class HandwritingTests: XCTestCase {
    private let down = [CGPoint(x: 0.25, y: 0.1), CGPoint(x: 0.25, y: 0.9)]
    private let across = [CGPoint(x: 0.25, y: 0.9), CGPoint(x: 0.8, y: 0.9)]

    func testLatinTemplatesAllowMultipleExamplesAndIgnoreDegenerateInput() {
        let recognizer = HandwritingRecognizer(id: "latin", templates: [
            ("I", [down]), ("L", [down + across]), ("L", [down, across]), ("?", [[.zero]])
        ])
        XCTAssertEqual(recognizer.characters, ["I", "L"])
        XCTAssertEqual(recognizer.recognize([down]), "I")
        XCTAssertEqual(recognizer.recognize([down, across]), "L")
        XCTAssertEqual(recognizer.recognize([[.zero, CGPoint(x: 0, y: 0.4), CGPoint(x: 0.3, y: 0.4)]]), "L")
        XCTAssertNil(recognizer.recognize([]))
        XCTAssertNil(recognizer.recognize([[.zero, .zero]]))
        XCTAssertNil(recognizer.recognize([[.zero, CGPoint(x: -1, y: 0)]]))
    }

    func testCustomPredictorCannotReturnAnUnlistedCharacter() {
        let recognizer = HandwritingRecognizer(id: "greek", characters: ["Γ"]) { _ in "A" }
        XCTAssertNil(recognizer.recognize([down]))
    }

    @MainActor
    func testPendingStrokesSurviveUntilPredictionOrClear() async {
        let recognizer = HandwritingRecognizer(id: "two-strokes", characters: ["L"]) {
            $0.count == 2 ? "L" : nil
        }
        var input = PadInput<Character>()
        let result = Binding<Character?>.constant(nil)
        input.move(from: down[0], to: down[1])
        input.finish(at: down[1], value: result) { recognizer.recognize($0.strokes) }
        XCTAssertEqual(input.drawing.strokes, [down])
        XCTAssertNil(input.drawing.prediction)
        input.move(from: across[0], to: across[1])
        input.finish(at: across[1], value: .constant("L")) { recognizer.recognize($0.strokes) }
        XCTAssertEqual(input.drawing.prediction, "L")
        input.clear(value: result)
        XCTAssertTrue(input.drawing.strokes.isEmpty)
        input.move(from: down[0], to: down[1])
        input.finish(at: down[1], value: result) { recognizer.recognize($0.strokes) }
        input.clear(value: result)
        XCTAssertTrue(input.drawing.path.isEmpty)
    }
}
