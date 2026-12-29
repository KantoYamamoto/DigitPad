# MNISTでのDigitPadとλMの認識精度

[English](LambdaM.md) · [検証ツール](../../Tools/LambdaM) · [Issue #4](https://github.com/KantoYamamoto/DigitPad/issues/4)

**同じテスト画像10,000枚のうち、λMは9,535枚（95.35%）、DigitPadは9,511枚（95.11%）に正解しました。** λMの[公表値](https://github.com/Gabfuwak/lambda-m/tree/bb0a6a674c2f5fc9f206421bfd073004d4244909#mnist)を再現できました。λMだけが正解した320枚から、DigitPadだけが正解した296枚を引くと、差は24枚（0.24ポイント）です。

| 正解した方式 | 画像数 |
| --- | ---: |
| 両方 | 9,215 |
| λMのみ | 320 |
| DigitPadのみ | 296 |
| どちらも不正解 | 169 |

比較には特徴抽出も含めました。IDXヘッダーを除いた28 × 28ピクセルのグレースケール画像を、同じ順序で両方式に入力しました。DigitPadでは[0.2.2の`NeoMNIST.predict`](https://github.com/KantoYamamoto/DigitPad/blob/1161d8ac5201e8807e7e01edfdd4d67c5963656c/Sources/DigitPad/NeoMNIST.swift)を直接呼び出しました。λMでは[Cの参照実装](https://github.com/Gabfuwak/lambda-m/blob/bb0a6a674c2f5fc9f206421bfd073004d4244909/lambda-m.c)で[公開プログラム`printable.lm`](https://github.com/Gabfuwak/lambda-m/blob/bb0a6a674c2f5fc9f206421bfd073004d4244909/examples/printable.lm)をバッチ実行し、勾配方向のヒストグラム13個から47個の特徴量を計算しました。今回の数値はMNISTでの正解率です。SwiftUIで実際に手書きした場合の精度は測定していません。

## λMのシードを39バイトに収める

48バイトのプログラムの先頭にある命令`M`を除くと、シードは47文字です。[Swiftの試作コード](../../Tools/LambdaM/Seed.swift)では、印字可能ASCIIを空白が0、`~`が94となる95進数の各桁に変換し、全体を1個の整数としてビッグエンディアンで保存します。任意の47文字を表すには`ceil(47 × log₂(95)) = 309`ビット、つまり**39バイト**が必要です。この容量は学習済みシードだけを数えたもので、特徴抽出・復号・推論のコードは含みません。

`M`の直後の空白はシードの1文字目です。このシードを整数にすると302ビットなので、固定長の39バイトで保存すると先頭の1バイトはゼロになります。復号時は商がゼロになった後も47桁すべてを取り出し、先頭の空白を復元します。保存した39バイトを読み直して元の47文字との一致を確認し、命令`M`を付けてλMを再実行したところ、**10,000枚すべてで圧縮前と予測ラベルが一致しました。**

## 再現手順

XcodeをインストールしたmacOSで、リポジトリのルートから次のコマンドを実行します。

```sh
Tools/LambdaM/verify.sh
```

スクリプトは手元の`NeoMNIST.swift`をコンパイルし、MNISTのテスト画像と正解ラベル、λMのコミット`bb0a6a674c2f5fc9f206421bfd073004d4244909`のファイルを取得します。取得したファイルのSHA-256を照合してから、`cc -std=c11 -Os -ffp-contract=off`で参照実装をコンパイルします。今回の実行環境はApple Silicon、macOS 27.2.1、Xcode 27.2、Swift 6.4.2です。

作業先は`.build/lambda-m/`です。2回目以降は取得済みのファイルを再検証して使います。λMの正解数が多い場合のみ`seed.bin`を生成し、圧縮前後の予測結果`original.txt`と`restored.txt`をバイト単位で比較します。[λMのライセンス](https://github.com/Gabfuwak/lambda-m/blob/bb0a6a674c2f5fc9f206421bfd073004d4244909/LICENSE)も同じ場所に保存します。λMの参照実装と圧縮前後のシードは手元にだけ保存し、DigitPad本体の認識方式は変更していません。
