import CoreGraphics
import DigitPad
import Foundation

public extension HandwritingRecognizer {
    /// Modern full-size hiragana, including voiced and semi-voiced forms.
    static let hiragana = kana(id: "hiragana", patterns: hiraganaPatterns)

    /// Modern full-size katakana, including voiced and semi-voiced forms and ー.
    static let katakana = kana(id: "katakana", patterns: katakanaPatterns)
}

// Original sketches on a 10 × 10 grid. Each pair is x then y. Spaces lift the pen.
// For example, 3139 draws from (3, 1) down to (3, 9).
// Repeated labels allow both connected and separate strokes for the same letter.
private let hiraganaPatterns = """
あ 133373 414327384859 63553719081736245474858869
い 1226283937 628396
う 4162 143463847748
え 4162 236336185666687989
お 135372 313738271605345574858767 7283
か 146374776958 41433518 7285
き 1362 2474 31436577 26564879
く 7134054879
け 21241728 3483 6165766849
こ 226263 16275888
さ 1362 41647755 26375878
し 212729486987
す 1392 51565845343546565839
せ 1583 716665 2227285988
そ 216135048356465769
た 1373 41442819 5585 576888
ち 1372 4144365474867859
つ 14327384865828
て 138345465679
と 2245 824526173878
な 1372 414418 7384 65686756463748586787
に 21152826 4483 465788
ぬ 123758725434163827 614437180725447486887767586877
ね 2129 133315083663847787665768
の 525537281705234273858858
は 21151826 3483 61686755463748586787
ひ 1323121729486763718395
ふ 416252 445667584837 1517 7587
へ 1634457798
ほ 21151826 4382 4484 62686755463748586787
ま 1382 2474 51585745362738586787
み 226246280705257496 757749
む 1362 3136251426374647588876 7284
め 123758 6144371807254474868859
も 1373 1565 61432638597886
や 143372837665 223759 5153
ゆ 121625437486674624 51565839
よ 5483 51585746362738586787
ら 316252 23264474868858
り 212525 717638
る 226218354473858857364758
れ 2129 133315083663747887
ろ 226218354473858858
わ 2129 133315083663848758
を 1362 414318455557 834526284989
ん 612819354557597986
き 1362 2474 314365775546375878
さ 1362 4164775536375878
り 212428 717638
り 212425 61666849
ぬ 123647 51452718162453748667574859687798
ね 3139 1334151835436475876657496978
ね 3139 13332518355364786757687998
ま 1372 2474 51575846362738486888
る 2161351835537486785736495879
"""
private let katakanaPatterns = """
ア 138365 544729
イ 713415 4449
ウ 5153 1315 1383856849
エ 2373 5358 1888
オ 1383 626949 6518
カ 1483776858 51542719
キ 1372 2584 314559
ク 4124 4373644729
ケ 4115 3383 636539
コ 238278 1878
サ 1483 2226 717549
シ 1324 1526 1984
ス 23734618 5688
セ 158366 22273888
ソ 1235 827539
タ 4115 43835629 3556
チ 7123 1584 535639
ツ 1235 4254 827539
テ 2373 1484 545639
ト 3139 3476
ナ 1484 515638
ニ 2373 1888
ヌ 23734618 3588
ネ 4152 13733517 5659 6688
ノ 716539
ハ 3418 6488
ヒ 2683 22273888
フ 1383644729
ヘ 1634457798
ホ 1383 515939 3517 7587
マ 138357 3568
ミ 2263 3566 2789
ム 51461887 6589
メ 71642718 3488
モ 2373 1585 33374888
ヤ 158366 213459
ユ 237368 1888
ヨ 237378 3575 1878
ラ 2373 14846739
リ 2226 717539
ル 333618 52588784
レ 222986
ロ 1318 138388 1888
ワ 1315 13837549
ヲ 13837549 2474
ン 1324 1984
ー 1585
セ 158366 31384888
ヒ 8335 22273888
ヒ 2573 21273888
ヲ 1383 2474 846539
"""

private func kana(id: String, patterns: String) -> HandwritingRecognizer {
    var templates: [(Character, [[CGPoint]])] = []
    for line in patterns.split(separator: "\n") {
        let fields = line.split(separator: " ")
        let letter = Character(String(fields[0]))
        let strokes = fields.dropFirst().map { field in
            let digits = field.compactMap(\.wholeNumberValue)
            precondition(digits.count.isMultiple(of: 2))
            return stride(from: 0, to: digits.count, by: 2).map {
                CGPoint(x: digits[$0], y: digits[$0 + 1])
            }
        }
        templates.append((letter, strokes))
        // Skip archaic voiced forms. Compose only precomposed single-scalar kana.
        guard !"ワヲ".contains(letter) else { continue }
        for mark in ["\u{3099}", "\u{309A}"] {
            let combined = (String(letter) + mark).precomposedStringWithCanonicalMapping
            guard combined.unicodeScalars.count == 1 else { continue }
            let voiced = Character(combined)
            let accents: [[CGPoint]] = mark == "\u{3099}" ? [
                [CGPoint(x: 7, y: 1), CGPoint(x: 8, y: 2)],
                [CGPoint(x: 8, y: 0), CGPoint(x: 9, y: 1)]
            ] : [(0...8).map { i in
                let angle = Double(i) * .pi / 4
                return CGPoint(x: 8 + cos(angle), y: 1 + sin(angle))
            }]
            templates.append((voiced, strokes + accents))
        }
    }
    return HandwritingRecognizer(id: id, templates: templates)
}
