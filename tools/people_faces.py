#!/usr/bin/env python3
"""Every face with its expressions and sliders, as compact data for the game.

python tools/people_faces.py   (folders: PEOPLE_SOURCE, see people_fit.py)
godot --headless --path client -s ../tools/build_people.gd
FACES says how each face is made from the five laid heads: shares, then sliders
pushed for good. The men's third and fourth face carry the women's features on a
man's skull (`him`). SHAPES are the blend shapes: blink, smile and six sliders.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
from people_fit import folders
from people_head import N, similar
from people_paint import ease
from people_build import split
from people_thin import thin
from people_paint import vertex_normals

SHAPES = ["blink", "smile", "nose_width", "nose_length", "lips", "jaw", "eyes", "brows"]
FACES = {
 "female": {"f1": ({"lucia": 1}, {"smile": .35}), "f2": ({"afr": .9, "asi": .1}, {"jaw": .35, "nose_length": -.2, "smile": .3}), "f3": ({"asi": 1}, {"smile": .25}),
            "f4": ({"farah": 1}, {"smile": .4}), "f5": ({"signe": 1}, {"smile": .4}), "f6": ({"priya": 1}, {"smile": .35}), "f7": ({"nilda": 1}, {"smile": .35}), "f8": ({"ingrid": 1}, {"smile": .5}), "f9": ({"zola": 1}, {"smile": .4}), "f10": ({"vega": 1}, {})},
 "male": {"m1": ({"marco": 1}, {"smile": .5}), "m2": ({"anton": 1}, {"smile": .6}), "m3": ({"kwame": 1}, {"smile": .5}), "m4": ({"jun": 1}, {"smile": .5}), "m5": ({"rashid": 1}, {"smile": .6}), "m6": ({"samuel": 1}, {"smile": .5}), "m7": ({"arjun": 1}, {"smile": .5}), "m8": ({"mateo": 1}, {"smile": .5}), "m9": ({"elias": 1}, {"smile": .5}), "m10": ({"tomas": 1}, {"smile": .5}), "m11": ({"dario": 1}, {})}}
BOTH = [.85, .75]  # how much of a man's skull the third and fourth face take

def bump(p, c, r): return np.exp(-(((p - c) / r) ** 2).sum(1))

def shapes(v, reg, ball):
    """Offsets of all points for every shape; eyeballs move with the eyes."""
    out = {k: np.zeros_like(v) for k in SHAPES}; lips = v[reg["lips"]]; line = lips[3]; my = line[:, 1].mean(); mid = line[len(line) // 2]; eyes = {e: v[reg["eye" + e]] for e in "RL"}; ey = np.mean([eyes[e][1][:, 1].mean() for e in "RL"]); s = (ey - my) / .0395
    front = ease((v[:, 0] - .004) / .012); tip = v[np.argmax(np.where((v[:, 1] > my) & (v[:, 1] < ey) & (np.abs(v[:, 2]) < .012), v[:, 0], -9))]
    for e in "RL":
        ids, c, r = reg["eye" + e], ball[e][:3], ball[e][3]; ring = eyes[e]
        for k, (share, gap) in enumerate(((1, 1.0), (1, 1.05), (.80, 1.075), (.34, 0), (.0, 0))):
            for i in range(1, N):
                up, low = ids[k][i], ids[k][2 * N - i]; goal = ring[1][2 * N - i] * .90 + ring[1][i] * .10; d = (goal - ring[1][i]) * share; q = v[up] + d
                if gap: o = q[1:] - c[1:]; q[0] = max(c[0] + np.sqrt(max((r * gap) ** 2 - o @ o, (r * .2) ** 2)), q[0] if k > 1 else -9)
                out["blink"][up] = q - v[up]; out["blink"][low] = -d * (.11 if k < 2 else .06 if k == 2 else 0)
        m = ring[1].mean(0); w = np.zeros(len(v)); near = np.linalg.norm((v - m)[:, 1:], axis=1); w = ease(1.55 - near / (.56 * np.linalg.norm(ring[1][0] - ring[1][N])) * .55) * front; out["eyes"] += (v - m) * [0, .20, .13] * w[:, None]
        brow = np.array([0, ring[4][:, 1].max() + .004, m[2]]); out["brows"] += np.outer(ease(1 - np.abs(v[:, 1] - brow[1]) / (.017 * s)) * np.exp(-((v[:, 2] - m[2]) / .020) ** 2) * front, [.0, .0034, 0])
        cheek = np.array([m[0], my + .021 * s, m[2] * 1.15]); out["smile"] += np.outer(bump(v, cheek, [.03, .010, .012]) * front, [.0011, .0014, 0])
    for z in (0, -1):
        c = line[z]; side = np.sign(c[2]); out["smile"] += np.outer(bump(v, c, [.03, .0085, .0095]) * front, [-.0012, .0026, .0021 * side])
    out["smile"] += np.outer(bump(v, mid, [.03, .006, .012]) * front, [-.0010, -.0002, 0])
    n = bump(v, np.array([tip[0] - .006, tip[1] - .001, 0]), [.016, .0105, .013]); bridge = bump(v, np.array([tip[0] - .012, (tip[1] + ey) / 2, 0]), [.014, .012, .008]); out["nose_width"][:, 2] = v[:, 2] * (.30 * n + .28 * bridge); out["nose_length"] = np.outer(n, [.0024, -.0030, 0]) + np.outer(bridge, [.0014, -.0006, 0])
    rows = reg["lips"]
    for k, a in ((1, 1.0), (2, .6), (4, .6), (5, 1.0)): out["lips"][rows[k]] = (v[rows[k]] - v[rows[3]]) * [0, .34 * a, 0] + np.outer(np.sin(np.linspace(0, np.pi, rows.shape[1])) ** .7 * a, [.0013, 0, 0])
    for k in (0, 6): out["lips"][rows[k]] = (v[rows[1 if k == 0 else 5]] - v[rows[3]]) * [0, .12, 0]
    y = v[:, 1]; low = ease((my + .034 * s - y) / (.040 * s)) * ease((y - (my - .034 * s)) / (.012 * s)) * ease((v[:, 0] + .020) / .02); out["jaw"][:, 2] = v[:, 2] * .13 * low * (1 - .55 * bump(v, mid, [.05, .013, .017])); out["jaw"][:, 1] = -.0012 * low
    return out

def clear(v, reg, ball):
    """Lids stay in front of the ball."""
    for e in "RL":
        for k, gap in ((0, 1.0), (1, 1.035), (2, 1.05), (3, 1.05), (4, 1.05)):
            i = reg["eye" + e][k]; d = v[i] - ball[e][:3]; r = np.linalg.norm(d, axis=1); need = r < ball[e][3] * gap; v[i[need]] = ball[e][:3] + d[need] / r[need, None] * ball[e][3] * gap
    return v

def cap(v, reg, ball, e, rows=5, grow=1.06):
    """The part of the eye behind the lids; uv is the direction seen from the ball's centre."""
    c, r = ball[:3], ball[3]; loop = v[reg["eye" + e][1]][:, 1:]; mid = (loop.max(0) + loop.min(0)) / 2; n = len(loop); P = np.vstack([mid[None], *[mid + (loop - mid) * grow * k / rows for k in range(1, rows + 1)]]); d = P - c[1:]; x = c[0] + np.sqrt(np.maximum(r * r - (d ** 2).sum(1), (r * .2) ** 2)); F = [[0, 1 + i, 1 + (i + 1) % n] for i in range(n)]
    for k in range(rows - 1):
        a, b = 1 + k * n, 1 + (k + 1) * n; F += [t for i in range(n) for j in [(i + 1) % n] for t in ([a + i, b + i, b + j], [a + i, b + j, a + j])]
    V = np.column_stack([x, P]); F = np.array(F); nn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); F = F[:, ::-1] if nn[:, 0].sum() < 0 else F; dark = np.concatenate([[0], np.repeat(np.arange(1, rows + 1) / rows, n)]); return V, F, np.column_stack([-d[:, 1], d[:, 0]]) / r, dark

