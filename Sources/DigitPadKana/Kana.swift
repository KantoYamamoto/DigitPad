import DigitPad
import Foundation

public extension HandwritingRecognizer {
    /// Modern full-size hiragana, including voiced and semi-voiced characters.
    static let hiragana = kana(
        "hiragana",
        labels: "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんゔがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽ"
    )

    /// Modern full-size katakana, including voiced and semi-voiced characters and ー.
    static let katakana = kana(
        "katakana",
        labels: "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲンーヴガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポ"
    )
}

private func kana(_ name: String, labels: String) -> HandwritingRecognizer {
    let characters = Array(labels)
    guard let url = Bundle.module.url(forResource: name, withExtension: "bin"),
          let seeds = try? Data(contentsOf: url),
          seeds.count == 16 * 57 * ((characters.count + 9) / 10) else {
        preconditionFailure("Missing or invalid bundled weights for \(name)")
    }
    let classifier = NeoClassifier(labels: characters.count, seeds: Array(seeds))
    return HandwritingRecognizer(id: name, characters: characters, classify: { pixels in
        characters[classifier.predict(pixels)]
    })
}
