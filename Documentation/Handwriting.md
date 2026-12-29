# Single-character recognition

`DigitPad` and `HandwritingPad` share the gesture, drawing, binding and accessibility code. Digit recognition continues to use [Miles Cranmer's classifier](https://x.com/MilesCranmer/status/2137236204248764563). Its [Go port](https://github.com/mattn/go-neo-mnist#how-it-works) explains how 57 values generate ten scores. The weights encode a specific digit classifier. Changing the output labels cannot teach it additional writing systems.

## Stroke matching

The character recognizer uses original sketches. No third-party stroke data or model files are bundled. The optional `DigitPadKana` product contains the kana sketches and constructs voiced variants by adding strokes to the base character.

The design draws on [Gestures as Point Clouds](https://depts.washington.edu/acelab/proj/dollar/pdollar.html) and [Fast Directional Chamfer Matching](https://www.merl.com/publications/TR2010-045). It uses a different scoring rule from either paper.

1. Center the bounding box and scale its longer side to one unit. Preserve orientation and aspect ratio.
2. Sample approximately 36 points along the ink at equal distances, with at least two per stroke. Record the direction at each sample.
3. Find the nearest sample on the other shape using position and writing direction. Average these costs in both directions to account for missing and extra ink.
4. Penalize differences in stroke count or, when counts match, the ordered start and end positions. This helps distinguish pairs such as シ and ツ. Return the best matching character.

The sample count and weights in [StrokeShape.swift](../Sources/DigitPad/StrokeShape.swift) are heuristics for small alphabets. Work per stroke grows with the number of templates. For a large vocabulary, supply a custom recognizer.

## Evaluation limits

Run `swift test` on macOS for the offline checks. They cover the character inventory, synthetic strokes, voicing marks, script-specific results, alternative templates and a custom recognizer.

During development we also compared the recognizers against two sets of stroke diagrams. These examples informed tuning and measure compatibility with conventional stroke order. They cannot estimate accuracy across writers.

| Reference | Hiragana | Katakana |
| --- | ---: | ---: |
| [KanjiVG via kanakana-strokes](https://github.com/funclosure/kanakana-strokes/tree/5b2fa5a10c8b28c0d47f3f5ce49b0492bd534f49) | 46/46 | 46/46 |
| [AnimCJK kana medians](https://github.com/parsimonhi/animCJK/blob/5bcfadee2ecdea8f87bea22fef6985017b116191/graphicsJaKana.txt) | 71/72 | 73/73 |

We sampled 51 points along each KanjiVG stroke. For AnimCJK we used medians starting at positive x and y coordinates, converted to top-left coordinates. The matcher confused ね with れ in that set.

A separate [Handwritten Stroke LOD](https://strokelod.watneru.com/export) export (CC BY 4.0) contained 100 handwritten examples spanning 37 hiragana. The recognizer returned the expected character for 84 examples, counting a missing prediction as an error. This check used the complete strokes normalized to a unit square, with no tuning on the export. It did not exercise live touch input. That sample contained no katakana, and the public export may change.
