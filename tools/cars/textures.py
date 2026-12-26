"""Small tiling normal maps for lamps, plastic and cloth. Needs numpy and Pillow."""

import pathlib

import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "cars" / "textures"
N = 256


def save(name, height, strength):
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8)).save(OUT / name)


def noise(seed, octaves):
    """Tiling noise built from random waves."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:N, 0:N] / N * 2 * np.pi
    out = np.zeros((N, N))
    for freq, amp, count in octaves:
        for _ in range(count):
            a = rng.uniform(0, 2 * np.pi)
            out += amp * np.sin(round(freq * np.cos(a)) * x + round(freq * np.sin(a)) * y + rng.uniform(0, 2 * np.pi)) / np.sqrt(count)
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    y, x = np.mgrid[0:N, 0:N] / N
    flutes = np.sqrt(np.clip(1 - (2 * (x * 4 % 1) - 1) ** 2, 0, 1))
    save("lamp_lens_normal.png", flutes * 14, 0.5)
    prism = np.minimum(np.abs((x * 8 % 1) - 0.5), np.abs((y * 8 % 1) - 0.5))
    save("tail_lens_normal.png", prism * 26, 0.5)
    save("grain_normal.png", noise(1, [(34, 1.0, 60), (60, 0.6, 60)]), 0.35)
    weave = np.sin(x * 2 * np.pi * 32) * np.sign(np.sin(y * 2 * np.pi * 16)) + np.sin(y * 2 * np.pi * 32) * 0.7
    save("cloth_normal.png", weave + 0.4 * noise(2, [(20, 1.0, 40)]), 0.30)


if __name__ == "__main__":
    main()
