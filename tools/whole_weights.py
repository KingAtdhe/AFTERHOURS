"""Whole people: which bones move which point, put right.

The automatic rig ties points in the middle of the belly and the back to the arms and
the thighs, so that a crouch or a raised arm drags the waist along. Here every point may
follow an arm only as far as it lies round that arm, a thigh only below the hip, and a
collar bone only near the shoulder; what is taken away goes to the spine at its height.
Then the borders are smoothed along the surface, more where poses still tear them.

    python3 tools/whole_weights.py [name ...]        # /home/claude/src3d/people/build/whole_<name>.bin
Run it after tools/whole_people.py and before tools/pack_whole.gd. What whole_people.py
made is kept as raw_whole_<name>.bin and is always the starting point.
"""
import json, os, shutil, struct, sys
import numpy as np
from scipy.sparse import coo_matrix, diags

BUILD = os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people") + "/build/"
MARK = b"WEIGHTS PUT RIGHT"
SPINE = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]

def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def segment(p, a, b):
    """Distance to a line from a to b, and where along it."""
    d = b - a; t = np.clip(((p - a) @ d) / max(d @ d, 1e-9), 0, 1); return np.linalg.norm(p - a - t[:, None] * d, axis=1), t

def read(name):
    path = BUILD + "whole_%s.bin" % name; raw = BUILD + "raw_whole_%s.bin" % name
    # A file without the mark at its end is fresh from whole_people.py.
    if not open(path, "rb").read().endswith(MARK): shutil.copy(path, raw)
    data = open(raw, "rb").read(); size = struct.unpack("<I", data[:4])[0]; head = json.loads(data[4:4 + size]); n = int(head["points"]); at = 4 + size
    v = np.frombuffer(data, np.float32, n * 3, at).reshape(-1, 3).astype(float); begin = at + n * 32
    b = np.frombuffer(data, np.int32, n * 4, begin).reshape(-1, 4); w = np.frombuffer(data, np.float32, n * 4, begin + n * 16).reshape(-1, 4)
    i = np.frombuffer(data, np.int32, int(head["faces"]) * 3, begin + n * 32).reshape(-1, 3)
    return path, data, begin, head, v, b, w, i

