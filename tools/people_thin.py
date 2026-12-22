#!/usr/bin/env python3
"""Fewer triangles on the same points.

thin(v, f, target, locked, most) folds points into a neighbour where the surface is
flattest and returns new faces. Points stay where and what they are, so weights,
UVs, blend shapes and masks by point remain valid. Texture seams, open edges and
`locked` points never move; `most` is the furthest a face may leave the surface.

python tools/people_thin.py   does this to the heavier garment files, in place and
once: a file that is already light enough is left alone.
"""
import heapq, json, struct, sys
from pathlib import Path
import numpy as np

def thin(v, f, target, locked=None, most=.0012):
    f = f.copy(); n = len(v); alive = np.ones(len(f), bool); held = np.zeros(n, bool) if locked is None else locked.copy()
    e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, c = np.unique(e, axis=0, return_counts=True); held[u[c != 2]] = True
    def normal(t): return np.cross(v[t[1]] - v[t[0]], v[t[2]] - v[t[0]])
    around = [set() for _ in range(n)]
    for i, t in enumerate(f):
        for p in t: around[p].add(i)
    Q = np.zeros((n, 4, 4))
    for t in f:
        m = normal(t); a = np.linalg.norm(m)
        if a > 1e-14: m = m / a; q = np.append(m, -m @ v[t[0]]); Q[t] += np.outer(q, q)
    def cost(a, b): p = np.append(v[b], 1); return float(p @ Q[a] @ p) + 1e-9 * float(((v[a] - v[b]) ** 2).sum()) * 1e3
    def near(a): return {int(p) for i in around[a] for p in f[i]} - {a}
    heap = [(cost(a, b), a, b) for a in range(n) if not held[a] and around[a] for b in near(a)]; heapq.heapify(heap); left = len(f); gone = np.zeros(n, bool)
    while heap and left > target:
        k, a, b = heapq.heappop(heap)
        if gone[a] or gone[b] or b not in near(a): continue
        now = cost(a, b)
        if now > k * 1.0001 + 1e-15: heapq.heappush(heap, (now, a, b)); continue
        if now > most ** 2: break
        both = around[a] & around[b]
        if len(both) != 2 or len(near(a) & near(b)) != 2: continue
        ok = True; change = []
        for i in around[a] - both:
            t = f[i].copy(); old = normal(t); t[t == a] = b; new = normal(t); x, y = np.linalg.norm(old), np.linalg.norm(new); longest = max(np.linalg.norm(v[t[0]] - v[t[1]]), np.linalg.norm(v[t[1]] - v[t[2]]), np.linalg.norm(v[t[2]] - v[t[0]]))
            if y < 1e-12 or old @ new < .80 * x * y or y < .10 * longest ** 2: ok = False; break
            change.append((i, t))
        if not ok: continue
        for i in both:
            alive[i] = False
            for p in f[i]: around[p].discard(i)
        for i, t in change: f[i] = t; around[b].add(i)
        around[a] = set(); gone[a] = True; Q[b] += Q[a]; left -= 2
        for x in near(b):
            if not held[b]: heapq.heappush(heap, (cost(b, x), b, x))
            if not held[x]: heapq.heappush(heap, (cost(x, b), x, b))
    return f[alive]

HEAVY = {"hoodie": 3700, "knit_sweater": 3700, "cargo_trousers": 3200, "blazer": 3300, "biker_jacket": 3300, "long_coat": 3200, "suede_sneakers": 2300, "ankle_boots": 1900, "oxford_shirt": 2700, "denim_jacket": 2900, "puffer_jacket": 3300, "trench_coat": 3600}

if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).parent)); from glb import Glb
    for name, target in HEAVY.items():
        for path in sorted(Path("client/assets/garments").glob(f"*male_{name}.glb")):
            g = Glb(path); p = g.j["meshes"][0]["primitives"][0]; v = g.acc(p["attributes"]["POSITION"]).astype(float); f = g.acc(p["indices"]).reshape(-1, 3).astype(int)
            if len(f) <= target * 1.02 or g.j["asset"].get("extras", {}).get("thinned"): continue
            new = thin(v, f, target, None, .0016); a = g.j["accessors"][p["indices"]]; view = g.j["bufferViews"][a["bufferView"]]; o = view.get("byteOffset", 0) + a.get("byteOffset", 0); data = new.astype({5123: np.uint16, 5125: np.uint32}[a["componentType"]]).tobytes(); blob = bytearray(g.b); blob[o:o + len(data)] = data; a["count"] = new.size; g.j["asset"].setdefault("extras", {})["thinned"] = len(f)
            h = json.dumps(g.j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4); blob += b"\0" * (-len(blob) % 4); path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(h) + len(blob)) + struct.pack("<I4s", len(h), b"JSON") + h + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob)); print(path.name, len(f), "->", len(new))
