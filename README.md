# DigitPad

A SwiftUI control for entering one handwritten digit at a time. Draw with a finger, stylus, or mouse and read the prediction through a `Binding<Int?>`. Recognition runs on device with no external dependencies or model downloads.

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="Documentation/dark.png">
    <source media="(prefers-reduced-motion: reduce)" srcset="Documentation/light.png">
    <source media="(prefers-color-scheme: dark)" srcset="Documentation/demo-dark.gif">
    <img src="Documentation/demo-light.gif" width="300" alt="Writing a 4 in two strokes, tapping the eraser, then writing a 6. DigitPad shows its prediction below the ink.">
  </picture>
</p>

## Quick start

```swift
import DigitPad
import SwiftUI

struct ContentView: View {
    @State private var digit: Int?

    var body: some View {
        DigitPad(value: $digit)
            .tint(.indigo)
            .frame(maxWidth: 240)
    }
}
```

The binding starts at `nil`. After each stroke, DigitPad predicts a digit from 0 through 9 using all the strokes on the pad. A second stroke can change the prediction. Tap the eraser or set `digit = nil` to clear the ink and start over. Taps and very short marks are ignored.

For multi-digit entry, let the user confirm each digit before appending it. The [DigitEntry example](Examples/DigitEntry.swift) includes an Xcode preview and preserves leading zeros.

## Installation

Requires Swift 5.9 or later. Supports iOS and iPadOS 16+, Mac Catalyst 16+, macOS 13+, watchOS 9+, and visionOS 1+.

In Xcode, choose **Add Package Dependencies**, enter `https://github.com/KantoYamamoto/DigitPad.git`, and add **DigitPad** to your target. For a Swift package, add this dependency to `Package.swift` and include `"DigitPad"` in your target's dependencies.

```swift
.package(url: "https://github.com/KantoYamamoto/DigitPad.git", .upToNextMinor(from: "0.1.0"))
```

## Custom controls

Hide the center guides or the built-in result and eraser independently. The drawing area is square. The default controls add a row below it, so constrain the width and allow room for that row.

```swift
VStack {
    DigitPad(value: $digit, showsGuides: false, showsControls: false)
        .tint(.mint)
        .frame(width: 160)

    Text(digit.map(String.init) ?? "Draw a digit")
    Button("Clear") { digit = nil }
        .disabled(digit == nil)
}
```

Use `.disabled(true)` to prevent input. VoiceOver users can adjust the value and invoke the Clear action. Setting a different digit from your app clears the previous ink and displays the supplied value. The binding stores the number only.

## Recognition and testing

DigitPad fits the strokes into a 20-pixel box, centers the ink by mass on a 28×28 grayscale bitmap, and scores all ten digits. The classifier derives 570 weights from 57 ASCII characters using wrapping integer multiplication.

On the original MNIST test set, the internal classifier matched the NumPy predictions on all 10,000 images and classified 9,511 correctly. **The 95.11% score applies to MNIST images.** Accuracy on live handwriting depends on stroke shape and writing style. Even a scribble can yield a digit, so let users review the result.

Run `swift test` on macOS to exercise the complete stroke-to-digit pipeline with synthetic traces for 0–9, including a two-stroke 4, a small off-center 7, and accidental taps. The tests run offline. The [classifier project](https://github.com/KantoYamamoto/swift-neo-mnist) provides a separate MNIST verification script.

## Credits and license

DigitPad adapts the Swift implementation in [swift-neo-mnist](https://github.com/KantoYamamoto/swift-neo-mnist/tree/4047cf8733aadba47958c9f630b42ef1eab632c6). The algorithm and weight string come from [Miles Cranmer's NumPy classifier](https://x.com/MilesCranmer/status/2137236204248764563). [Yasuhiro Matsumoto's Go port](https://github.com/mattn/go-neo-mnist) inspired the precomputed lookup table.

DigitPad is available under the [MIT License](LICENSE).
