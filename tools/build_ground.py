#!/usr/bin/env python3
"""Tileable ground for the winter village, the funfair and the park: snow, meadow
grass and fine gravel, each with a relief picture. No generated pictures, only noise
and drawn blades, so nothing repeats that belongs to somebody else.

python tools/build_ground.py [output folder]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree

N = 512
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent.parent / "client/assets/surfaces"
rng = np.random.default_rng(24)

def noise(low, high, power=1.0):
    """Noise between two frequencies that joins at every edge, 0 to 1."""
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N))
    s = np.where((f >= low) & (f <= high), np.maximum(f, 1.0) ** -power, 0) * np.exp(2j * np.pi * rng.random((N, N)))
    x = np.fft.ifft2(s).real
    return np.clip((x - x.mean()) / x.std() * .22 + .5, 0, 1)

def relief(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength; dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * .5 + .5

def save(name, color, height, strength):
    Image.fromarray((np.clip(color, 0, 1) * 255).astype(np.uint8)).save(OUT / f"{name}.jpg", quality=90)
    Image.fromarray((relief(height, strength) * 255).astype(np.uint8)).save(OUT / f"{name}_n.png")

def snow():
    drift, crust, grain = noise(2, 9, 1.2), noise(10, 60, .8), noise(70, 250, 0)
    height = drift * .7 + crust * .22 + grain * .08
    shade = .90 + .10 * height
    color = np.dstack([shade * .965, shade * .985, shade * 1.02])
    color += (rng.random((N, N)) > .9985)[..., None] * .12
    save("snow", color, drift * 2.2 + crust * .8 + grain * .10, 6)

def grass():
    big = N * 2; image = Image.new("RGB", (big, big), (62, 84, 38)); draw = ImageDraw.Draw(image); high = Image.new("L", (big, big), 40); up = ImageDraw.Draw(high)
    patch = noise(2, 7, 1.0)
    for k in range(26000):
        x, y = rng.random(2) * big; a = rng.normal(-np.pi / 2, .75); long = rng.uniform(16, 42); tip = (x + np.cos(a) * long, y + np.sin(a) * long)
        warm = patch[int(y / 2) % N, int(x / 2) % N]; light = rng.uniform(.62, 1.12) * (.55 + .5 * k / 26000)
        c = np.array([98 + 46 * warm, 134 + 18 * warm, 52 + 10 * warm]) * light
        for ox in (-big, 0, big):
            for oy in (-big, 0, big):
                if -60 < x + ox < big + 60 and -60 < y + oy < big + 60:
                    line = [(x + ox, y + oy), (tip[0] + ox, tip[1] + oy)]; draw.line(line, fill=tuple(int(v) for v in np.clip(c, 0, 255)), width=3); up.line(line, fill=int(60 + 190 * k / 26000), width=3)
    image = image.resize((N, N), Image.LANCZOS); height = np.asarray(high.resize((N, N), Image.LANCZOS)) / 255
    save("grass", np.asarray(image) / 255, height, 2.2)

def gravel():
    count = 2600; p = rng.random((count, 2)) * N; tone = rng.uniform(.72, 1.05, count); hue = rng.random(count)
    all_p = np.concatenate([p + (dx, dy) for dx in (-N, 0, N) for dy in (-N, 0, N)]); yy, xx = np.mgrid[0:N, 0:N]
    d, i = cKDTree(all_p).query(np.dstack([xx, yy]).reshape(-1, 2), k=2); edge = np.clip((d[:, 1] - d[:, 0]) / 5, 0, 1).reshape(N, N); i = (i[:, 0] % count).reshape(N, N)
    dome = np.sqrt(np.clip(1 - (d[:, 0].reshape(N, N) / 9) ** 2, 0, 1)); sand = noise(3, 80, .7)
    t = tone[i][..., None]; stone = np.where(hue[i][..., None] < .3, (.80, .74, .68), (.88, .81, .70)) * t; bed = np.array((.60, .52, .42)) * (.8 + .4 * sand[..., None])
    k = np.clip(edge * 1.4, 0, 1)[..., None]; save("gravel", bed * (1 - k) + stone * k, edge * .7 + dome * .5, 1.6)

for make in (snow, grass, gravel): make()
print("ground written to", OUT)
