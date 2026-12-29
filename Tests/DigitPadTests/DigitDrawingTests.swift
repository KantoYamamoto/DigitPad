import XCTest

@testable import DigitPad

final class DigitDrawingTests: XCTestCase {
    // Approximate pen traces on a 100 × 100 canvas. Each inner array is one pen-down gesture.
    private let digits: [[[(Int, Int)]]] = [
        [
            [
                (50, 15), (36, 19), (26, 36), (24, 60), (31, 79), (48, 86), (65, 80), (75, 62), (76, 39),
                (67, 22), (50, 15),
            ]
        ],
        [[(51, 15), (50, 85)]],
        [[(23, 32), (32, 19), (50, 15), (66, 20), (72, 32), (68, 45), (22, 84), (78, 84)]],
        [
            [
                (25, 22), (46, 15), (67, 20), (72, 32), (62, 44), (45, 49), (62, 51), (75, 63), (69, 78),
                (49, 86), (25, 79),
            ]
        ],
        [[(30, 15), (18, 59), (79, 59)], [(63, 16), (61, 86)]],
        [[(74, 16), (31, 16), (26, 47), (48, 42), (66, 47), (74, 61), (69, 78), (49, 86), (25, 78)]],
        [
            [
                (65, 14), (44, 25), (29, 44), (25, 66), (33, 81), (50, 86), (67, 78), (72, 61), (61, 49),
                (45, 46), (28, 55),
            ]
        ],
        [[(20, 16), (79, 16), (39, 85)]],
        [
            [
                (51, 48), (32, 37), (30, 24), (46, 15), (63, 18), (70, 30), (61, 42), (39, 54), (26, 66),
                (31, 80), (49, 86), (67, 80), (72, 67), (63, 57), (51, 48),
            ]
        ],
        [
            [
                (71, 41), (62, 22), (50, 16), (34, 22), (26, 37), (34, 50), (50, 53), (66, 46), (71, 27),
                (66, 59), (53, 85),
            ]
        ],
    ]

    func testHandwriting() {
        for (digit, strokes) in digits.enumerated() {
            for scale in [1.0, 0.5, 0.25] {
                for offset in scale == 1 ? [0.0] : [0.0, (1 - scale) / 2, 1 - scale] {
                    var drawing = PadDrawing<Int>()
                    for stroke in strokes {
                        let points = stroke.map { x, y in
                            CGPoint(x: offset + scale * Double(x) / 100, y: offset + scale * Double(y) / 100)
                        }
                        XCTAssertNotNil(drawing.drawDigit(points))
                    }
                    XCTAssertEqual(drawing.prediction, digit, "Input \(digit), scale \(scale), offset \(offset)")
                }
            }
        }
    }

    func testTapDoesNotProduceADigit() {
        var drawing = PadDrawing<Int>()
        XCTAssertNil(drawing.drawDigit([]))
        XCTAssertNil(drawing.drawDigit([.zero]))
        XCTAssertNil(drawing.drawDigit([.zero, .zero]))
        XCTAssertNil(drawing.drawDigit([.zero, CGPoint(x: 0.01, y: 0.02)]))
        XCTAssertNil(drawing.prediction)
        XCTAssertTrue(drawing.path.isEmpty)
    }

    func testTapPreservesPreviousInk() {
        var drawing = PadDrawing<Int>()
        let line = [CGPoint(x: 0.5, y: 0.1), CGPoint(x: 0.5, y: 0.9)]
        XCTAssertEqual(drawing.drawDigit(line), 1)
        XCTAssertNil(drawing.drawDigit([.zero, .zero]))
        XCTAssertEqual(drawing.prediction, 1)
        XCTAssertEqual(drawing.path, PadDrawing<Int>.path(for: line))
    }

    func testSmallOffCenterSeven() {
        var drawing = PadDrawing<Int>()
        let digit = drawing.drawDigit([
            CGPoint(x: 0.03, y: 0.7), CGPoint(x: 0.23, y: 0.7), CGPoint(x: 0.10, y: 0.94),
        ])
        XCTAssertEqual(digit, 7)
    }
}

private extension PadDrawing where Value == Int {
    mutating func drawDigit(_ points: [CGPoint]) -> Int? {
        append(points, recognize: Self.recognizeDigit) ? prediction : nil
    }
}
