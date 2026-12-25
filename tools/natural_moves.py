#!/usr/bin/env python3
"""How people stand, talk, listen and sit: recorded motions (SOURCES, made with Tripo) laid
on our skeletons by natural.py, and those of manner_moves.py with the small movements of
the same recordings. All stand on the same planted shoes, all sit on the same seat.

python tools/natural_moves.py <folder> [clip ...]
godot --headless --path client -s ../tools/build_emotes.gd -- <folder> manners
"""
import json, os, struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from make_emotes import Body, solve, FPS
from natural import Source, lay, seam, seated, mirrored, livelier
SOURCES = Path(os.environ.get("MOTION_SOURCE", "/home/claude/src3d/motion5")); AVATARS = Path("/home/claude/src3d/avatars")
PINNED = dict(plant=True, home=True, loop=True)
# clip: [source, from, to (seconds), options: rate, wide (how far the gestures go), mirror, lay options]
STANDING = {
    "idle": ["p_standing_relax", .60, 17.27, {}], "idle_d": ["p_standing_relax", 7.27, 13.27, {"mirror": 1}],
    "talk_a": ["t01_talk", 6.23, 14.47, {"chin": -7}], "talk_b": ["t01_talk", 14.43, 21.03, {"chin": -7}], "talk_c": ["t01_talk", 6.23, 14.47, {"mirror": 1, "wide": 1.3, "rate": 1.18, "chin": -8}], "talk_d": ["t01_talk", 14.43, 21.03, {"mirror": 1, "wide": 1.4, "rate": 1.22, "chin": -8}]}
SITTING = {"sit_talk": ["t01_talk", 14.43, 21.03, {"wide": 1.1}], "sit_talk_b": ["t01_talk", 6.23, 14.47, {"mirror": 1, "wide": 1.1}]}

def source(name, a, b, o):
    s = Source(SOURCES / f"{name}.glb").face(); s = mirrored(s) if o.get("mirror") else s; s = seam(s, a, b, .7, o.get("rate", 1.0)); return livelier(s, o["wide"]) if "wide" in o else s

def upright(body, t, q, p):
    """A loop may begin anywhere: here with the weight on both feet, which is what pictures of people show."""
    P = body.place(q, p)[1]; k = int(np.abs(P[body.id["Head"]][:-1, 2] - np.median(P[body.id["LeftFoot"]][:, 2] + P[body.id["RightFoot"]][:, 2]) / 2).argmin())
    turn = lambda v: np.concatenate([v[k:-1], v[:k + 1]]); return t, {i: turn(v) for i, v in q.items()}, {i: turn(v) for i, v in p.items()}

def clips(body, only=()):
    from manner_moves import MOVES
    want = lambda n: not only or n in only
    for n, (name, a, b, o) in STANDING.items():
        if want(n): yield n, *upright(body, *lay(body, source(name, a, b, o), {**PINNED, **{k: v for k, v in o.items() if k not in ("mirror", "wide", "rate")}}))
    for n, e in MOVES.items():
        if want(n): yield n, *solve(body, {**e, "name": n})
    base = solve(body, {**MOVES["sit"], "Right": None, "Left": None, "name": "sit", "life": .5, "look": 0, "cock": 0, "side": 0, "bend": 4})
    for n, (name, a, b, o) in SITTING.items():
        if want(n): yield n, *seated(body, source(name, a, b, o), base, lift=o.get("lift", 24), chin=-12)

def write(path, body, made):
    """The format of tools/build_emotes.gd: ten to fifteen moments a second are enough for calm motions."""
    head, blob, names = [], bytearray(), [n.get("name", "") for n in body.nodes]
    for name, t, q, p in made:
        step = 2 if "talk" in name else 3; n = (len(t) - 1) // step * step + 1
        if n < len(t): at = np.linspace(0, len(t) - 1, n); near = np.round(at).astype(int); q, p = {i: v[near] for i, v in q.items()}, {i: v[near] for i, v in p.items()}; t = t[:n]
        rows, tracks = len(t[::step]), []
        for n, i in body.id.items():
            if not names[i].startswith("mixamorig:") or n.endswith(("4", "_End")): continue
            v = q[i][::step].copy()
            for k in range(1, len(v)):
                if v[k] @ v[k - 1] < 0: v[k] *= -1
            still = len(v) > 2 and np.abs(v - v[0]).max() < .03 and "Hand" in n and n[-1] in "123"   # fingers that hardly move need one key
            tracks.append([names[i], "r", 1 if still else rows]); blob += (v[:1] if still else v).astype("<f4").tobytes()
        h = p[body.id["Hips"]][::step].copy(); h[-1] = p[body.id["Hips"]][-1]; tracks.append(["mixamorig:Hips", "p", rows]); blob += h.astype("<f4").tobytes(); head.append(dict(name=name, frames=rows, fps=FPS / step, loop=True, tracks=tracks)); print(body.who, name, "%.2f s" % t[-1])
    j = json.dumps(head).encode(); Path(path).write_bytes(struct.pack("<I", len(j)) + j + bytes(blob))

if __name__ == "__main__":
    folder = Path(sys.argv[1]); folder.mkdir(parents=True, exist_ok=True)
    for who in ("female", "male"): body = Body(str(AVATARS / f"{who}-avatar-mobile.glb"), who); write(folder / f"{who}.bin", body, clips(body, sys.argv[2:]))
