# DigitPad and λM on the MNIST test set

[日本語版](LambdaM.ja.md) · [Verification tools](../../Tools/LambdaM) · [Issue #4](https://github.com/KantoYamamoto/DigitPad/issues/4)

**λM classified 9,535 of 10,000 images correctly (95.35%), 24 more than DigitPad's 9,511 (95.11%).** This reproduces the [published result](https://github.com/Gabfuwak/lambda-m/tree/bb0a6a674c2f5fc9f206421bfd073004d4244909#mnist). λM got 320 images right that DigitPad missed, and missed 296 that DigitPad got right, a net gain of 0.24 percentage points.

| Correct predictions | Images |
| --- | ---: |
| Both classifiers | 9,215 |
| λM only | 320 |
| DigitPad only | 296 |
| Neither classifier | 169 |

The comparison includes feature extraction. Both classifiers read the same 28 × 28 grayscale pixels in test-set order, with only the IDX headers removed. We called [DigitPad 0.2.2's `NeoMNIST.predict`](https://github.com/KantoYamamoto/DigitPad/blob/1161d8ac5201e8807e7e01edfdd4d67c5963656c/Sources/DigitPad/NeoMNIST.swift) directly. The [λM C interpreter](https://github.com/Gabfuwak/lambda-m/blob/bb0a6a674c2f5fc9f206421bfd073004d4244909/lambda-m.c) ran [`printable.lm`](https://github.com/Gabfuwak/lambda-m/blob/bb0a6a674c2f5fc9f206421bfd073004d4244909/examples/printable.lm) in batch mode, computing 47 features from 13 gradient orientation histograms. This experiment measures accuracy on MNIST only. Live pen strokes and the SwiftUI drawing pipeline were outside its scope.

## Packing the λM seed

The 48-byte program starts with the instruction `M`. [The Swift prototype](../../Tools/LambdaM/Seed.swift) maps the next 47 printable ASCII characters to base-95 digits from 0 (space) to 94 (`~`). It stores the resulting integer in big-endian order. Supporting every possible seed requires `ceil(47 × log₂(95)) = 309` bits, or **39 bytes**. This counts only the learned seed and excludes feature extraction, decoding and inference code.

The first character after `M` is a space. This particular integer uses 302 bits, so the fixed-width encoding starts with a zero byte. The decoder always recovers 47 digits, including leading zeros. We read the 39 bytes back from disk, verified all 47 characters, restored the instruction and ran λM again. **All 10,000 predictions matched the original run.**

## Reproduce the comparison

From the repository root on macOS with Xcode installed, run

```sh
Tools/LambdaM/verify.sh
```

The script compiles the checkout's `NeoMNIST.swift` and downloads the two MNIST test archives and λM at commit `bb0a6a674c2f5fc9f206421bfd073004d4244909`. It verifies SHA-256 checksums before compiling the interpreter with `cc -std=c11 -Os -ffp-contract=off`. We used Apple Silicon, macOS 27.2.1, Xcode 27.2 and Swift 6.4.2.

The script writes to `.build/lambda-m/` and reuses verified downloads on subsequent runs. It creates `seed.bin` only if λM scores higher, then compares `original.txt` and `restored.txt` byte for byte. The [λM license](https://github.com/Gabfuwak/lambda-m/blob/bb0a6a674c2f5fc9f206421bfd073004d4244909/LICENSE) is saved alongside the reference files. The interpreter and both seed representations stay local. DigitPad's shipped classifier is unchanged.
