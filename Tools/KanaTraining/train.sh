#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tools=Tools/KanaTraining
out=.build/kana-training
mkdir -p "$out/fonts"
base=https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl
while read -r path; do
    file="$out/fonts/${path##*/}"
    if [ ! -f "$file" ]; then
        curl -fsSL --retry 2 "$base/$path" -o "$file.part"
        mv "$file.part" "$file"
    fi
done < "$tools/fonts.txt"

swiftc -O -package-name DigitPad Sources/DigitPad/NeoMNIST.swift \
    Sources/DigitPad/PadDrawing.swift "$tools/main.swift" -o "$out/render"
for script in hiragana katakana; do
    "$out/render" "$script" "$out"
done
VECLIB_MAXIMUM_THREADS=4 python3 "$tools/train.py" "$out"
swiftc -O -package-name DigitPad Sources/DigitPad/NeoMNIST.swift "$tools/Check.swift" -o "$out/check"
"$out/check" "$out"
