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
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb
from whole_weights import mend
SOURCE = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")); OUT = Path("client/assets/people/whole"); RIGS = Path("client/assets/people")
TALL = {"female": .968, "male": .960}   # of the woman and the man with her heels and his boots, in model units
CHAIN = {"Shoulder": "Arm", "Arm": "ForeArm", "ForeArm": "Hand", "Hand": "HandMiddle1", "UpLeg": "Leg", "Leg": "Foot"} | {f"Hand{f}{i}": f"Hand{f}{i + 1}" for f in ("Thumb", "Index", "Middle", "Ring", "Pinky") for i in (1, 2, 3)}

def skeleton(g):
    s = g.j["skins"][0]; name = lambda i: g.j["nodes"][i]["name"].split(":")[-1].replace("mixamorig_", ""); ids = s["joints"]; J = np.linalg.inv(g.acc(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))[:, :3, 3]
    up = {c: i for i in ids for c in g.j["nodes"][i].get("children", []) if c in ids}; return [name(i) for i in ids], J, {name(i): name(up[i]) if i in up else None for i in ids}

def w_all(n, bones, j, w): W = np.zeros((n, bones)); np.add.at(W, (np.arange(n)[:, None], j), w); return W

def free_hems(v, f, W, names, J):
    """A coat hem or a skirt beside a hanging hand gets caught by it: only what lies round the
    arm itself follows the arm; everything else goes to the bones of the trunk and the thighs."""
    at = {x: i for i, x in enumerate(names)}; out = W.copy()
    for side in ("Left", "Right"):
        far = np.full(len(v), 9.0); line = [side + x for x in ("Arm", "ForeArm", "Hand", "HandMiddle1", "HandMiddle4")]
        for a, b, r in zip(line, line[1:], (.075, .055, .045, .040)):
            p, q = J[at[a]], J[at[b]]; t = np.clip((v - p) @ (q - p) / ((q - p) @ (q - p)), 0, 1); far = np.minimum(far, np.linalg.norm(v - p - t[:, None] * (q - p), axis=1) - r)
        mine = [i for i, x in enumerate(names) if x.startswith(side) and ("Arm" in x or "Hand" in x)]
        keep = np.clip(1 - far / .03, 0, 1)
        # Sleeve, forearm and hand are one piece of surface, however wide they are: all of it follows the arm.
        core = W[:, mine].sum(1) > .5; e = np.vstack([f[:, [0, 1]], f[:, [1, 2]]]); _, inv = np.unique(v.round(5), axis=0, return_inverse=True); inv = inv.ravel(); e = e[core[e].all(1)]; n = inv.max() + 1
        _, piece = connected_components(coo_matrix((np.ones(len(e)), (inv[e[:, 0]], inv[e[:, 1]])), (n, n)), directed=False); piece = piece[inv]
        for k in np.unique(piece[core]):
            part = core & (piece == k)
            if (far[part] < .012).mean() > .6: keep[part] = 1
        keep[v[:, 1] > J[at[side + "Arm"]][1] - .10] = 1
        keep[(W[:, mine].sum(1) < .25) & (v[:, 1] < J[at["Hips"]][1] + .02)] = 0   # a hem beside the hand
        lose = W[:, mine] * (1 - keep)[:, None]; out[:, mine] -= lose; out[:, at["Hips"]] += lose.sum(1) * .45; out[:, at[side + "UpLeg"]] += lose.sum(1) * .55
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); _, inv = np.unique(v.round(5), axis=0, return_inverse=True); inv = inv.ravel(); e = np.unique(np.sort(inv[e], 1), axis=0); n = inv.max() + 1; changed = np.abs(out - W).sum(1) > .02
    X = np.zeros((n, len(names))); X[inv] = out; c = np.zeros(n, bool); c[inv[changed]] = True; both = np.vstack([e, e[:, ::-1]]); deg = np.maximum(np.bincount(both[:, 0], minlength=n), 1)
    for _ in range(6):  # no hard step where the hem was freed
        Y = np.zeros_like(X); np.add.at(Y, both[:, 0], X[both[:, 1]]); X[c] = .5 * X[c] + .5 * (Y / deg[:, None])[c]
    out = X[inv]; print("  freed from the hands: %d points" % changed.sum()); return out / out.sum(1, keepdims=True)

def turn(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v, c = np.cross(a, b), a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)

