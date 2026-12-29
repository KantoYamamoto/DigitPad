#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
out=.build/lambda-m
mkdir -p "$out"
swiftc -O -package-name DigitPad Sources/DigitPad/NeoMNIST.swift \
    Tools/LambdaM/Seed.swift Tools/LambdaM/main.swift -o "$out/compare"
cd "$out"

download() {
    if [ ! -f "$2" ]; then
        curl -fsSL --retry 2 "$1" -o "$2.part"
        mv "$2.part" "$2"
    fi
}

revision=bb0a6a674c2f5fc9f206421bfd073004d4244909
upstream="https://raw.githubusercontent.com/Gabfuwak/lambda-m/$revision"
download "$upstream/LICENSE" LICENSE
download "$upstream/lambda-m.c" lambda-m.c
download "$upstream/examples/printable.lm" printable.lm
for file in t10k-images-idx3-ubyte.gz t10k-labels-idx1-ubyte.gz; do
    download "https://storage.googleapis.com/cvdf-datasets/mnist/$file" "$file"
done
shasum -a 256 -c <<'CHECKSUMS'
91d1684118800096735eceb4c9834e0ba9ce3eba3cc35d72ce93aa33118706f0  LICENSE
8660edd90c7607cab5e1f1699c2042feb48e1fa8a09e0cbee9a19144a5efd8d8  lambda-m.c
c50f16eeadc4df030700e36df933f43fe728f16a76f4ab6aaa279537e8d7463b  printable.lm
8d422c7b0a1c1c79245a5bcf07fe86e33eeafee792b84584aec276f5a2dbc4e6  t10k-images-idx3-ubyte.gz
f7ae60f92e00ec6debd23a6088c31dbd2371eca3ffa0defaefb259924204aec6  t10k-labels-idx1-ubyte.gz
CHECKSUMS

# Remove the 16-byte image and 8-byte label IDX headers. Both classifiers
# read the same stream of 10,000 consecutive 28 × 28 grayscale images.
gzip -dc t10k-images-idx3-ubyte.gz | tail -c +17 > images.raw
gzip -dc t10k-labels-idx1-ubyte.gz | tail -c +9 > labels.raw
cc -std=c11 -Os -ffp-contract=off lambda-m.c -lm -o lambda-m
./lambda-m --batch printable.lm < images.raw > original.txt
./compare
./lambda-m --batch restored.lm < images.raw > restored.txt
cmp original.txt restored.txt
echo "All 10,000 λM predictions matched after unpacking."
