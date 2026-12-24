"""A small software renderer for the whole people: pictures of them, or of any map on
their texture, without starting the game. Used by whole_regions.py and whole_parts.py."""
import json, os, struct
from pathlib import Path
import numpy as np
from numba import njit
from PIL import Image

BUILD = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")) / "build"
PICTURES = Path(__file__).parent.parent / "client/assets/people/whole"

def load(name):
    b = (BUILD / f"whole_{name}.bin").read_bytes(); n = struct.unpack("<I", b[:4])[0]; h = json.loads(b[4:4 + n]); o = 4 + n; out = {}
    for key, kind, wide in (("v", "f4", 3), ("n", "f4", 3), ("uv", "f4", 2), ("j", "i4", 4), ("w", "f4", 4), ("f", "i4", 3)):
        count = (h["faces"] if key == "f" else h["points"]) * wide; out[key] = np.frombuffer(b, "<" + kind, count, o).reshape(-1, wide).copy(); o += count * 4
    return h, out

@njit(cache=True)
def raster(p, z, f, wide, high):
    """The nearest triangle of every pixel and its weights. p in pixels, larger z is nearer."""
    hit = np.full((high, wide), -1, np.int32); deep = np.full((high, wide), -1e9, np.float32); w = np.zeros((high, wide, 2), np.float32)
    for i in range(len(f)):
        a, b, c = f[i]; ax, ay, bx, by, cx, cy = p[a, 0], p[a, 1], p[b, 0], p[b, 1], p[c, 0], p[c, 1]
        area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if abs(area) < 1e-12: continue
        x0, x1 = max(0, int(np.floor(min(ax, bx, cx) - .5))), min(wide - 1, int(np.ceil(max(ax, bx, cx)))); y0, y1 = max(0, int(np.floor(min(ay, by, cy) - .5))), min(high - 1, int(np.ceil(max(ay, by, cy))))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                X, Y = x + .5, y + .5; w1 = ((X - ax) * (cy - ay) - (Y - ay) * (cx - ax)) / area; w2 = ((bx - ax) * (Y - ay) - (by - ay) * (X - ax)) / area
                if w1 < -1e-4 or w2 < -1e-4 or w1 + w2 > 1.0001: continue
                d = z[a] * (1 - w1 - w2) + z[b] * w1 + z[c] * w2
                if d > deep[y, x]: deep[y, x] = d; hit[y, x] = i; w[y, x, 0] = w1; w[y, x, 1] = w2
    return hit, w, deep

def mix(values, f, hit, w):
    t = f[hit]; return values[t[..., 0]] * (1 - w.sum(-1))[..., None] + values[t[..., 1]] * w[..., :1] + values[t[..., 2]] * w[..., 1:]

def atlas(d, size):
    """For every texel: its triangle (-1 none) and weights."""
    hit, w, _ = raster((d["uv"] * size).astype(np.float64), np.zeros(len(d["uv"])), d["f"], size, size); return hit, w

def views(d, maps, turns=(0, 180), high=900, box=(0.0, 1.0), wide=None, shade=.35):
    """Pictures from all sides; maps: list of texture arrays (h, w, 3) of any size."""
    y0, y1 = box; scale = high / (y1 - y0); wide = wide or int(high * .62 / (1 if y1 - y0 > .6 else 1)); rows = []
    for m in maps:
        row = []
        for turn in turns:
            a = np.radians(turn); v = d["v"].astype(np.float64); side = -v[:, 2] * np.cos(a) - v[:, 0] * np.sin(a); near = v[:, 0] * np.cos(a) - v[:, 2] * np.sin(a)
            p = np.column_stack([side * scale + wide / 2, (y1 - v[:, 1]) * scale]); hit, w, _ = raster(p, near, d["f"], wide, high); on = hit >= 0
            uv = mix(d["uv"], d["f"], np.maximum(hit, 0), w); q = (np.clip(uv % 1, 0, .99999) * [m.shape[1], m.shape[0]]).astype(int); c = m[q[..., 1], q[..., 0]].astype(np.float32)
            if shade:
                n = mix(d["n"], d["f"], np.maximum(hit, 0), w); n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-6; c = c * (1 - shade + shade * np.clip(n[..., 0] * np.cos(a) - n[..., 2] * np.sin(a), 0, 1))[..., None]
            c[~on] = 205; row.append(np.clip(c, 0, 255).astype(np.uint8))
        rows.append(np.hstack(row))
    return np.vstack(rows)

def picture(name, size=2048): return np.asarray(Image.open(PICTURES / f"{name}.jpg").convert("RGB").resize((size, size), Image.BOX))
