"""Train a bias-free linear classifier over the original 57 image features."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.optimize import minimize
from scipy.special import softmax

HERE = Path(__file__).parent


def glyphs(root, labels):
    """Vary stroke thickness and aspect ratios of open-source font glyphs."""
    rng = np.random.default_rng(72)
    images = []
    for path in (HERE / 'fonts.txt').read_text().splitlines():
        font = ImageFont.truetype(root / 'fonts' / Path(path).name, 96)
        for label in labels:
            image = Image.new('L', (160, 160))
            ImageDraw.Draw(image).text((80, 80), label, 255, font=font, anchor='mm')
            image = image.crop(image.getbbox())
            for _ in range(16):
                ratio, shear = rng.uniform(0.84, 1.16), rng.uniform(-0.13, 0.13)
                width, height = image.width * ratio, image.height
                scale = 68 / max(width, height)
                w, h = max(1, round(width * scale)), max(1, round(height * scale))
                sample = Image.new('L', (112, 112))
                sample.paste(image.resize((w, h)), ((112 - w) // 2, (112 - h) // 2))
                sample = sample.transform(sample.size, Image.Transform.AFFINE,
                                          (1, shear, -56 * shear, 0, 1, 0))
                sample = sample.filter(ImageFilter.MaxFilter(int(rng.choice([3, 5, 7, 9]))))
                pixels = np.asarray(sample.resize((28, 28), Image.Resampling.BOX))
                cy, cx = np.average(np.indices((28, 28)).reshape(2, -1), axis=1, weights=pixels.ravel())
                images.append(np.roll(pixels, (14 - round(cy), 14 - round(cx)), axis=(0, 1)))
    return np.array(images).reshape(-1, len(labels), 16, 28, 28).swapaxes(1, 2).reshape(-1, 28, 28)


def features(images, count=57):
    """Batched equivalent of the NumPy classifier's transposed irfftn slice."""
    x = images.astype(np.float64)
    g = np.stack(np.gradient(x, axis=(1, 2)), axis=1)
    gg = np.stack(np.gradient(g, axis=(1, 2, 3)), axis=1)
    spectrum = np.fft.irfftn(gg * x[:, None, None], axes=(1, 2, 3, 4))
    return spectrum.transpose(0, 4, 3, 2, 1)[:, :6, :3].reshape(len(x), -1)[:, :count]


def fit(x, y, classes):
    # Whitening is used only during training. Fold it back into the weights.
    eigenvalues, basis = np.linalg.eigh(x.T @ x / len(x))
    transform = basis / np.sqrt(eigenvalues.clip(0) + eigenvalues.max() * 1e-5)
    z = x @ transform
    targets = np.eye(classes)[y]

    def objective(flat):
        logits = z @ flat.reshape(x.shape[1], classes)
        p = softmax(logits, axis=1)
        loss = -np.log(p[np.arange(len(x)), y]).sum() + 0.5 * (flat @ flat)
        return loss, (z.T @ (p - targets)).ravel() + flat

    solution = minimize(objective, np.zeros(x.shape[1] * classes), jac=True, method='L-BFGS-B',
                        options={'maxiter': 90})
    return -transform @ solution.x.reshape(x.shape[1], classes)


def pack(x, weights):
    """Encode ten class weights at a time using 16 passes of the digit decoder."""
    # Powers wrap in int64 before conversion. Positive global factors cancel
    # in argmin. Use the full byte range instead of restricting seeds to ASCII.
    powers = np.arange(256, dtype=np.int64)[:, None] ** np.arange(11, 21)
    codebook = powers.astype(float) / 2**63
    norms = np.sum(codebook**2, axis=1)
    n = weights.shape[1]
    groups = (n + 9) // 10
    w = np.pad(weights, ((0, 0), (0, groups * 10 - n)))
    w /= np.std(w)
    seeds = np.zeros((16, 57, groups), dtype=np.uint8)
    approx = np.zeros_like(w)
    cov = x.T @ x / len(x)
    cov += np.eye(57) * cov.trace() * 1e-6

    # Greedily approximate each residual with one byte per ten outputs.
    for i in range(len(seeds)):
        factor = 2.5 * 0.7**i
        residual = (w - approx).reshape(-1, 10)
        costs = factor * norms - 2 * residual @ codebook.T
        seeds[i] = np.argmin(costs, axis=1).reshape(57, groups)
        approx += factor * codebook[seeds[i]].reshape(w.shape)

    # Refine each byte against the error in class scores on training inputs.
    rng = np.random.default_rng(100)
    for _ in range(5):
        for i in rng.permutation(len(seeds)):
            factor = 2.5 * 0.7**int(i)
            for j in rng.permutation(57):
                approx[j] -= factor * codebook[seeds[i, j]].ravel()
                target = (cov[j] @ (w - approx) / cov[j, j]).reshape(-1, 10)
                seeds[i, j] = np.argmin(factor * norms - 2 * target @ codebook.T, axis=1)
                approx[j] += factor * codebook[seeds[i, j]].ravel()
    return approx[:, :n], seeds


def train(root, script):
    labels = (root / (script + '.txt')).read_text()
    n = len(labels)
    images = np.fromfile(root / (script + '.bin'), dtype=np.uint8).reshape(-1, 28, 28)
    data = np.concatenate([images, glyphs(root, labels)])
    full = np.concatenate([features(data[i:i+256], 108) for i in range(0, len(data), 256)])
    np.save(root / (script + '.npy'), full)
    x = full[:, :57].copy()
    y = np.arange(len(x)) % n
    validation = (np.arange(len(x)) // n % 10) == 9
    weights = fit(x[~validation], y[~validation], n)
    approx, seeds = pack(x[~validation], weights)
    seeds.tofile(root / (script + '.model'))
    predictions = np.argmin(x[validation] @ approx, axis=1)
    data[validation].tofile(root / (script + '.images'))
    predictions.astype(np.uint8).tofile(root / (script + '.predictions'))
    print(script, labels, flush=True)
    print('Synthetic validation:', (predictions == y[validation]).sum(), '/', len(predictions),
          'Packed bytes:', seeds.size, flush=True)


if __name__ == '__main__':
    for script in ['hiragana', 'katakana']:
        train(Path(sys.argv[1]), script)
