#!/bin/sh
# Run from a Python environment with the training dependencies and svg.path.
set -eu
cd "$(dirname "$0")/../.."
tools=Tools/KanaTraining
out=.build/kana-training
mkdir -p "$out/mnist"
export PYTHONDONTWRITEBYTECODE=1 VECLIB_MAXIMUM_THREADS=4

download() {
    if [ ! -f "$2" ]; then
        curl -fsSL --retry 2 "$1" -o "$2.part"
        mv "$2.part" "$2"
    fi
}

for name in train-images-idx3-ubyte train-labels-idx1-ubyte t10k-images-idx3-ubyte t10k-labels-idx1-ubyte; do
    download "https://storage.googleapis.com/cvdf-datasets/mnist/$name.gz" "$out/mnist/$name.gz"
done
download https://raw.githubusercontent.com/mattn/go-neo-mnist/154eb1c916245a8e0a318bb55915dea3e3f0e8dd/testdata/numpy_pred.bin "$out/mnist/numpy_pred.bin"
(
    cd "$out/mnist"
    shasum -a 256 -c <<'CHECKSUMS'
440fcabf73cc546fa21475e81ea370265605f56be210a4024d2ca8f203523609  train-images-idx3-ubyte.gz
3552534a0a558bbed6aed32b30c495cca23d567ec52cac8be1a0730e8010255c  train-labels-idx1-ubyte.gz
8d422c7b0a1c1c79245a5bcf07fe86e33eeafee792b84584aec276f5a2dbc4e6  t10k-images-idx3-ubyte.gz
f7ae60f92e00ec6debd23a6088c31dbd2371eca3ffa0defaefb259924204aec6  t10k-labels-idx1-ubyte.gz
acb4d3bee83103f9416531a1b8737912e84c85a869e3886db05356c930c6eae4  numpy_pred.bin
CHECKSUMS
    gzip -dc t10k-images-idx3-ubyte.gz > t10k-images-idx3-ubyte
)
download 'https://strokelod.watneru.com/api/export?format=jsonld' "$out/lod.json"
download https://raw.githubusercontent.com/funclosure/kanakana-strokes/5b2fa5a10c8b28c0d47f3f5ce49b0492bd534f49/kana-strokes.json "$out/evaluation.json"
download https://raw.githubusercontent.com/parsimonhi/animCJK/5bcfadee2ecdea8f87bea22fef6985017b116191/graphicsJaKana.txt "$out/kana.txt"

swiftc -O -package-name DigitPad Sources/DigitPad/NeoMNIST.swift Sources/DigitPad/PadDrawing.swift \
    "$tools/Rasterize.swift" -o "$out/rasterize"
python3 "$tools/capacity.py" "$out" "$out/lod.json"
python3 "$tools/evaluate.py" "$out"

swiftc -O -package-name DigitPad Sources/DigitPad/NeoMNIST.swift "$tools/Benchmark.swift" -o "$out/benchmark"
for i in 1 2 3 4 5 6 7; do
    case $((i % 3)) in
        1) order="digits hiragana katakana" ;;
        2) order="hiragana katakana digits" ;;
        0) order="katakana digits hiragana" ;;
    esac
    for script in $order; do
        case $script in
            digits) "$out/benchmark" digits "$out/mnist" ;;
            *) "$out/benchmark" "$script" "$out" ;;
        esac
    done
done
"$tools/size.sh"
