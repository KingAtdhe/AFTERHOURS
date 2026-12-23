#!/usr/bin/env python3
"""Whole people: one model with face, hair and clothes in one piece, made from a picture.

python tools/whole_people.py <name>:<female|male> ...      reads $PEOPLE_SOURCE/whole/dec_<name>.glb
godot --headless --path client -s ../tools/pack_whole.gd
The model arrives standing with its arms away and a skeleton of its own (Tripo rig,
"mixamo"). Here every limb is turned into the direction it has in the modelled pose of
the Studio skeleton, so all clips fit; the joints keep the places of the new body
(build.gd moves the skeleton there). Pictures: colour 2048, relief 1024.
"""
import json, os, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb
SOURCE = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")); OUT = Path("client/assets/people/whole"); AVATARS = Path("client/assets/avatars")
TALL = {"female": .968, "male": .960}   # of the woman and the man with her heels and his boots, in model units
CHAIN = {"Shoulder": "Arm", "Arm": "ForeArm", "ForeArm": "Hand", "Hand": "HandMiddle1", "UpLeg": "Leg", "Leg": "Foot"} | {f"Hand{f}{i}": f"Hand{f}{i + 1}" for f in ("Thumb", "Index", "Middle", "Ring", "Pinky") for i in (1, 2, 3)}

def skeleton(g):
    s = g.j["skins"][0]; name = lambda i: g.j["nodes"][i]["name"].split(":")[-1].replace("mixamorig_", ""); ids = s["joints"]; J = np.linalg.inv(g.acc(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))[:, :3, 3]
    up = {c: i for i in ids for c in g.j["nodes"][i].get("children", []) if c in ids}; return [name(i) for i in ids], J, {name(i): name(up[i]) if i in up else None for i in ids}

def turn(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v, c = np.cross(a, b), a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)

def main(name, who):
    g = Glb(SOURCE / "whole" / f"dec_{name}.glb"); p = g.j["meshes"][0]["primitives"][0]; a = p["attributes"]; v = g.acc(a["POSITION"]).astype(float); n = g.acc(a["NORMAL"]).astype(float); uv = g.acc(a["TEXCOORD_0"]).astype(float); f = g.acc(p["indices"]).reshape(-1, 3).astype(int)
    names, J, up = skeleton(g); j, w = g.acc(a["JOINTS_0"]).astype(int), g.acc(a["WEIGHTS_0"]).astype(float); w /= np.maximum(w.sum(1, keepdims=True), 1e-9); at = {x: i for i, x in enumerate(names)}
    snames, SJ, _ = skeleton(Glb(AVATARS / f"{who}-avatar-mobile.glb")); S = {x: SJ[i] for i, x in enumerate(snames)}
    assert J[at["RightArm"]][2] > 0 and J[at["RightToeBase"]][0] > J[at["RightFoot"]][0], "faces the wrong way"
    order = []
    while len(order) < len(names): order += [x for x in names if x not in order and (up[x] is None or up[x] in order)]
    Q, T = {}, {}
    for x in order:
        side = "Left" if x.startswith("Left") else "Right" if x.startswith("Right") else ""; nxt = side + CHAIN[x[len(side):]] if side and x[len(side):] in CHAIN else None; u = up[x]
        T[x] = J[at[x]] if u is None else T[u] + Q[u] @ (J[at[x]] - J[at[u]])
        Q[x] = turn(J[at[nxt]] - J[at[x]], S[nxt] - S[x]) if nxt in at and nxt in S and x in S else Q[u] if u and x.startswith((side + "Hand",)) else np.eye(3)
    R = np.stack([Q[x] for x in names]); M = np.stack([T[x] for x in names]); W = np.zeros((len(v), len(names))); np.add.at(W, (np.arange(len(v))[:, None], j), w)
    V = np.einsum("vb,bij,vbj->vi", W, R, v[:, None] - J[None]) + W @ M; N = np.einsum("vb,bij,vj->vi", W, R, n); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    k = TALL[who] / np.ptp(V[:, 1]); low = V[:, 1].min(); mid = M[at["Hips"]][[0, 2]]; put = lambda x: (x - [0, low, 0]) * k
    V, M = put(V), put(M); shift = np.array([S["Hips"][0] - M[at["Hips"]][0], 0, -M[at["Hips"]][2]]); V += shift; M += shift
    keep = np.argsort(-W, 1)[:, :4]; ww = np.take_along_axis(W, keep, 1); ww /= ww.sum(1, keepdims=True)
    OUT.mkdir(parents=True, exist_ok=True); tex = lambda t: g.img(g.j["textures"][t["index"]]["source"]); m = g.j["materials"][0]; tex(m["pbrMetallicRoughness"]["baseColorTexture"]).resize((2048, 2048), Image.LANCZOS).save(OUT / f"{name}.jpg", quality=88); tex(m["normalTexture"]).resize((1024, 1024), Image.LANCZOS).save(OUT / f"{name}_n.jpg", quality=88)
    head = dict(who=who, names=names, joints={x: M[i].tolist() for i, x in enumerate(names)}, points=len(V), faces=len(f)); h = json.dumps(head).encode()
    (SOURCE / "build" / f"whole_{name}.bin").write_bytes(struct.pack("<I", len(h)) + h + b"".join(np.ascontiguousarray(x, t).tobytes() for x, t in ((V, "f4"), (N, "f4"), (uv, "f4"), (keep, "i4"), (ww, "f4"), (f[:, ::-1], "i4"))))
    print(name, who, len(V), "points", len(f), "faces, hip joint %.3f, ankle %.3f, arm %.3f" % (M[at["RightUpLeg"]][1], M[at["RightFoot"]][1], np.linalg.norm(M[at["RightHand"]] - M[at["RightArm"]])))

if __name__ == "__main__": [main(*a.split(":")) for a in sys.argv[1:]]
