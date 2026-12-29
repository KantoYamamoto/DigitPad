"""Compare seed budgets with fixed data splits. Run after train.sh."""
import gzip
import json
import subprocess
import sys
from pathlib import Path

import numpy as np

from train import features, fit
from evaluate import handwriting, read

ROOT = Path(sys.argv[1])


def mnist(part):
    folder = ROOT / 'mnist'
    raw = gzip.decompress((folder / (part + '-images-idx3-ubyte.gz')).read_bytes())
    images = np.frombuffer(raw, np.uint8, offset=16).reshape(-1, 28, 28)
    labels = gzip.decompress((folder / (part + '-labels-idx1-ubyte.gz')).read_bytes())
    y = np.frombuffer(labels, np.uint8, offset=8)
    assert len(images) == len(y)
    x = np.concatenate([features(images[i:i+256], 108) for i in range(0, len(images), 256)])
    return x, y


def basic(script):
    labels = (ROOT / (script + '.txt')).read_text()
    x = np.load(ROOT / (script + '.npy')).reshape(-1, len(labels), 108)[:, :46, :]
    y = np.broadcast_to(np.arange(46), x.shape[:2])
    val = np.arange(len(x)) % 10 == 9
    return x[~val].reshape(-1, 108), y[~val].ravel(), x[val].reshape(-1, 108), y[val].ravel()


def compress(w, cov, groups, passes, gain):
    """Minimize score error against the linear reference, one seed byte at a time."""
    f, n = w.shape
    width = (n + groups - 1) // groups
    codes = (np.arange(256, dtype=np.int64)[:, None] ** np.arange(11, 11 + width)) / 2**63
    norms = np.sum(codes**2, axis=1)
    target = np.pad(w / w.std(), ((0, 0), (0, groups * width - n)))
    seeds = np.zeros((passes, f, groups), dtype=np.uint8)
    result = np.zeros_like(target)
    rng = np.random.default_rng(100)
    for sweep in range(6):
        order = range(passes) if sweep == 0 else rng.permutation(passes)
        for layer in order:
            factor = gain * 0.7**int(layer)
            for j in rng.permutation(f):
                result[j] -= factor * codes[seeds[layer, j]].ravel()
                direction = (cov[j] @ (target - result) / cov[j, j]).reshape(-1, width)
                seeds[layer, j] = np.argmin(factor * norms - 2 * direction @ codes.T, axis=1)
                result[j] += factor * codes[seeds[layer, j]].ravel()
    # Decode just the serialized bytes. The global gain cancels in argmin.
    weights = sum(0.7**i * codes[row].reshape(f, -1) for i, row in enumerate(seeds))
    return weights[:, :n], seeds


def real_strokes(path):
    records = [handwriting(r) for r in json.loads(read(path))]
    payload = json.dumps([r['strokes'] for r in records]).encode()
    pixels = subprocess.check_output([str(ROOT / 'rasterize')], input=payload)
    images = np.frombuffer(pixels, np.uint8).reshape(-1, 28, 28)
    alphabet = (ROOT / 'hiragana.txt').read_text()[:46]
    truth = np.array([alphabet.find(r['label']) for r in records])
    assert len(images) == len(records)
    return features(images), truth


def experiment(name, data, real=None):
    x, y, validation, truth = data
    n = int(y.max()) + 1
    print(name, 'labels', n, 'train', len(y), 'evaluation', len(truth), flush=True)
    for f in [27, 57, 108]:
        train = x[:, :f].copy()
        ref = fit(train, y, n)
        valid = validation[:, :f]
        print('features', f, 'unpacked', (np.argmin(valid @ ref, 1) == truth).sum(), flush=True)
        if f != 57:
            continue
        cov = train.T @ train / len(train)
        cov += np.eye(f) * cov.trace() * 1e-6
        ceiling = {10: 1, 46: 8, 92: 16}[n]
        # This comparator uses no exponent decoder. One uniform scale cancels in argmin.
        direct = np.rint(127 * ref / np.max(np.abs(ref))).astype(np.int8)
        print('direct int8', direct.nbytes, (np.argmin(valid @ direct, 1) == truth).sum())
        if real is not None:
            print('direct int8 LOD', (np.argmin(real[0] @ direct, 1) == real[1]).sum())
        configurations = [(min(ceiling, b), b // min(ceiling, b)) for b in (1, 2, 4, 8, 16, 64)]
        if n > 10:
            configurations.append((1, 8))  # Same byte count as 8 groups × 1 pass.
        for groups, passes in configurations:
            best = -1
            for gain in [0.04, 0.12, 0.35, 1.0, 2.5]:
                matrix, seeds = compress(ref, cov, groups, passes, gain)
                score = (np.argmin(train @ matrix, 1) == y).sum()
                if score > best:
                    best, model, packed = score, matrix, seeds
            correct = (np.argmin(valid @ model, 1) == truth).sum()
            print(packed.size, 'bytes', groups, passes, best, 'correct', correct, flush=True)
            packed.tofile(ROOT / f'{name}-{groups}x{passes}.seeds')
            if real is not None:
                x_real, y_real = real
                print('LOD', (np.argmin(x_real @ model, 1) == y_real).sum(), '/', len(y_real))


def full_comparator(script, real=None):
    labels = (ROOT / (script + '.txt')).read_text()
    x = np.load(ROOT / (script + '.npy'))[:, :57].copy()
    y = np.arange(len(x)) % len(labels)
    val = (np.arange(len(x)) // len(labels)) % 10 == 9
    ref = fit(x[~val], y[~val], len(labels))
    direct = np.rint(127 * ref / np.max(np.abs(ref))).astype(np.int8)
    print(script, 'full direct int8', direct.nbytes,
          (np.argmin(x[val] @ direct, 1) == y[val]).sum(), '/', val.sum())
    if real is not None:
        print('full direct int8 LOD', (np.argmin(real[0] @ direct, 1) == real[1]).sum())


if __name__ == '__main__':
    digits = (*mnist('train'), *mnist('t10k'))
    reference = np.fromfile(ROOT / 'mnist/numpy_pred.bin', dtype=np.uint8)
    print('Original MNIST predictions correct:', (reference == digits[3]).sum())
    experiment('digits', digits)
    h, k = basic('hiragana'), basic('katakana')
    real = real_strokes(Path(sys.argv[2]))
    experiment('hiragana', h, real)
    experiment('katakana', k)
    mixed = tuple(np.concatenate([a, b if i % 2 == 0 else b + 46]) for i, (a, b) in enumerate(zip(h, k)))
    experiment('mixed', mixed, real)
    full_comparator('hiragana', real)
    full_comparator('katakana')