def main(work, out):
    work = Path(work); h = dict(np.load(work / "heads_uv.npz")); sk = np.load(work / "skin.npz"); reg = {k[2:]: h[k] for k in h if k.startswith("r_")}; f, uv = h["f"], h["uv"]; B = {n: {e: h[f"ball_{n}_{e}"] for e in "RL"} for n in [k[5:-2] for k in h if k.startswith("ball_") and k.endswith("_R")]}; blob, head = bytearray(), {"faces": {}}
    def put(a, t): a = np.ascontiguousarray(a, t); o = len(blob); blob.extend(a.tobytes()); blob.extend(b"\0" * (-len(blob) % 4)); return [o, a.size, t]
    face_pts = h["v_asi"][:, 0] > .0; to_him = similar(h["v_asi"][face_pts], h["v_base"][face_pts]); size = np.linalg.norm(to_him(h["v_asi"][:1]) - to_him(h["v_asi"][1:2])) / np.linalg.norm(h["v_asi"][0] - h["v_asi"][1])
    for who, faces in FACES.items():
        for name, (shares, push) in faces.items():
            v = sum(w * h["v_" + k] for k, w in shares.items()); ball = {e: sum(w * B[k][e] for k, w in shares.items()) for e in "RL"}
            if who == "male" and next(iter(shares)) in ("asi", "afr"):  # her features on his skull: what separates his head from hers is added, softly
                k = next(iter(shares)); take = BOTH[name == "m4"]; delta = h["v_base"] - to_him(h["v_asi"]); eyes_ = np.concatenate([reg["eyeR"].ravel(), reg["eyeL"].ravel()]); free = np.ones(len(v)); m = to_him(v)
                for e in "RL": c = m[reg["eye" + e][1]].mean(0); free *= 1 - np.exp(-((np.linalg.norm((m - c)[:, 1:], axis=1) / .017) ** 4))
                sheet = np.clip((m[:, 0] - .012) / .02, 0, 1); share = take + (1 - take) * (1 - sheet); shift = np.stack([(delta[reg["eye" + e]].reshape(-1, 3)).mean(0) for e in "RL"]).mean(0) * take; v = m + delta * (share * free)[:, None] + shift * (1 - free)[:, None]; low = m[:, 1] < h["v_base"][reg["neck"]][:, 1].mean() + .03; keep = np.clip((m[:, 1] - h["v_base"][reg["neck"]][:, 1].mean() - .012) / .03, 0, 1)[:, None]; v = v * keep + h["v_base"] * (1 - keep)
                ball = {e: np.append(to_him(ball[e][None, :3])[0] + shift, ball[e][3] * size) for e in "RL"}
            if who == "male" or next(iter(shares)) not in ("asi", "afr", "female"):  # one skull for all men and one for all women, so every hairstyle and hat fits
                like, nape = h["v_base" if who == "male" else "v_asi"], .815 if who == "male" else .859
                skull = np.maximum(ease((v[:, 1] - max(v[reg["eyeR"][4]][:, 1].max(), v[reg["eyeL"][4]][:, 1].max()) - .010) / .020), ease((-.004 - v[:, 0]) / .02) * ease((v[:, 1] - nape) / .02))[:, None]; v = v * (1 - skull) + like * skull
            base = shapes(clear(v, reg, ball), reg, ball)
            for k, a in push.items(): v = v + base[k] * a
            v[reg["neck"]] = h["v_asi" if who == "female" else "v_base"][reg["neck"]]; v = clear(v, reg, ball); sh = shapes(v, reg, ball); vn = vertex_normals(v, f); eyes = [cap(v, reg, ball[e], e) for e in "RL"]
            for x in sh.values(): x[reg["neck"]] = 0
            grown = [cap(v + sh["eyes"], reg, np.append(ball[e][:3], ball[e][3]), e)[0] for e in "RL"]
            head["faces"][name] = dict(v=put(v, "f4"), shapes=put(np.stack([sh[k] for k in SHAPES]), "f4"), eye_v=put(np.vstack([e[0] for e in eyes]), "f4"), eye_grow=put(np.vstack(grown) - np.vstack([e[0] for e in eyes]), "f4"), eye_uv=put(np.vstack([e[2] for e in eyes]), "f4"), ball=[float(x) for e in "RL" for x in ball[e]], marks=dict(eye=float(np.mean([ball[e][1] for e in "RL"])), mouth=float(v[reg["lips"]][3][:, 1].mean()), top=float(v[:, 1].max()), brow=float(v[reg["eyeR"][4]][:, 1].max() + .006)))
            print(name, "worst shape offset %.4f" % max(np.abs(x).max() for x in sh.values()), "eye %.4f mouth %.4f top %.4f" % tuple(head["faces"][name]["marks"][k] for k in ("eye", "mouth", "top")))
    n = len(eyes[0][0]); head["eye_f"] = put(np.vstack([eyes[0][1], eyes[1][1] + n]), "i4"); head["eye_dark"] = put(np.concatenate([e[3] for e in eyes]), "f4")
    # The same split into texture corners for every face.
    m = split(h["v_asi"], f, uv, vertex_normals(h["v_asi"], f), sk["j_female"], sk["w_female"], "x"); plain = np.zeros(len(h["v_asi"]), bool)  # scalp, neck and jaw behind the ears; the face keeps its loops
    front = h["v_asi"][:, 0] > .002; plain[~front] = True; plain[h["v_asi"][:, 1] > .938] = True; ear = (np.abs(h["v_asi"][:, 2]) > .044) & (h["v_asi"][:, 1] < .915) & (h["v_asi"][:, 1] > .872); f_low = thin(m["v"], m["f"], 2650, ~plain[m["at"]] | ear[m["at"]], .0009); print("head thinned to", len(f_low)); m["f"] = f_low; head |= dict(at=put(m["at"], "i4"), uv=put(np.column_stack([m["uv"][:, 0], 1 - m["uv"][:, 1]]), "f4"), f=put(m["f"], "i4"), f_welded=put(f, "i4"), neck=put(reg["neck"], "i4"))
    for who in FACES: head["j_" + who] = put(sk["j_" + who][m["at"]], "i4"); head["w_" + who] = put(sk["w_" + who][m["at"]], "f4"); head["neck_n_" + who] = put(sk["ring_n_" + who], "f4")
    head["bodies"] = {}
    for who in FACES: b = np.load(work / f"body_{who}.npz"); head["bodies"][who] = dict(v=put(b["v"], "f4"), n=put(b["n"], "f4"), t=put(b["t"], "f4"), uv=put(np.column_stack([b["uv"][:, 0], 1 - b["uv"][:, 1]]), "f4"), j=put(b["j"], "i4"), w=put(b["w"], "f4"), f=put(b["f"], "i4"))
    j = json.dumps(head).encode(); Path(out).write_bytes(struct.pack("<I", len(j)) + j + bytes(blob)); print(len(blob) // 1024, "KB,", len(m["at"]), "points,", len(f), "triangles,", len(eyes[0][1]) * 2, "for the eyes")

if __name__ == "__main__": main(*folders("build", "build/people.bin")[:2])
