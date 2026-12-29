# Training the kana models

The app runs entirely in Swift. This directory is an offline development tool. Its inputs and Python dependencies are excluded from the Swift package products.

## Reproduce the experiment

From the repository root on macOS with Xcode installed, run the following commands. The first run downloads ten [Google Fonts](https://github.com/google/fonts/tree/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl) files listed in [fonts.txt](fonts.txt) into `.build/kana-training/fonts`. The fonts are under the SIL Open Font License and are used only to render training images.

```sh
python3.11 -m venv .build/kana-env
. .build/kana-env/bin/activate
python3 -m pip install numpy==2.4.6 scipy==1.17.1 pillow==13.0.0
Tools/KanaTraining/train.sh
```

The script writes into `.build/kana-training` and checks Swift predictions against NumPy on every synthetic validation image. It leaves the shipped models untouched. Compare the output with the bundled seeds using:

```sh
for script in hiragana katakana; do
    cmp ".build/kana-training/$script.model" "Sources/DigitPadKana/Resources/$script.bin"
done
```

The committed models were trained with Python 3.11.18, the package versions above, Xcode 27.2 and macOS 27.2.1 on Apple Silicon. Random generators use fixed seeds. Numerical libraries, Swift's random sampling and rasterization may differ across environments. Byte-for-byte reproduction was checked on the original machine.

When replacing a model, copy the corresponding `.model` to its `.bin` path. Verify the generated label order in `.build/kana-training/<script>.txt` against [Kana.swift](../../Sources/DigitPadKana/Kana.swift) and run `swift test`. The label order determines which character a score represents.

## Data and fitting

- Each line of [hiragana.txt](hiragana.txt) and [katakana.txt](katakana.txt) is an original sketch. Each coordinate is an x digit followed by a y digit on a 10 × 10 grid. Spaces separate strokes. A repeated label supplies another writing style. These sketches are training inputs only.
- [main.swift](main.swift) varies the strokes and diacritic placement and draws 240 examples per character with the same rasterizer as the app. [train.py](train.py) adds 16 variations from each of ten fonts. Every tenth example for each label is reserved for validation. Both partitions include transformations of the same sketches and fonts.
- Fit a regularized linear classifier with no intercept on whitened 57-dimensional features. Fold the whitening transform into the weights and negate them to select the minimum score.
- For each group of ten outputs, search the 256 possible byte values for a close approximation to the target vector. Each byte yields ten signed 64-bit wrapping powers. Encode the residual at successively smaller scales and refine the bytes against the score error on training inputs. The model layout is pass × feature × group, in row-major order.
- [Check.swift](Check.swift) reads the generated validation bitmaps and predicted labels and runs the package's actual classifier. The [evaluation notes](../../Documentation/Handwriting.md) distinguish these checks from real handwriting.
