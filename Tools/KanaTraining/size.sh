#!/bin/sh
# Measure unsigned arm64 executable and resource bytes on the iOS device SDK.
set -eu
cd "$(dirname "$0")/../.."
out=.build/kana-size
mkdir -p "$out"
products="$out/DerivedData/Build/Products/Release-iphoneos"
xcodebuild -quiet -scheme DigitPad-Package -destination 'generic/platform=iOS' -configuration Release \
    -derivedDataPath "$out/DerivedData" CODE_SIGNING_ALLOWED=NO build
cat > "$out/Sample.swift" <<'SWIFT'
import SwiftUI
#if WITH_PAD
import DigitPad
#endif
#if WITH_KANA
import DigitPadKana
#endif

@main
struct Sample: App {
    @State private var digit: Int?
    @State private var character: Character?
    @State private var katakana = false

    var body: some Scene {
        WindowGroup {
            VStack {
                Text(digit.map(String.init) ?? "Draw a digit")
                Toggle("Katakana", isOn: $katakana)
                Text(character.map(String.init) ?? "Draw a character")
                #if WITH_PAD
                DigitPad(value: $digit)
                #endif
                #if WITH_KANA
                HandwritingPad(value: $character, recognizer: katakana ? .katakana : .hiragana)
                #endif
            }
        }
    }
}
SWIFT
for variant in base digits both; do
    mkdir -p "$out/$variant"
    set --
    if [ "$variant" != base ]; then
        set -- -D WITH_PAD -I "$products" "$products/DigitPad.o"
    fi
    if [ "$variant" = both ]; then
        set -- "$@" -D WITH_KANA "$products/DigitPadKana.o"
    fi
    xcrun --sdk iphoneos swiftc -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" \
        -target arm64-apple-ios16.0 -O -whole-module-optimization -Xlinker -dead_strip \
        -parse-as-library "$out/Sample.swift" "$@" -o "$out/$variant/Sample"
    xcrun strip -x "$out/$variant/Sample"
    wc -c "$out/$variant/Sample"
done
find "$products/DigitPad_DigitPad.bundle" "$products/DigitPad_DigitPadKana.bundle" -type f -exec wc -c {} +
