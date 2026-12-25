"""Whole people: which bones move which point, put right. Used by tools/whole_people.py
on the model as it arrives, before its limbs are turned into the shared pose: the same
weights must turn them there and back, or the body changes its shape on the way.

The automatic rig ties points in the middle of the belly and the back to the arms and
the thighs, so that a crouch or a raised arm drags the waist along. Here every point may
follow an arm only as far as it lies round that arm, a thigh only below the hip, and a
collar bone only near the shoulder; what is taken away goes to the spine at its height.
Then the borders are smoothed along the surface, more for thick sleeves.
"""
import numpy as np
from scipy.sparse import coo_matrix, diags

SPINE = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]

def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def segment(p, a, b):
    """Distance to a line from a to b, and where along it."""
    d = b - a; t = np.clip(((p - a) @ d) / max(d @ d, 1e-9), 0, 1); return np.linalg.norm(p - a - t[:, None] * d, axis=1), t

def mend(v, i, W, names, joints):
    """v points, i faces, W points x bones, joints one row per name; the height of a person is about 1."""
    tall = np.ptp(v[:, 1]); v = v / tall; joints = np.asarray(joints) / tall; n = len(v); k = len(names); at = {x: j for j, x in enumerate(names)}; W = W / W.sum(1, keepdims=True); before = W.copy(); J = {x: joints[j] for x, j in at.items()}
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
    print("  %.1f %% of the points moved to other bones" % (100 * (lost > .05).mean()))
    order = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, order, 0, 1)  # four bones a point, as in the game
    return W / W.sum(1, keepdims=True)
