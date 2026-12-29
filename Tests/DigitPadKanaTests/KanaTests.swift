import DigitPad
import DigitPadKana
import SwiftUI
import XCTest

final class KanaTests: XCTestCase {
    func testLabelOrderMatchesTrainedModels() {
        let hiragana = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんゔがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽ"
        let katakana = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲンーヴガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポ"
        let pairs: [(HandwritingRecognizer, String)] = [(.hiragana, hiragana), (.katakana, katakana)]
        for (recognizer, expected) in pairs {
            XCTAssertEqual(recognizer.characters, Array(expected))
        }
    }
}

extension KanaTests {
    private func trace(_ strokes: [[(Int, Int)]]) -> [[CGPoint]] {
        strokes.map { $0.map { CGPoint(x: CGFloat($0.0) / 100, y: CGFloat($0.1) / 100) } }
    }

    func testScriptSelectionAndSimilarKatakanaShapes() {
        let peak = trace([[(10, 58), (35, 32), (44, 33), (66, 54), (90, 70)]])
        XCTAssertEqual(HandwritingRecognizer.hiragana.recognize(peak), "へ")
        XCTAssertEqual(HandwritingRecognizer.katakana.recognize(peak), "ヘ")
        let shi = trace([[(18, 15), (38, 28)], [(13, 37), (33, 50)], [(22, 83), (56, 66), (88, 32)]])
        let tsu = trace([[(13, 19), (26, 43)], [(38, 15), (48, 37)], [(85, 21), (69, 61), (36, 86)]])
        XCTAssertEqual(HandwritingRecognizer.katakana.recognize(shi), "シ")
        XCTAssertEqual(HandwritingRecognizer.katakana.recognize(tsu), "ツ")
    }

    func testReversingStrokeDirectionDoesNotChangeTheImagePrediction() {
        let ink = trace([[(25, 23), (70, 23)], [(48, 23), (48, 79)], [(13, 79), (85, 79)]])
        let reversed = ink.reversed().map { Array($0.reversed()) }
        XCTAssertEqual(HandwritingRecognizer.katakana.recognize(ink), "エ")
        XCTAssertEqual(HandwritingRecognizer.katakana.recognize(reversed), "エ")
    }

    func testHiraganaWithAndWithoutVoicing() {
        let ku = trace([[(70, 10), (47, 35), (28, 49), (49, 65), (71, 87)]])
        let dots = trace([[(73, 20), (81, 31)], [(83, 12), (92, 22)]])
        XCTAssertEqual(HandwritingRecognizer.hiragana.recognize(ku), "く")
        XCTAssertEqual(HandwritingRecognizer.hiragana.recognize(ku + dots), "ぐ")
    }

    func testMarksUpdateAnExistingPrediction() {
        let ha = trace([[(35, 34), (13, 78)], [(59, 32), (84, 76)]])
        let dots = trace([[(72, 14), (81, 23)], [(82, 8), (91, 17)]])
        let circle = trace([[(93, 16), (88, 25), (79, 23), (75, 16), (79, 8), (88, 8), (93, 16)]])
        let recognizer = HandwritingRecognizer.katakana
        XCTAssertEqual(recognizer.recognize(ha), "ハ")
        XCTAssertEqual(recognizer.recognize(ha + dots), "バ")
        XCTAssertEqual(recognizer.recognize(ha + circle), "パ")
    }

    @MainActor
    func testPublicPadWithKanaAndControls() async throws {
        let pad = HandwritingPad(value: .constant("あ"), recognizer: .hiragana)
            .digitPadStyle(.card)
            .frame(width: 180)
        var measured: CGSize?
        ImageRenderer(content: pad).render { size, _ in measured = size }
        XCTAssertGreaterThan(try XCTUnwrap(measured).height, 180)
    }
}
