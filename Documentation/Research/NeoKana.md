# How much information does a kana recognizer need?

[日本語版](NeoKana.ja.md) · [SwiftUI usage](../../README.md#hiragana-katakana-and-custom-writing-systems) · [Training tools](../../Tools/KanaTraining)

**The 57 image features transfer well to kana. The original 57-byte seed budget is much harder to retain.** Our 57-byte experiment recognized 15 of 100 handwritten hiragana. At 456 bytes it recognized 61. The 72-label model in this PR uses 7,296 seed bytes and recognized 90. These experiments measure particular encoders and training runs. They do not establish a minimum storage requirement.

The optional product uses the power-based decoder throughout. A separate experiment storing each weight directly as an 8-bit integer also deserves attention. On the 72-label task it used 4,104 bytes and recognized 87 of the same 100 samples. Three examples are too small a margin to recommend a decoder on accuracy alone.

## What 57 bytes buy

[Miles Cranmer's NumPy program](https://x.com/MilesCranmer/status/2137236204248764563), as [reproduced by Yasuhiro Matsumoto](https://github.com/mattn/go-neo-mnist), is 154 ASCII bytes with two line feeds and no trailing newline. The seed occupies 57 bytes. The other 97 encode the operations and syntax. Python, NumPy and the input are separate.

Each byte belongs to a **feature**, not a class. For ten digits, feature `j` supplies weights `wrap64(seed[j] ^ (11 + c))` for classes `c = 0…9`, where `^` denotes exponentiation and wrap64 interprets the low 64 bits as signed. Dividing 57 by 10 gives a ratio for that particular model. Multiplying 5.7 by a new alphabet size cannot predict how many bytes it needs.

With one seed per feature, exponents 11…56 produce 46 scores and 11…102 produce 92. The information budget is still at most 456 bits for 57 unrestricted bytes, less for printable ASCII. There are at most 256 choices for an entire vector of weights. Every even base raised to the 64th or higher power gives zero after wrapping. More output columns do not give the optimizer independent control over those columns.

### From a stroke to a score

1. Rasterize and center the ink on a 28 × 28 grayscale image. Apply two numerical gradients, multiply by the input, and take low-frequency terms of the inverse real Fourier transform. The original slice retains 57 features.
2. For group `g`, use the local output index `c` and combine seed passes. The shipped weight is `W[j,g,c] = Σᵣ 0.7ʳ × wrap64(seed[r,j,g] ^ (11+c))`.
3. Take the dot product of each label's weights with the features. Choose the global minimum once, ignoring unused output slots. DigitPad factors the Fourier calculation into shared spatial terms and per-model coefficients. See [NeoMNIST.swift](../../Sources/DigitPad/NeoMNIST.swift).

The digits retain their original seed, one group and one pass. Each kana model uses eight groups of ten and 16 passes. Later passes approximate the error left by earlier ones. Their coefficients are combined at initialization. [The training code](../../Tools/KanaTraining/train.py) fits a regularized linear model, then searches byte values to approximate its class scores. This is our training method. We did not recover Cranmer's training procedure. Sketches supply training images only. No runtime stroke matching or fallback classifier is involved.

## Capacity experiment

We varied the seed budget for **four separately trained tasks**. The 46-class tasks know the script in advance. The mixed model must choose among 92 labels with no script hint, including near-identical pairs such as へ and ヘ. Its byte count covers the entire alphabet. Keeping two script-specific models costs twice the per-script figure.

- Digits use the standard 60,000 training and 10,000 test images of [MNIST](https://github.com/cvdfoundation/mnist) by LeCun, Cortes and Burges, [CC BY-SA 3.0](https://github.com/mattn/go-neo-mnist#data).
- For each kana label, 240 images came from augmented original sketches and 160 came from ten [OFL fonts](../../Tools/KanaTraining/fonts.txt). Every tenth example went to validation. Each basic script has 16,560 training and 1,840 validation images. Mixed uses 33,120 and 3,680. Sources overlap across splits. Synthetic validation tests variations of familiar shapes.
- The two rightmost columns use the same [Handwritten Stroke LOD](https://strokelod.watneru.com/export) snapshot, CC BY 4.0. It contains 100 real samples of 37 basic hiragana and no katakana. They never entered training or weight selection. Mixed results on this set measure only its hiragana subset. We cannot certify writer-disjoint accuracy or extrapolate to katakana.

### Top-1 accuracy by seed budget

The budget is a cap. The experiment uses complete 57-byte blocks and power-of-two block counts to compare layouts. The tables exclude label strings and shared code. Percentages in the last two columns also equal counts out of 100.

| Cap | Seed bytes used | Digits | Hiragana 46 | Katakana 46 | Mixed 92 | Real, 46 | Real, 92 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 57 B | 57 | 81.74% | 23.10% | 27.83% | 9.89% | 15% | 8% |
| 128 B | 114 | 87.53% | 38.80% | 48.26% | 14.84% | 33% | 18% |
| 256 B | 228 | 93.16% | 61.09% | 66.85% | 29.57% | 47% | 15% |
| 512 B | 456 | 95.27% | 73.42% | 81.79% | 47.09% | 61% | 23% |
| 1 KiB | 912 | 95.94% | 85.43% | 92.07% | 69.18% | 66% | 48% |
| 4 KiB | 3,648 | 96.19% | 93.70% | 96.52% | 88.53% | 74% | 67% |

**The original digit seed scored 95.11% at 57 bytes.** Our independently fitted 57-byte seed scored 81.74%. This gap is a warning against treating the table as a limit of the method. We did not reach the illustrative target of 95% on unseen writers within 512 bytes per script. Kanji were not tested.

For `B` blocks, [capacity.py](../../Tools/KanaTraining/capacity.py) uses `G = min(B, ceiling)` groups. The ceilings are 1 for digits, 8 for a basic script and 16 for mixed. Each group has `ceil(classes/G)` slots, padded at the end, with `B/G` passes. Each fit uses six sweeps of byte updates against the reference scores. It selects one of five initial gains by training accuracy only. Positive global gain cancels in argmin. These NumPy probes use variable group widths. The public Swift models use ten slots per group.

**Layout matters at equal cost.** At 456 bytes, a single long exponent sequence with eight passes achieved 66.74%, 76.41% and 28.83% on synthetic hiragana, katakana and mixed respectively. Eight shorter groups with one pass achieved 73.42%, 81.79% and 47.09%. On real hiragana the two layouts scored 52 vs 61 with a known script, and 26 vs 23 with mixed labels. The improvement did not hold in every condition.

### Feature and encoding controls

These runs use the same splits. Floating-point rows use uncompressed linear weights and the first 27, 57 or 108 terms in the same Fourier traversal. The last row rounds the 57-feature weights to signed bytes with one global scale. This comparison bypasses the power decoder.

| Weights | Digits | Hiragana 46 | Katakana 46 | Mixed 92 |
| --- | ---: | ---: | ---: | ---: |
| Float64, 27 features | 94.89% | 93.59% | 97.99% | 93.15% |
| Float64, 57 features | 97.45% | 99.73% | 99.62% | 98.72% |
| Float64, 108 features | 97.87% | 99.78% | 99.73% | 98.86% |
| Direct Int8, 57 features | 97.11% | 99.24% | 99.40% | 97.88% |

Direct Int8 stores 570, 2,622, 2,622 and 5,244 bytes respectively. It scored 89/100 on real hiragana with 46 labels and 75/100 with 92. Moving from 57 to 108 features barely improved synthetic scores. The gap between the uncompressed and small-seed runs points to weight encoding and optimization as useful next experiments. The two 46-class tasks differ even at equal size. We did not isolate shape complexity from writing style, training coverage or similar-looking labels.

## Models included in the PR

The full models add voiced and semi-voiced kana, ゔ or ヴ and, for katakana, ー. There are 360 training and 40 synthetic validation images per label. The model selection and initialization procedure in [train.py](../../Tools/KanaTraining/train.py) differs from the capacity sweep. The full models are separate experiments.

| Model | Stored weights | Synthetic correct | Real hiragana |
| --- | ---: | ---: | ---: |
| Hiragana 72, power decoder | 7,296 B | 2,774/2,880 | 90/100 |
| Hiragana 72, direct Int8 control | 4,104 B | 2,701/2,880 | 87/100 |
| Katakana 73, power decoder | 7,296 B | 2,802/2,920 | Unavailable |
| Katakana 73, direct Int8 control | 4,161 B | 2,722/2,920 | Unavailable |

The public Swift API initially scored 89/100 with one missing prediction. Applying the UI's short-stroke filter to recorded strokes recovered that example without changing weights. The previous [stroke matcher](https://github.com/KantoYamamoto/DigitPad/pull/1) scored 84/100 on this snapshot. This is a comparison of complete pipelines on a small, previously studied sample. We also saw errors on voicing marks. Size normalization prevents reliable separation of small kana such as っ and つ.

[KanjiVG by Ulrich Apel via kanakana-strokes](https://github.com/funclosure/kanakana-strokes) (CC BY-SA 3.0) yielded 45/46 hiragana and 46/46 katakana. [AnimCJK](https://github.com/parsimonhi/animCJK#licenses) (`graphicsJaKana.txt`, Arphic Public License) yielded 64/72 and 70/73. These stroke diagrams informed development. They are separate from real handwriting. [Evaluation details](../Handwriting.md) describe preprocessing.

## Disk, memory and latency

These measurements used the original 57-byte ASCII digit seed. DigitPad now [packs it into 47 bytes](../Handwriting.md#digit-seed-storage) and restores the same 57 bytes during initialization. The kana models are unchanged.

| Payload | Digits | Hiragana | Katakana |
| --- | ---: | ---: | ---: |
| Seed data | 57 B | 7,296 B | 7,296 B |
| Explicit UTF-8 label bytes | 0 (indices) | 216 B | 219 B |
| Seeds plus labels | 57 B | 7,512 B | 7,515 B |
| Per-model expanded coefficients | 9,600 B | 69,120 B | 70,080 B |

Both kana payloads total 15,027 bytes with labels. The 0.7 decay and dimensions live in code. No separate scale file is needed. In version 0.2.2 the expanded table used `784 × 6 × classes × 8` bytes, or 376,320 bytes for digits. The new implementation shares a `784 × 20 × 8` spatial table (125,440 bytes) and uses `120 × classes × 8` coefficients per model. All three tables of coefficients plus the spatial table occupy 274,240 bytes. This excludes arrays, transient buffers and framework overhead.

The shared classifier's Swift source is 6,014 bytes. Source length does not predict linked size. [size.sh](../../Tools/KanaTraining/size.sh) built three minimal arm64 iOS 16 app variants with Xcode 27.2, whole-module optimization, dead stripping and stripped symbols. Executable plus resource bytes totaled 71,424 without a pad, 229,431 with digits and 262,655 with digits and kana. Adding kana cost 33,224 bytes in that app. These are unsigned build artifacts. App Store download sizes vary.

### Measurements on an Apple M4

macOS 27.2.1, Swift 6.4.2, `swiftc -O`. Medians across seven fresh processes per model. Images and seeds were loaded before timing. The first column includes initialization and the first classification. The warm result averages ten full passes after a verification pass. Samples per pass were 10,000, 2,880 and 2,920. Timings exclude UI, file access, gesture handling and rasterization.

| Model | Cold wall time | Warm wall time/image | Footprint increase after first prediction | After warm passes |
| --- | ---: | ---: | ---: | ---: |
| Digits | 124.88 µs | 11.17 µs | 384 KiB | 624 KiB |
| Hiragana | 248.33 µs | 11.80 µs | 464 KiB | 688 KiB |
| Katakana | 253.88 µs | 11.51 µs | 464 KiB | 576 KiB |

Kana initialization alone took 189.71 and 191.92 µs. Digit initialization is lazy inside the first call. Process `phys_footprint` changes include Accelerate and allocator activity and are not peak memory. This is a Mac benchmark. No physical iPhone or watch measurements were made.

## Other published systems

[LT8](https://huggingface.co/LT8/japanese-handwriting-onnx) reports 99.79% top-1 accuracy on a writer-disjoint test across 3,082 labels. Its [FP16 ONNX file](https://huggingface.co/LT8/japanese-handwriting-onnx/tree/main) is listed at 15.2 MB with 215 kB of labels separately. The card names the ETL Character Database license. [FineArt](https://www.fineart-tech.com/index.php/jp/product-jp/handwriting) lists commercial Japanese databases of 0.4–0.6 MB or 0.8–1.0 MB for 169 kana plus 6,355 or 10,050 kanji. Those numbers describe different components, scripts and evaluation conditions. Neither system was benchmarked here.

## Reproduction

From the repository root on macOS with Xcode, Python 3.11 and network access:

```sh
python3.11 -m venv .build/kana-env
. .build/kana-env/bin/activate
python3 -m pip install numpy==2.4.6 scipy==1.17.1 pillow==13.0.0 svg.path==7.0
Tools/KanaTraining/train.sh
Tools/KanaTraining/research.sh
```

[train.sh](../../Tools/KanaTraining/train.sh) regenerates models and checks Swift against NumPy. Predictions matched on all 5,800 synthetic validation images. [research.sh](../../Tools/KanaTraining/research.sh) fetches reference data, runs the budget and feature sweeps, checks the public API, benchmarks the shared engine and builds the size probes. All 10,000 digit predictions matched the original NumPy output. The scripts write under `.build` and leave bundled models untouched.

The LOD export can change. [evaluate.py](../../Tools/KanaTraining/evaluate.py) records snapshot hashes and warns about differences. Preserve the original files for exact comparisons. Training and timing can vary with the machine and toolchain. See [training notes](../../Tools/KanaTraining/README.md) for the input format, pinned fonts and model checks.
