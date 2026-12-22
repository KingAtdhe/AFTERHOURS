#!/usr/bin/env python3
"""Move the generated base bodies onto the Studio skeletons.

python tools/people_fit.py   (folders: PEOPLE_SOURCE, see people_fit.py)

1. Both high-poly bodies are bent into the rest pose of their Studio character by
   matching joints and centre lines (PAIRS: measured on both, right side only).
2. The reduced quad body of the woman is the one topology for everybody. `wrap`
   lays it on the man's body as well, so both share UV, masks and shape keys.
Axes: +X forward, +Y up, +Z the character's right; heights in model units.
"""
import os, sys
from pathlib import Path
import numpy as np, trimesh, scipy.sparse as sp
from scipy.interpolate import RBFInterpolator
from scipy.sparse.linalg import splu
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import load, nearest

# generated point -> the same place on the Studio character
PAIRS = {
"female": [((-.045, 0, .052), (-.038, 0, .102)), ((.080, .010, .060), (.092, .010, .116)), ((.050, .012, .034), (.060, .012, .092)), ((.045, .012, .085), (.056, .012, .139)), ((-.033, .10, .052), (-.018, .098, .099)), ((-.037, .19, .055), (-.022, .190, .089)),
           ((-.012, .30, .047), (-.006, .306, .078)), ((-.007, .42, .054), (-.003, .422, .065)), ((-.015, .50, 0), (-.015, .500, 0)), ((-.015, .53, .098), (-.015, .530, .098)), ((-.015, .53, 0), (-.015, .530, 0)), ((0, .63, .070), (0, .625, .070)), ((0, .63, 0), (0, .625, 0)),
           ((0, .72, .07), (-.004, .710, .070)), ((0, .72, 0), (-.004, .710, 0)), ((-.036, .802, .10), (-.034, .784, .104)), ((-.038, .80, .15), (-.036, .781, .158)), ((-.035, .796, .235), (-.036, .778, .252)), ((-.020, .795, .31), (-.038, .779, .32)),
           ((-.003, .794, .372), (-.040, .780, .380)), ((-.030, .83, 0), (-.031, .808, 0)), ((-.026, .85, 0), (-.027, .828, 0)), ((-.030, .83, .035), (-.031, .808, .036)),
           ((.0125, .789, .425), (-.023, .780, .440)), ((.0015, .789, .425), (-.034, .780, .440)), ((-.011, .788, .424), (-.045, .779, .439)), ((-.022, .787, .418), (-.055, .778, .435)),
           ((.014, .783, .468), (-.024, .777, .484)), ((.0015, .782, .478), (-.035, .777, .490)), ((-.011, .781, .473), (-.046, .777, .484)), ((-.022, .780, .452), (-.056, .776, .470)),
           ((.018, .785, .378), (-.024, .775, .401)), ((.030, .780, .398), (-.012, .773, .427)), ((.036, .775, .421), (-.001, .769, .451)),
           ((.038, .860, 0), (.036, .840, 0)), ((-.015, .93, .046), (-.013, .906, .043)), ((-.022, 1.0, 0), (-.018, .971, 0)), ((-.073, .948, 0), (-.067, .924, 0)), ((.047, .950, 0), (.040, .926, 0))],
"male": [((-.045, 0, .072), (-.044, 0, .096)), ((.082, .010, .098), (.086, .008, .116)), ((.052, .012, .066), (.052, .010, .086)), ((.046, .012, .118), (.050, .010, .140)), ((-.030, .10, .072), (-.026, .078, .095)), ((-.030, .19, .070), (-.022, .158, .086)),
         ((-.003, .30, .060), (-.008, .256, .074)), ((-.002, .42, .055), (-.005, .372, .062)), ((-.004, .46, 0), (-.012, .425, 0)), ((-.004, .50, .095), (-.012, .460, .098)), ((-.004, .50, 0), (-.012, .460, 0)), ((0, .62, .078), (-.010, .570, .082)), ((0, .62, 0), (-.010, .570, 0)),
         ((0, .72, .088), (-.020, .660, .094)), ((0, .72, 0), (-.020, .660, 0)), ((-.036, .797, .10), (-.040, .733, .112)), ((-.036, .792, .15), (-.040, .731, .158)), ((-.032, .786, .235), (-.037, .727, .247)), ((-.027, .783, .31), (-.034, .725, .312)),
         ((-.012, .784, .385), (-.026, .727, .372)), ((-.028, .83, 0), (-.034, .764, 0)), ((-.022, .85, 0), (-.027, .785, 0)), ((-.028, .83, .042), (-.034, .764, .046)),
         ((.006, .779, .441), (-.004, .721, .439)), ((-.0065, .780, .441), (-.017, .722, .442)), ((-.019, .779, .440), (-.030, .721, .440)), ((-.031, .777, .437), (-.041, .720, .434)),
         ((.009, .768, .489), (.001, .722, .486)), ((-.0055, .768, .491), (-.016, .721, .490)), ((-.019, .767, .485), (-.031, .723, .483)), ((-.030, .765, .475), (-.045, .721, .468)),
         ((.008, .776, .392), (-.008, .717, .393)), ((.022, .770, .410), (.010, .714, .421)), ((.032, .762, .431), (.025, .713, .439)),
         ((.044, .864, 0), (.040, .797, 0)), ((-.010, .933, .045), (-.012, .860, .045)), ((-.013, 1.0, 0), (-.011, .926, 0)), ((-.066, .94, 0), (-.063, .867, 0)), ((.045, .955, 0), (.043, .884, 0))]}

