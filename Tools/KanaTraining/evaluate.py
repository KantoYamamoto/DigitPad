"""Prepare locally downloaded reference strokes and run the public Swift API offline."""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from svg.path import parse_path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SNAPSHOTS = {
    "lod.json": "382273d6584652311155d10ffa11038f9b48e40777e191e5e663f10817463d87",
    "evaluation.json": "e75ad291526a23afe0aae7d1570de4d476d531ebed7cb5d1a751eab6dfd0053b",
    "kana.txt": "75bebed86fe1e69198406738927c79f2c39655c8f3a4e533559ed358add5a7eb",
}


def read(path):
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    if digest != SNAPSHOTS[path.name]:
        print(f"Warning: {path.name} differs from the reference snapshot (SHA-256 {digest}).",
              file=sys.stderr)
    return data.decode("utf-8")


def handwriting(record):
    # Preserve pen lifts, relative placement and aspect ratio across the whole character.
    paths = [parse_path(stroke["path"]) for stroke in sorted(record["strokes"], key=lambda s: s["order"])]
    points = [segment.end for path in paths for segment in path]
    strokes = []
    if points:
        xs = [p.real for p in points]
        ys = [p.imag for p in points]
        x, y = min(xs), min(ys)
        size = max(max(xs) - x, max(ys) - y, 0.001)
        strokes = [[[(s.end.real - x) / size, (s.end.imag - y) / size] for s in path] for path in paths]
    return {"label": chr(int(record["character"].split("+")[1], 16)), "strokes": strokes}


def point(x, y):
    return [min(1, max(0, x)), min(1, max(0, y))]


def kanjivg(stroke):
    path = parse_path(stroke["path"])
    return [point(z.real / 109, z.imag / 109) for z in (path.point(i / 50) for i in range(51))]


def animcjk(record):
    return [[point(x / 1024, (900 - y) / 1024) for x, y in line]
            for line in record["medians"] if line and min(line[0]) > 0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="Directory containing lod.json, evaluation.json and kana.txt")
    folder = parser.parse_args().directory
    try:
        lod = json.loads(read(folder / "lod.json"))
        kana = json.loads(read(folder / "evaluation.json"))["kana"]
        medians = read(folder / "kana.txt").splitlines()
    except OSError as error:
        parser.error(str(error))

    samples = {
        "handwriting": [handwriting(record) for record in lod],
        "kanjivg": {c: [kanjivg(s) for s in entry["strokes"]] for c, entry in kana.items()},
        "animcjk": {entry["character"]: animcjk(entry) for entry in map(json.loads, medians)},
    }

    # Use an external client to exercise the packaged resources and public API.
    (ROOT / ".build").mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / ".build", prefix="kana-evaluation-") as temp:
        client = Path(temp)
        (client / "Package.swift").write_text('''// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "KanaEvaluation",
    platforms: [.macOS(.v13)],
    dependencies: [.package(name: "DigitPad", path: "../..")],
    targets: [.executableTarget(name: "KanaEvaluation", dependencies: [
        .product(name: "DigitPad", package: "DigitPad"),
        .product(name: "DigitPadKana", package: "DigitPad")
    ])]
)
''', encoding="utf-8")
        target = client / "Sources" / "KanaEvaluation"
        target.mkdir(parents=True)
        shutil.copyfile(HERE / "Evaluate.swift", target / "main.swift")
        subprocess.run(["swift", "run", "-c", "release"], cwd=client,
                       input=json.dumps(samples).encode(), check=True)


if __name__ == "__main__":
    main()