def work(name):
    path, data, begin, head, v, b, w, i = read(name); names = [x.replace("mixamorig", "").lstrip(":_") for x in head["names"]]; n = len(v); k = len(names); at = {x: j for j, x in enumerate(names)}
    W = np.zeros((n, k)); np.add.at(W, (np.arange(n)[:, None], b), w); W /= W.sum(1, keepdims=True); before = W.copy()
    J = {x.replace("mixamorig", "").lstrip(":_"): np.array(p, float) for x, p in head["joints"].items()}
    # Points at the same place (edges of the picture) are one point here.
    _, one, same = np.unique(np.round(v, 5), axis=0, return_index=True, return_inverse=True); same = same.ravel(); m = len(one); P = v[one]
    M = np.zeros((m, k)); np.add.at(M, same, W); M /= M.sum(1, keepdims=True)
    e = np.sort(np.vstack([same[i[:, [0, 1]]], same[i[:, [1, 2]]], same[i[:, [2, 0]]]]), 1); e = np.unique(e[e[:, 0] != e[:, 1]], axis=0)
    A = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (m, m)).tocsr(); A = A + A.T; A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    # The spine at every height, for points that lose what they had.
    rows = [(x, J[x][1]) for x in SPINE if x in J]; high = np.array([y for _, y in rows]); axis = np.zeros((m, k)); pos = np.interp(P[:, 1], high, np.arange(len(high))); low = np.floor(pos).astype(int); part = smooth(pos - low, .15, .85)
    for r, (x, _) in enumerate(rows): axis[:, at[x]] += np.where(low == r, 1 - part, 0) + np.where(low + 1 == r, part, 0)
    axis /= np.maximum(axis.sum(1, keepdims=True), 1e-9)
    def give_back(M, taken):
        trunk = [at[x] for x in SPINE[:4] if x in at]; own = M[:, trunk].sum(1); M += taken[:, None] * axis * .5
        rest = np.zeros_like(M); rest[:, trunk] = M[:, trunk] / np.maximum(own, 1e-6)[:, None]; M += (taken * .5)[:, None] * np.where(own[:, None] > .05, rest, axis); return M
    lost = np.zeros(m); bulk = 1.0
    for s in ("Left", "Right"):
        if s + "Arm" not in J or s + "ForeArm" not in J: continue
        a, f = J[s + "Arm"], J[s + "ForeArm"]; h = J.get(s + "Hand", f + (f - a)); chain = [j for x, j in at.items() if x.startswith(s) and any(z in x for z in ("Arm", "Hand"))]
        d1, t1 = segment(P, a, f); d2, t2 = segment(P, f, h); d3, _ = segment(P, h, h + (h - f) * .9); d = np.minimum(np.minimum(d1, d2), d3); arm = M[:, chain].sum(1)
        # How thick this arm is with its sleeve: from the points that surely belong to it.
        sure = (arm > .9) & (d1 <= d + 1e-9) & (t1 > .45) & (t1 < .95); thick = np.clip(np.percentile(d1[sure], 92) if sure.sum() > 20 else .05, .028, .085)
        # The outer side of the shoulder always goes with the arm; the inner side only close to it.
        side = np.sign(a[2]) or 1.0; inward = (a[2] - P[:, 2]) * side; wide = max(1, thick / .042); bulk = max(bulk, wide); may = 1 - smooth(d, thick * 1.12, thick * 1.12 + .055 * wide); may *= 1 - .92 * smooth(inward, -.03 * wide + .025, .055) * smooth(a[1] - P[:, 1], -.03, .05)
        cut = arm * (1 - may) * (arm < .995); share = np.where(arm > 1e-6, 1 - cut / np.maximum(arm, 1e-6), 1); M[:, chain] *= share[:, None]; M = give_back(M, cut); lost += cut
        c = at.get(s + "Shoulder")
        if c is not None:
            ok = smooth(P[:, 1], a[1] - .15, a[1] - .06); cut = M[:, c] * (1 - ok); M[:, c] -= cut; M = give_back(M, cut); lost += cut
        if s + "UpLeg" in J:
            hip = J[s + "UpLeg"][1]; legs = [j for x, j in at.items() if x.startswith(s) and any(z in x for z in ("Leg", "Foot", "Toe"))]; ok = 1 - smooth(P[:, 1], hip + .005, hip + .085); leg = M[:, legs].sum(1); cut = leg * (1 - ok); M[:, legs] *= ok[:, None]; M = give_back(M, cut); lost += cut
    M = np.maximum(M, 0); M /= M.sum(1, keepdims=True)
    # Smooth where something changed, and its neighbours; the rest stays as it was.
    near = np.clip(lost * 4, 0, 1)
    for _ in range(4): near = np.maximum(near, .85 * (A @ near))
    for _ in range(int(14 * bulk ** 2)): M = M + (near * .55)[:, None] * (A @ M - M)
    M /= M.sum(1, keepdims=True); W = M[same]; W[(np.abs(W - before).max(1) < .004)] = before[(np.abs(W - before).max(1) < .004)]
    order = np.argsort(-W, 1)[:, :4]; q = np.take_along_axis(W, order, 1); q /= q.sum(1, keepdims=True)
    out = bytearray(data); out[begin:begin + n * 16] = order.astype("<i4").tobytes(); out[begin + n * 16:begin + n * 32] = q.astype("<f4").tobytes(); open(path, "wb").write(bytes(out) + MARK)
    print("%-9s %4.1f %% of the points moved to other bones" % (name, 100 * (lost > .05).mean()))

if __name__ == "__main__":
    for name in sys.argv[1:] or sorted(f[6:-4] for f in os.listdir(BUILD) if f.startswith("whole_") and f.endswith(".bin")): work(name)