# The bought masters (raw) and everything made from them (build) live outside the repository.
SOURCE = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people"))
def folders(*names): return sys.argv[1:] or [str(SOURCE / n) for n in names]

def bend(who):
    """Smooth map from a generated body to its Studio character."""
    p = np.array(PAIRS[who]); a, b = p[:, 0], p[:, 1]; m = np.array([1, 1, -1]); side = a[:, 2] > 0
    a, b = np.vstack([a, a[side] * m]), np.vstack([b, b[side] * m]); f = RBFInterpolator(a, b - a, kernel="linear", smoothing=1e-4)
    return lambda v: v + np.vstack([f(v[i:i + 40000]) for i in range(0, len(v), 40000)])

def edges(f):
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); return np.unique(np.sort(e, 1), axis=0)

def laplacian(n, f):
    e = edges(f); A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)); A = A + A.T; d = np.asarray(A.sum(1)).ravel(); return sp.eye(n) - sp.diags(1 / np.maximum(d, 1)) @ A

def wrap(v, f, solid, fixed=None, goals=None, stiff=(60, 30, 12, 5, 2, .8, .3), reach=.03, least=.3, skip=None, keep=None, loose=0):
    """Lay mesh (v, f) on a surface. fixed: (indices, places) that hold exactly;
    skip: vertices that only follow their neighbours. Displacements stay smooth,
    and less so every round, so shapes settle without folding."""
    n = len(v); L = laplacian(n, f); LL = (L.T @ L).tocsc(); x = v.copy(); base = v
    for k, s in enumerate(stiff):
        m = trimesh.Trimesh(x, f, process=False); normal = m.vertex_normals
        p, d, t = nearest(solid, x, 24); ok = (d < reach) & (np.einsum("ij,ij->i", solid.face_normals[t], normal) > least)
        if skip is not None: ok &= ~skip
        w = np.where(ok, 1.0 - loose, 0.0); rhs = w[:, None] * (p - base)
        if fixed is not None: w[fixed[0]] = 400; rhs[fixed[0]] = 400 * (fixed[1] - base[fixed[0]])
        if keep is not None: w = w + keep
        d_ = splu((sp.diags(w + 1e-6) + s * LL).tocsc()).solve(rhs); x = base + d_
    return x

def weld(v, f, tol=5):
    w, first, inv = np.unique(v.round(tol), axis=0, return_index=True, return_inverse=True); return w, inv.ravel()[f], first

def main(raw, work):
    raw, work = Path(raw), Path(work); hi = {"female": load(raw / "dec_body_f.glb"), "male": load(raw / "dec_people_body_m.glb")}; lo = load(raw / "dec_people_body_f_lp.glb")
    map_f, map_m = bend("female"), bend("male"); a, b = (np.array(PAIRS[w]) for w in ("female", "male"))
    for who, m in (("female", map_f), ("male", map_m)): np.savez(work / f"{who}_hi.npz", v=m(hi[who]["v"]), f=hi[who]["f"], uv=hi[who]["uv"]); hi[who]["base"].save(work / f"{who}_hi.png")
    v, f, _ = weld(lo["v"], lo["f"]); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    np.savez(work / "female_lo.npz", v=map_f(v), f=f)
    # Woman to man in Studio space through the same points, then onto his surface.
    c, d = a[:, 1], b[:, 1]; side = c[:, 2] > 0; mir = np.array([1, 1, -1]); c, d = np.vstack([c, c[side] * mir]), np.vstack([d, d[side] * mir]); g = RBFInterpolator(c, d - c, kernel="linear", smoothing=1e-4)
    x = map_f(v); x = x + g(x); him = np.load(work / "male_hi.npz"); solid = trimesh.Trimesh(him["v"], him["f"], process=False)
    y = wrap(x, f, solid); p, dist, _ = nearest(solid, y); print("man: distance to his surface, mean %.5f  worst %.4f" % (dist.mean(), dist.max())); np.savez(work / "male_lo.npz", v=y, f=f, start=x)

if __name__ == "__main__": main(*folders("raw", "build")[:2])
