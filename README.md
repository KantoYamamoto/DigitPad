# DigitPad

SwiftUI controls for handwritten digits and [single characters](#hiragana-katakana-and-custom-writing-systems). Draw with a finger, stylus, or mouse and read the prediction through a `Binding<Int?>`. Recognition runs on device with no external dependencies or model downloads.

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="Documentation/dark.png">
    <source media="(prefers-reduced-motion: reduce)" srcset="Documentation/light.png">
    <source media="(prefers-color-scheme: dark)" srcset="Documentation/demo-dark.gif">
    <img src="Documentation/demo-light.gif" width="300" alt="Writing a 4 in two strokes, tapping the eraser, then writing a 6. DigitPad shows its prediction below the ink.">
  </picture>
  <br>
  <em>The optional <code>.card</code> style adds guides, a prediction, and an eraser.</em>
</p>

## Quick start

`DigitPad(value: $digit)` gives you a transparent square that draws only the ink. The example below adds a background, a result label, and a separate Clear button.

```swift
import DigitPad
import SwiftUI

struct ContentView: View {
    @State private var digit: Int?

    var body: some View {
        VStack {
            DigitPad(value: $digit)
                .tint(.indigo)
                .frame(maxWidth: 200)
                .background(.indigo.opacity(0.08))

            Text(digit.map(String.init) ?? "Draw a digit")
                .foregroundStyle(.purple)

            Button("Clear") { digit = nil }
                .disabled(digit == nil)
        }
    }
}
```

**To erase the drawing, set the bound value to `nil`.** Any button or action with access to that state can clear both the ink and the prediction. Changing the bound value during a stroke cancels that stroke. Assigning `nil` when the value is already `nil` produces no change, so it cannot cancel the first stroke in progress.

Each stroke updates the prediction using all the ink on the pad. Taps and very short marks are ignored. For multi-digit entry, let the user confirm each digit before appending it. The [DigitEntry example](Examples/DigitEntry.swift) includes an Xcode preview and preserves leading zeros.

## Hiragana, katakana, and custom writing systems

The character API is available in this source revision. The 0.2.2 release supports digits only. To try kana, add both the `DigitPad` and `DigitPadKana` products from the same checkout. Apps that use digits or their own alphabet can omit `DigitPadKana`.

```swift
import DigitPad
import DigitPadKana
import SwiftUI

struct KanaEntry: View {
    @State private var character: Character?
    @State private var useKatakana = false

    var body: some View {
        VStack {
            Toggle("Katakana", isOn: $useKatakana)
            HandwritingPad(
                value: $character,
                recognizer: useKatakana ? .katakana : .hiragana
            )
            .digitPadStyle(.card)
            .frame(maxWidth: 240)
        }
    }
}
```

Write a single full-size character. The two recognizers cover 46 basic kana each, plus voiced and semi-voiced forms, including ゔ and ヴ. Katakana also supports ー. Size normalization makes small kana such as っ indistinguishable from つ. Select the writing system explicitly.

The [character entry example](Examples/CharacterEntry.swift) switches scripts and asks for confirmation before appending a result. The prediction changes as strokes are added. Set the binding to `nil` to clear a prediction. Changing the recognizer ID also clears the ink and prediction.

Kana and digits use the same 28×28 image classifier with different weights. The two optional kana models add 14,592 bytes of seed data. No model download is needed. See [recognition and evaluation](Documentation/Handwriting.md) for the method, limitations and test results.

### Add another writing system

Supply a `HandwritingRecognizer` with your own character list and prediction closure. For example, this small recognizer distinguishes horizontal and vertical strokes in a two-symbol alphabet:

```swift
let marks = HandwritingRecognizer(id: "marks", characters: ["−", "|"]) { strokes in
    guard let stroke = strokes.first, let a = stroke.first, let b = stroke.last else { return nil }
    return abs(b.x - a.x) > abs(b.y - a.y) ? "−" : "|"
}
```

Pass `marks` to `HandwritingPad(value: $character, recognizer: marks)`. The closure runs synchronously after each stroke. It receives all strokes in drawing order, with coordinates in the unit square and the origin at the top left. Return a listed character or `nil` to keep collecting ink. The character list sets VoiceOver adjustment order. Use the card eraser or change the view's `.id` to discard pending ink while the value is already `nil`.

## Research

How much accuracy does a 57-byte seed retain as the alphabet grows? The [English report](Documentation/Research/NeoKana.md) and [Japanese report](Documentation/Research/NeoKana.ja.md) compare seed budgets, measured handwriting accuracy, app size, runtime memory and latency. Both include instructions for reproducing the experiments.

## Appearance

To get the built-in controls shown in the demo, use the card style. Set the ink and eraser color with `.tint` and the result text color with `.foregroundStyle`.

```swift
DigitPad(value: $digit)
    .digitPadStyle(.card)
    .tint(.indigo)
    .foregroundStyle(.purple)
    .digitPadLineWidth(8)
    .frame(maxWidth: 240)
```

The line width is in points and affects only the display. Omit it to scale the stroke with the pad. Both `.digitPadStyle` and `.digitPadLineWidth` can also be applied to a parent view.

| Style | Background and border | Center guides | Result and eraser |
| --- | --- | --- | --- |
| `.plain` (default) | None | Hidden | Hidden |
| `.card` | Rounded panel | Visible | Visible |

Use `showsGuides` and `showsControls` to override these defaults independently. For example, to keep the guides and supply your own button, use `DigitPad(value: $digit, showsGuides: true)`. To keep the rounded card and hide its bottom row, use `DigitPad(value: $digit, showsControls: false).digitPadStyle(.card)`.

Without controls, the pad is square and fits the shorter side of the available space. If you specify only a width or height, the pad uses it for both sides. When the parent asks for the ideal size (for example, with `.fixedSize()`), the drawing area is 200 × 200 points. Allow extra height for the controls in the card style or when using `showsControls: true`.

Use `.disabled(true)` to prevent input. VoiceOver users can adjust the value and invoke Clear. Assigning a different digit to the binding clears the previous ink. The binding stores the number only. If you supply a custom binding, make sure its getter reflects accepted writes immediately. DigitPad checks the resulting value before committing or clearing ink.

The drawing area keeps the same physical coordinates in right-to-left layouts. The controls follow the surrounding layout direction. The package includes English and Japanese accessibility labels.

## Installation

Requires Swift 5.9 or later. Supports iOS and iPadOS 16+, Mac Catalyst 16+, macOS 13+, watchOS 9+, and visionOS 1+.

In Xcode, choose **Add Package Dependencies**, enter `https://github.com/KantoYamamoto/DigitPad.git`, and add **DigitPad** to your target. For a Swift package, add this dependency to `Package.swift` and include `"DigitPad"` in your target's dependencies.

```swift
.package(url: "https://github.com/KantoYamamoto/DigitPad.git", .upToNextMinor(from: "0.2.2"))
```

## Digit recognition and testing

DigitPad fits the strokes into a 20-pixel box, centers the ink by mass on a 28×28 grayscale bitmap, and scores all ten digits. DigitPad stores the digit seed in 47 bytes. At initialization, it restores the original 57 ASCII characters and derives 570 weights using wrapping integer multiplication.

On the original MNIST test set, the internal classifier matched the NumPy predictions on all 10,000 images and classified 9,511 correctly. **The 95.11% score applies to MNIST images.** Accuracy on live handwriting depends on stroke shape and writing style. Even a scribble can yield a digit, so let users review the result.

Run `swift test` on macOS to exercise the complete stroke-to-digit pipeline with synthetic traces for 0–9, including a two-stroke 4, a small off-center 7, and accidental taps. The tests also cover interrupted gestures, rejected binding updates, layout sizing, transparency, guide and control visibility, and localization resources. They run offline. The [classifier project](https://github.com/KantoYamamoto/swift-neo-mnist) provides a separate MNIST verification script.

To check both [examples](Examples) against the local package's public API, run `swift build --package-path Examples` on macOS with Swift 6 or later.

## Credits and license

DigitPad adapts the Swift implementation in [swift-neo-mnist](https://github.com/KantoYamamoto/swift-neo-mnist/tree/4047cf8733aadba47958c9f630b42ef1eab632c6). The algorithm and weight string come from [Miles Cranmer's NumPy classifier](https://x.com/MilesCranmer/status/2137236204248764563). [Yasuhiro Matsumoto's Go port](https://github.com/mattn/go-neo-mnist) inspired the precomputed lookup table.

DigitPad is available under the [MIT License](LICENSE).
