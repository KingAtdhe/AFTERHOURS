#!/usr/bin/env python3
"""The small movements of living people, taken from two motions (Tripo: seventeen seconds
of standing, twenty of quiet talking): how hips, trunk and head drift, sway and settle.
make_emotes.py lays them over every pose that would stand still otherwise (`life=`).

python tools/natural_life.py <standing.glb> <talking.glb>     writes tools/natural_life.json
"""
import json, sys
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter1d
HERE = Path(__file__).parent; RATE = 10; NAMES = ("px", "pz", "tilt", "hipyaw", "hiproll", "bend", "twist", "side", "nod", "look", "cock", "shrugL", "shrugR")

def angles(rot):
    e = np.unwrap(rot.as_euler("yxz"), axis=0) * 180 / np.pi; return -e[:, 2], e[:, 0], e[:, 1]      # forward, to the left, to the right side
def main(standing, talking):
    from natural import Source
    out = {}
    for name, path, a, b in (("stand", standing, .5, 17), ("talk", talking, 2.5, 21.5)):
        s = Source(path).face().cut(a, b); h, c, k = s.turn["Hips"], s.turn["Spine2"], s.turn["Head"]; ch = {}
        ch["px"], ch["pz"] = s.at["Hips"][:, 0] / s.leg, s.at["Hips"][:, 2] / s.leg; ch["tilt"], ch["hipyaw"], ch["hiproll"] = angles(h); ch["bend"], ch["twist"], ch["side"] = angles(h.inv() * c); ch["nod"], ch["look"], ch["cock"] = angles(c.inv() * k)
        for side, z in (("Left", -1), ("Right", 1)): v = (c.inv() * s.turn[side + "Shoulder"]).apply([0, 0, z]); ch["shrug" + side[0]] = np.degrees(np.arcsin(v[:, 1]))
        rows = {}
        for n in NAMES:
            v = gaussian_filter1d(ch[n], 2.0); v = v - gaussian_filter1d(v, 75, mode="nearest"); rows[n] = np.round(v[::3], 4 if n[0] == "p" else 2).tolist()
        out[name] = rows; print(name, {n: round(float(np.std(v)), 3) for n, v in rows.items()})
    (HERE / "natural_life.json").write_text(json.dumps(out, separators=(",", ":")))

_kept = {}
def layer(kind, name, t, length, loop, seed):
    """One channel of it for these moments; a loop closes without a seam."""
    if not _kept: _kept.update(json.loads((HERE / "natural_life.json").read_text()))
    v = np.array(_kept[kind][name]); v = np.concatenate([v, v[-2::-1]]); span = len(v) - 1        # there and back again: any length
    at = lambda s: np.interp((s * RATE) % span, np.arange(len(v)), v); start = (seed * 3.7) % 11; x = at(start + t)
    if loop:
        f = min(1.6, length * .35); w = np.clip((t - length + f) / f, 0, 1); w = w * w * (3 - 2 * w); return x * (1 - w) + at(start + t - length + 200 * span / RATE) * w
    w = np.clip(np.minimum(t, length - t) / .45, 0, 1); return x * w * w * (3 - 2 * w)
if __name__ == "__main__": main(*sys.argv[1:])