def straight_hands(V, N, M, W, names, S):
    """In some pictures the palms look forward. The clips want them the way the Studio hands lie in
    the modelled pose, or every finger bends sideways: the forearm is wound a little at a time, the
    hand as a whole."""
    at = {x: i for i, x in enumerate(names)}
    for side in ("Left", "Right"):
        def across(J): h = J("Hand"); a = J("HandMiddle1") - h; a = a / np.linalg.norm(a); b = J("HandIndex1") - J("HandPinky1"); b = b - a * (b @ a); return a, b / np.linalg.norm(b)
        a, b = across(lambda x: M[at[side + x]]); _, B = across(lambda x: S[side + x]); B = B - a * (B @ a); B /= np.linalg.norm(B); roll = np.arctan2(np.cross(b, B) @ a, b @ B)
        elbow, wrist = M[at[side + "ForeArm"]], M[at[side + "Hand"]]; arm = wrist - elbow; long = np.linalg.norm(arm); arm = arm / long
        hand = [i for i, x in enumerate(names) if x.startswith(side + "Hand")]; wh = W[:, hand].sum(1); wf = W[:, at[side + "ForeArm"]]; t = np.clip((V - elbow) @ arm / long, 0, 1); t = t * t * (3 - 2 * t)
        def wind(x, angle, axis, centre): c, s = np.cos(angle)[:, None], np.sin(angle)[:, None]; y = x - centre; return centre + y * c + np.cross(axis, y) * s + (y @ axis)[:, None] * axis * (1 - c)
        full = np.full(len(V), roll); V1, N1 = wind(V, full * t, arm, elbow), wind(N, full * t, arm, 0 * arm); V2, N2 = wind(V, full, a, wrist), wind(N, full, a, 0 * a); rest = (1 - wh - wf)[:, None]
        V = V * rest + V1 * wf[:, None] + V2 * wh[:, None]; N = N * rest + N1 * wf[:, None] + N2 * wh[:, None]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; M = M.copy(); M[hand] = wind(M[hand], full[:len(hand)], a, wrist)
        if abs(np.degrees(roll)) > 15: print("  %s palm turned by %.0f degrees" % (side.lower(), np.degrees(roll)))
    return V, N, M

def main(name, who):
    g = Glb(SOURCE / "whole" / f"dec_{name}.glb"); p = g.j["meshes"][0]["primitives"][0]; a = p["attributes"]; v = g.acc(a["POSITION"]).astype(float); n = g.acc(a["NORMAL"]).astype(float); uv = g.acc(a["TEXCOORD_0"]).astype(float); f = g.acc(p["indices"]).reshape(-1, 3).astype(int)
    names, J, up = skeleton(g); j, w = g.acc(a["JOINTS_0"]).astype(int), g.acc(a["WEIGHTS_0"]).astype(float); w /= np.maximum(w.sum(1, keepdims=True), 1e-9); at = {x: i for i, x in enumerate(names)}
    snames, SJ, _ = skeleton(Glb(RIGS / f"{who}.glb")); S = {x: SJ[i] for i, x in enumerate(snames)}
    assert J[at["RightArm"]][2] > 0 and J[at["RightToeBase"]][0] > J[at["RightFoot"]][0], "faces the wrong way"
    W = free_hems(v, f, w_all(len(v), len(names), j, w), names, J)
    W = mend(v, f, W, names, J)
    order = []
    while len(order) < len(names): order += [x for x in names if x not in order and (up[x] is None or up[x] in order)]
    Q, T = {}, {}
    for x in order:
        side = "Left" if x.startswith("Left") else "Right" if x.startswith("Right") else ""; nxt = side + CHAIN[x[len(side):]] if side and x[len(side):] in CHAIN else None; u = up[x]
        T[x] = J[at[x]] if u is None else T[u] + Q[u] @ (J[at[x]] - J[at[u]])
        Q[x] = turn(J[at[nxt]] - J[at[x]], S[nxt] - S[x]) if nxt in at and nxt in S and x in S else Q[u] if u and x.startswith((side + "Hand",)) else np.eye(3)
    R = np.stack([Q[x] for x in names]); M = np.stack([T[x] for x in names])
    V = np.einsum("vb,bij,vbj->vi", W, R, v[:, None] - J[None]) + W @ M; N = np.einsum("vb,bij,vj->vi", W, R, n); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    k = TALL[who] / np.ptp(V[:, 1]); low = V[:, 1].min(); mid = M[at["Hips"]][[0, 2]]; put = lambda x: (x - [0, low, 0]) * k
    V, M = put(V), put(M); shift = np.array([S["Hips"][0] - M[at["Hips"]][0], 0, -M[at["Hips"]][2]]); V += shift; M += shift; V, N, M = straight_hands(V, N, M, W, names, S)
    keep = np.argsort(-W, 1)[:, :4]; ww = np.take_along_axis(W, keep, 1); ww /= ww.sum(1, keepdims=True)
    OUT.mkdir(parents=True, exist_ok=True); tex = lambda t: g.img(g.j["textures"][t["index"]]["source"]); m = g.j["materials"][0]
    if not (OUT / f"{name}_n.jpg").exists(): tex(m["pbrMetallicRoughness"]["baseColorTexture"]).resize((2048, 2048), Image.LANCZOS).save(OUT / f"{name}.jpg", quality=88); tex(m["normalTexture"]).resize((1024, 1024), Image.LANCZOS).save(OUT / f"{name}_n.jpg", quality=88)
    head = dict(who=who, names=names, joints={x: M[i].tolist() for i, x in enumerate(names)}, points=len(V), faces=len(f)); h = json.dumps(head).encode()
    (SOURCE / "build" / f"whole_{name}.bin").write_bytes(struct.pack("<I", len(h)) + h + b"".join(np.ascontiguousarray(x, t).tobytes() for x, t in ((V, "f4"), (N, "f4"), (uv, "f4"), (keep, "i4"), (ww, "f4"), (f[:, ::-1], "i4"))))
    print(name, who, len(V), "points", len(f), "faces, hip joint %.3f, ankle %.3f, arm %.3f" % (M[at["RightUpLeg"]][1], M[at["RightFoot"]][1], np.linalg.norm(M[at["RightHand"]] - M[at["RightArm"]])))

if __name__ == "__main__": [main(*a.split(":")) for a in sys.argv[1:]]
