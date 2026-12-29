# Image-based recognition for digits and kana

[DigitPad](../Sources/DigitPad/DigitPad.swift) and [HandwritingPad](../Sources/DigitPad/HandwritingPad.swift) use the same rasterizer and [NeoClassifier](../Sources/DigitPad/NeoMNIST.swift) for the built-in scripts. The digit model stores its 57 printable ASCII characters in 47 bytes. The optional [kana product](../Sources/DigitPadKana) provides separate learned seeds for 72 hiragana and 73 katakana.

## Digit seed storage

Printable ASCII covers 95 values from space through `~`. Starting with zero, replace the accumulator with `95 * accumulator + byte - 32` for each character. The 57 base-95 digits fit in a 375-bit integer, stored in 47 bytes in big-endian order. When the classifier initializes, it divides by 95 repeatedly and adds 32 to each remainder to restore the bytes in reverse order.

[The seed test](../Tests/DigitPadTests/NeoMNISTTests.swift) compares all 57 bytes with the original string. The 10-byte saving applies to the seed alone. The decoder also takes space in the executable.

## What is shared

1. Fit the ink into a 20-pixel box and center its mass in a 28×28 grayscale image. The built-in recognizers see the image only. They have no stroke templates or stroke-order features at runtime.
2. Multiply the image by its second derivatives and project the result onto the same 57 low-frequency values used by [Miles Cranmer's NumPy classifier](https://x.com/MilesCranmer/status/2137236204248764563).
3. Raise each seed byte to powers 11 through 20 using wrapping signed 64-bit arithmetic. Each byte yields ten weights.
4. Select the lowest score across all labels in the chosen alphabet.

As in [Yasuhiro Matsumoto's Go implementation](https://github.com/mattn/go-neo-mnist), linear operations can be combined ahead of time. Swift factors the inverse Fourier calculation into a shared spatial table and per-model coefficients, then uses Accelerate for the two matrix products. On the 10,000 MNIST test images the Swift implementation matched all original NumPy predictions, including the incorrect ones.

## What changes for kana

The original ten outputs cannot cover a full kana alphabet. Each kana model uses eight groups of ten outputs and discards the unused columns. It combines 16 passes of the same byte decoder, with each successive correction scaled by 0.7 relative to the last. The resulting model occupies 16 × 57 × 8 = 7,296 bytes per script. The passes are combined once when the recognizer initializes. All labels compete in a single classifier.

The kana training procedure is specific to this project. It fits a linear classifier and encodes its weights with the byte decoder. See [training instructions](../Tools/KanaTraining/README.md) to regenerate the seeds and verify Swift against NumPy. These models are experimental. Dots and small circles can cover nearly identical pixels, and the model can misread voicing marks.

## Evaluation

The following counts measure different tasks. Each example contributes one prediction after the final stroke or one complete image.

| Input | Hiragana | Katakana |
| --- | ---: | ---: |
| [Handwritten Stroke LOD](https://strokelod.watneru.com/export), real handwriting | 90/100 | No samples |
| [KanjiVG via kanakana-strokes](https://github.com/funclosure/kanakana-strokes/tree/5b2fa5a10c8b28c0d47f3f5ce49b0492bd534f49), basic stroke diagrams | 45/46 | 46/46 |
| [AnimCJK](https://github.com/parsimonhi/animCJK/blob/5bcfadee2ecdea8f87bea22fef6985017b116191/graphicsJaKana.txt), full-size stroke diagrams | 64/72 | 70/73 |
| Synthetic validation images | 2,774/2,880 | 2,802/2,920 |

- The Handwritten Stroke LOD public JSON-LD export (CC BY 4.0) used here covered 37 distinct hiragana. Strokes were ordered and scaled together to fit the unit square. All 100 samples were included. No handwriting from this export was used to fit or select weights. The public export may change. This small sample cannot establish accuracy for other writers, for live touch input, or for katakana.
- Stroke diagrams informed development. We sampled 51 points along each KanjiVG path and used AnimCJK medians starting at positive x and y coordinates, converted to top-left coordinates.
- The synthetic split shares underlying sketches and fonts with training. All 5,800 Swift validation predictions matched the packed NumPy model. This tests numerical agreement independently of the number of correct labels.
- The public recognition method and the view ignore taps and strokes smaller than 3.5% of the pad on both axes. A recognizable-looking prediction is possible even for a scribble. Let the user review the result before committing it.
