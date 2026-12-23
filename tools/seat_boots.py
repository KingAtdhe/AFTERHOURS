#!/usr/bin/env python3
"""Move the shafts of fitted boots over the wearer's ankles.

python tools/seat_boots.py ankle_boots   (folder: PEOPLE_SOURCE, see people_fit.py)
A generated boot stands straight over its sole, a leg does not: bare legs showed
beside the shaft. Newly fitted boots get this from fit_garment.py ("shaft"); this
does it once, in place, to files that were fitted before.
"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import OUT
from people_fit import SOURCE
from glb import Glb

def main(name, low=.040):
    for who in ("female", "male"):
        path = OUT / f"{who}_{name}.glb"; g = Glb(path); prim = g.j["meshes"][0]["primitives"][0]; a = g.j["accessors"][prim["attributes"]["POSITION"]]; view = g.j["bufferViews"][a["bufferView"]]
        if g.j["asset"].setdefault("extras", {}).get("seated"): continue
        v = g.acc(prim["attributes"]["POSITION"]).astype(float); b = np.load(SOURCE / "build" / f"body_{who}.npz")["v"].astype(float); ys = np.arange(low, v[:, 1].max() + .008, .008)
        for s in (1, -1):
            on = (v[:, 2] * s > 0) & (v[:, 1] > low); leg = b[(b[:, 2] * s > 0) & (np.abs(b[:, 2]) < .17)]
            box = lambda p, y: np.array([p[np.abs(p[:, 1] - y) < .010][:, [0, 2]].min(0), p[np.abs(p[:, 1] - y) < .010][:, [0, 2]].max(0)])
            have, want = (np.array([box(p, min(y, p[:, 1].max() - .002)) for y in ys]) for p in (v[on], leg)); t = np.clip((v[on, 1] - low) / .025, 0, 1); t = t * t * (3 - 2 * t)
            for k, c in enumerate((0, 2)):
                m0, m1 = have[..., k].mean(1), want[..., k].mean(1); r0, r1 = np.ptp(have[..., k], axis=1) / 2, np.ptp(want[..., k], axis=1) / 2 + .006; grow = np.maximum(1, r1 / r0); at = lambda q: np.interp(v[on, 1], ys, q)
                v[on, c] += t * (at(m1) + (v[on, c] - at(m0)) * at(grow) - v[on, c])
            print(who, "shaft moved by", np.abs(have.mean(1) - want.mean(1)).max(0).round(3))
        o = view.get("byteOffset", 0) + a.get("byteOffset", 0); blob = bytearray(g.b); data = v.astype(np.float32).tobytes(); assert view.get("byteStride", 12) == 12; blob[o:o + len(data)] = data; a["min"], a["max"] = v.min(0).tolist(), v.max(0).tolist(); g.j["asset"]["extras"]["seated"] = True
        import json, struct
        h = json.dumps(g.j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4); blob += b"\0" * (-len(blob) % 4); path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(h) + len(blob)) + struct.pack("<I4s", len(h), b"JSON") + h + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))

if __name__ == "__main__": main(*sys.argv[1:2])
