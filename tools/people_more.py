#!/usr/bin/env python3
"""Adds generated heads to the shared topology without touching the faces already made.

python tools/people_more.py <name:female|male> ...   (folders: PEOPLE_SOURCE, see people_fit.py)
Needs raw/dec_head_<name>.glb and its entry in tools/people_marks.json
(tools/people_marks.py). Lays the template on the head, appends it to heads.npz and
heads_uv.npz and paints only this face. Then people_faces.py and build_people.gd.
"""
import json, sys
from pathlib import Path
import numpy as np, trimesh
sys.path.insert(0, str(Path(__file__).parent))
import people_head as H, people_paint as P
from fit_garment import load
from people_fit import folders

MARKS = json.loads((Path(__file__).parent / "people_marks.json").read_text())

def points(q, name):
    """Eyes, mouth and nose in the head's own space, seen from the front."""
    r = MARKS[name]; z0, y0, k = r["at"]; m = trimesh.Trimesh(q["v"], q["f"], process=False)
    pick = np.array([r[e][i][j] for e in ("eyeR", "eyeL") for i in (0, 1) for j in range(1, 8)] + r["lips"][1] + r["nose"][1:2])
    o = np.column_stack([np.full(len(pick), q["v"][:, 0].max() + 1), y0 - pick[:, 1] * k, z0 - pick[:, 0] * k]); loc, ray, _ = m.ray.intersects_location(o, np.tile([-1., 0, 0], (len(o), 1)), multiple_hits=False); x = np.zeros((len(o), 3)); x[ray] = loc; return x

def enter(name, who, raw):
    """The head's landmarks, with the frame that brings it to the size and place of the others."""
    q = load(raw / f"dec_head_{name}.glb"); a = points(q, name); r = MARKS[name]
    b = MODEL[who]; ca, cb = a.mean(0), b.mean(0); s = float(np.linalg.norm(a - ca) and np.sqrt(((b - cb) ** 2).sum() / ((a - ca) ** 2).sum())); lift = cb - ca * s
    H.LANDMARKS[name] = dict(r, src="head", at=tuple(r["at"]), frame=(0, 0, float(-lift[2] / s), s, float(lift[0]), float(lift[1]))); H.CUT.setdefault(name, H.CUT[who]); print(name, "scale %.4f" % s, "shift", lift.round(4))

MODEL = {}
def main(names, raw, work):
    raw, work = Path(raw), Path(work); h = dict(np.load(work / "heads.npz")); hu = dict(np.load(work / "heads_uv.npz")); body = np.load(work / "body.npz"); order = h["neck"]; reg = {k[2:]: h[k] for k in h if k.startswith("r_")}
    ring = {w: body[w][body["neck"]][order] for w in ("female", "male")}; necks = {}
    for w in ring: hi = np.load(work / f"{w}_hi.npz"); necks[w] = trimesh.Trimesh(hi["v"], hi["f"][(np.abs(hi["v"][hi["f"]][..., 1] - H.CUT[w]) < .05).all(1) & (np.abs(hi["v"][hi["f"]][..., 2]) < .1).all(1)], process=False)
    T = H.Face("asi", raw, work); F = {"female": T, "male": H.Face("base", raw, work)}
    for w, face in F.items():  # the same picks on a head that is already in place
        e = [np.asarray(l) for k in "RL" for l in face.eyes[k]]; e = [H.along(l, 8)[1:8] for l in e]; yz = np.vstack(e + [H.along(face.lips[1], 10), face.nose[1:2]]); MODEL[w] = np.column_stack([face.cast(yz), yz])
    for n, who in names:
        enter(n, who, raw); face = H.Face(n, raw, work); x = H.lay(T, (h["v_asi"], h["f"], reg), face, ring[who], necks[who], H.CUT[who]); print(n, "laid", "eyeballs", {k: round(b[1], 5) for k, b in face.ball.items()}, "height %.4f" % x[:, 1].max())
        for d in (h, hu): d["v_" + n] = x; [d.__setitem__(f"ball_{n}_{e}", np.append(*face.ball[e])) for e in "RL"]
    np.savez(work / "heads.npz", **h); np.savez(work / "heads_uv.npz", **hu)
    P.main(raw, work, only={n: w for n, w in names})

if __name__ == "__main__": main([a.split(":") for a in sys.argv[1:]], *[ROOT for ROOT in folders("raw", "build")[:2]] if False else [Path(__import__("os").environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")) / d for d in ("raw", "build")])
