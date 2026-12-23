#!/usr/bin/env python3
"""Fit a decoded Tripo garment to the shared body of people of one's own.

python tools/fit_wear.py <garment> <decoded.glb> [female|male]   (folder: PEOPLE_SOURCE)
The counterpart of fit_garment.py for clothes that leave skin bare or have a skirt:
it fits against the body in its base layer, not against the dressed Studio
characters, so these garments carry "person": true. Recipes are in the woman's
space; the man's fit is carried over by matching joints and then hugged and pushed
to his own body. Run people_covers.py and build_covers.gd afterwards.

y: (garment heights, body heights). s, sx: width and depth of what hangs freely.
hug: (body height, room) pairs; there the garment's outline becomes the body's plus
  that room. Between the first and the last pair it is interpolated, outside it fades.
dye: a new colour for the main cloth. rough: how matt the cloth is on average. metal: most of it.
arms: see raise_arms(). reach, sleeves, legs, leg_width, unseen, fine, flatten, tint: see fit_garment.py.
skirt: height where the cloth stops following the hips and hangs from both legs.
front: (low, high) of a buttoned front that gets a strip behind it. sit: height where the seated shape of trousers begins. pull: (height, width factor) for straps. thin: triangles to keep.
open: skin beside the neckline; people_covers.py leaves it whole along the rim. hide: what is covered for certain, for people_covers.py. bare: nothing hidden below it.
"""
import os, sys
from pathlib import Path
import numpy as np, trimesh
from PIL import Image
sys.path.insert(0, str(Path(__file__).parent))
import fit_garment as G
from fit_garment import AVATARS, OUT, HIS_Y, load, nearest
from people_thin import thin

SOURCE = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people"))
band = lambda lo, hi, z=.17: (lambda v: (v[:, 1] > lo) & (v[:, 1] < hi) & (np.abs(v[:, 2]) < z))
sleeved = lambda lo, hi=.79, cuff=.36: (lambda v: (v[:, 1] > lo) & (v[:, 1] < hi) & (np.abs(v[:, 2]) < .15) | (np.abs(v[:, 2]) > .11) & (np.abs(v[:, 2]) < cuff) & (v[:, 1] > .70))
THICK = ["wide_trousers", "cargo_trousers", "leather_trousers"]
FOOTED = dict(slot="bottom", legs=.455, gap=.004, sit=.52, unseen=.05, fine=2, thin=3000, hide=band(.068, .605))  # long trousers; his sit lower
RECIPES = {
    "cardigan": dict(slot="top", y=((0, .33, .39, .498), (.572, .700, .778, .838)), s=.62, x=-.014, reach=(.185, .122, .499, .376), sleeves=.72, neck_room=True, hug=((.585, .012), (.63, .020), (.68, .018), (.74, .010)), gap=.006, over=["tux_trousers"], rough=.95, metal=0, fine=2, dye=((214, 158, 164),), thin=3700, hide=sleeved(.60)),
    "flared_jeans": FOOTED | dict(y=((0, .34, .71, .998), (.028, .235, .452, .628)), s=.60, sx=.60, x=-.006, hug=((.49, .008), (.57, .006), (.618, .005)), rough=.85, metal=.2, thin=3200),
    "polo_shirt": dict(slot="top", y=((0, .10, .50, .625, .72, .822), (.522, .565, .700, .778, .812, .845)), s=.52, x=-.014, reach=(.235, .124, .499, .222), sleeves=.62, neck_room=True, hug=((.53, .010), (.57, .016), (.63, .028), (.68, .020), (.74, .010)), gap=.0055, over=THICK, rough=.92, metal=0, fine=2, hide=sleeved(.56, .785, .185)),
    "satin_skirt": dict(slot="bottom", y=((0, .72, .92, .998), (.150, .505, .600, .628)), s=.62, x=-.014, hug=((.50, .012), (.56, .007), (.622, .004)), gap=.004, skirt=.545, unseen=.08, fine=3, rough=.55, metal=0, flatten=.5, tint=(168, 74, 38), hide=band(.19, .61)),
    "overshirt": dict(slot="top", y=((0, .33, .405, .521), (.500, .705, .778, .850)), s=.76, x=-.016, reach=(.175, .122, .499, .376), sleeves=.90, neck_room=True, front=(.53, .77), hug=((.51, .014), (.57, .022), (.63, .038), (.68, .026), (.74, .012)), gap=.007, over=THICK, rough=.92, metal=0, fine=3, hide=sleeved(.55)),
    "sequin_dress": dict(slot="top", arms=((.155, .765), (.13, .69), (.165, .86), (.46, .34)), y=((0, .26, .48, .66, .765, .877), (.345, .510, .645, .722, .778, .822)), s=.66, x=-.014, reach=(.17, .112, .672, .376), sleeves=.80, hug=((.49, .009), (.56, .007), (.645, .005), (.72, .005)), gap=.0045, skirt=.53, fine=2, rough=.6, metal=0, sequins=lambda c: np.ones(c.shape[:2]), hide=sleeved(.52)),
    "tux_trousers": FOOTED | dict(y=((0, .64, .998), (.045, .452, .622)), s=.60, sx=.60, x=-.006, hug=((.53, .008), (.57, .006), (.612, .005)), rough=.80, metal=0, flatten=.35, tint=(40, 40, 44)),
    "corset_top": dict(slot="top", y=((0, .11, .42, .60, .70, .998), (.588, .604, .655, .722, .762, .840)), s=.36, x=-.012, hug=((.598, .007), (.64, .004), (.70, .004), (.755, .004)), pull=((.72, 1), (.765, .84), (.840, .56)), gap=.0045, rough=.70, metal=0, fine=1, open=True, straps=True, hide=band(.60, .72, .10)),
    # Party
    "slip_dress": dict(slot="top", gaps=.6, y=((0, .655, .90, .998), (.135, .640, .778, .838)), s=.80, x=-.015, hug=((.50, .012), (.57, .008), (.64, .005), (.70, .004), (.765, .004)), gap=.004, skirt=.545, unseen=.08, calm=(.60, .80), fine=3, open=True, straps=True, pull=((.70, 1), (.765, .82), (.838, .66)), rough=.56, metal=0, flatten=.6, tint=(222, 184, 128), hide=lambda v: band(.17, .60)(v) | band(.55, .74, .10)(v)),
    "satin_shirt": dict(slot="top", neck_room=True, front=(.53, .755), y=((0, .37, .43, .529), (.520, .712, .778, .848)), s=.74, x=-.016, reach=(.185, .120, .499, .376), sleeves=.80, hug=((.53, .010), (.57, .020), (.63, .036), (.68, .024), (.74, .010)), gap=.006, over=THICK, rough=.56, metal=0, flatten=.7, tint=(20, 104, 78), calm=(.53, .80), fine=3, hide=sleeved(.56)),
}

def person(who):
    b = np.load(SOURCE / "build" / f"body_{who}.npz"); g = load(AVATARS / f"{who}-avatar-mobile.glb")["g"]
    return dict(v=b["v"].astype(float), f=b["f"].astype(int), j=b["j"].astype(int), w=b["w"].astype(float), g=g)

def drop_inner(q, below=9, least=.10, patch=8, away=.17):
    """Leave only the outside layer: what cannot look out level with the ground lies inside."""
    m = trimesh.Trimesh(q["v"], q["f"], process=False); n, c = m.face_normals, m.triangles_center; turn = np.arctan2(n[:, 2], n[:, 0]); flat = np.hypot(n[:, 0], n[:, 2]) < .35; seen = np.zeros(len(c)); rays = 26
    for k in range(rays):
        a = turn + np.where(flat, np.pi, 1.35) * (2 * (k + .5) / rays - 1); e = (.18, 0, -.18)[k % 3]; d = np.column_stack([np.cos(a) * np.cos(e), np.full(len(a), np.sin(e)), np.sin(a) * np.cos(e)]); seen += ~m.ray.intersects_any(c + n * .0008, d)
    drop = (seen / rays < least) & (c[:, 1] < below) & (np.abs(c[:, 2]) < away); w, inv, _ = G.welded(q); adj = trimesh.Trimesh(w, inv[q["f"]], process=False).face_adjacency
    for side in (True, False):
        for part in trimesh.graph.connected_components(adj[(drop[adj] == side).all(1)], nodes=np.flatnonzero(drop == side)):
            if len(part) < patch: drop[part] = not side
    f = q["f"][~drop]; used, at = np.unique(f, return_inverse=True); print("  inside removed:", int(drop.sum())); q["f"] = at.reshape(-1, 3); q["v"], q["n"], q["uv"] = q["v"][used], q["n"][used], q["uv"][used]

def raise_arms(q, shoulder, pit, top, end):
    """Sleeves that arrive hanging are turned up to the sides. All four are (side, height) in the garment:
    the middle of the sleeve at the shoulder, the armpit, the shoulder's upper edge, the middle of the cuff."""
    v = q["v"]; P, A, T, E = (np.array(a, float) for a in (shoulder, pit, top, end)); d = E - P; d /= np.linalg.norm(d); b = d + [0, -1]; b /= np.linalg.norm(b); z, y = np.abs(v[:, 2]), v[:, 1]; p = np.column_stack([z, y])
    up = T - A; up /= np.linalg.norm(up); far = np.where(y < A[1], -(b[0] * (p[:, 1] - A[1]) - b[1] * (p[:, 0] - A[0])) * -1, (up[1] * (p[:, 0] - A[0]) - up[0] * (p[:, 1] - A[1]))); t = np.clip(far / .06 + .35, 0, 1); t = t * t * (3 - 2 * t)
    a = -np.arctan2(d[1], d[0]) * t; r = p - P; z2, y2 = P[0] + r[:, 0] * np.cos(a) - r[:, 1] * np.sin(a), P[1] + r[:, 0] * np.sin(a) + r[:, 1] * np.cos(a); v[:, 2] = np.where(v[:, 2] < 0, -1, 1) * z2; v[:, 1] = y2; print("  arms raised by %.0f degrees, span now %.3f" % (np.degrees(-np.arctan2(d[1], d[0])), z2.max()))

def lay_straps(q, body, h, room=.0035):
    """Straps lie on the shoulder instead of arching over it."""
    solid = trimesh.Trimesh(body["v"], body["f"], process=True); w, inv, _ = G.welded(q); p, d, t = nearest(solid, w); n = solid.face_normals[t]; up = np.clip((w[:, 1] - h(.782)) / .02, 0, 1)[:, None]
    x = w + up * (p + n * room - w); q["v"] = x[inv]

def underlay(q, body, lo, hi, room, half=.034):
    """A strip of the same cloth behind a buttoned front: nothing shows between two buttons."""
    c = body["v"][body["f"]].mean(1); on = (c[:, 0] > 0) & (np.abs(c[:, 2]) < half) & (c[:, 1] > lo) & (c[:, 1] < hi); f = body["f"][on]; used, at = np.unique(f, return_inverse=True); n = trimesh.Trimesh(body["v"], body["f"], process=False).vertex_normals[used]
    front = np.flatnonzero((np.abs(q["v"][:, 2]) < .06) & (q["v"][:, 0] > .02) & (q["v"][:, 1] > lo) & (q["v"][:, 1] < hi)); lum = G.sample(q["base"], q["uv"][front]).mean(1); uv = q["uv"][front[np.argsort(lum)[len(lum) // 3]]]
    k = len(q["v"]); q["v"] = np.vstack([q["v"], body["v"][used] + n * room]); q["n"] = np.vstack([q["n"], n]); q["uv"] = np.vstack([q["uv"], np.tile(uv, (len(used), 1))]); q["f"] = np.vstack([q["f"], at.reshape(-1, 3) + k]); print("  underlay", len(f), "triangles")

def patch_holes(q, h, most=.7):
    """Close what the removed inside left open in a skirt: every loop but the hem, the neck and the arms."""
    w, inv, loops = G.rims(q); first = np.full(len(w), -1); first[inv[::-1]] = np.arange(len(inv))[::-1]; made = []
    for loop, ring in loops:
        p = w[loop]; size = np.linalg.norm(p - np.roll(p, 1, 0), axis=1).sum(); y = p[:, 1].mean()
        side = np.abs(p[:, 2]).mean(); around = np.ptp(np.arctan2(p[:, 2], p[:, 0] + .012)) > 4.5 and side < .16
        if not ring or size > (most if y < h(.62) else .17) or side > .33 or y > h(.775) and side < .10 and around or around and y < h(.70): continue
        src = first[loop]; k = len(q["v"]); q["v"] = np.vstack([q["v"], p.mean(0)]); q["n"] = np.vstack([q["n"], q["n"][src].mean(0)]); q["uv"] = np.vstack([q["uv"], q["uv"][src[0]]])
        m = len(loop); add = np.arange(m) + k + 1; q["v"] = np.vstack([q["v"], p]); q["n"] = np.vstack([q["n"], q["n"][src]]); q["uv"] = np.vstack([q["uv"], np.tile(q["uv"][src[0]], (m, 1))])
        t = np.column_stack([np.full(m, k), add, np.roll(add, -1)]); c = np.cross(q["v"][t[:, 1]] - q["v"][t[:, 0]], q["v"][t[:, 2]] - q["v"][t[:, 0]]).sum(0); out = q["n"][src].mean(0)
        q["f"] = np.vstack([q["f"], t if c @ out > 0 else t[:, ::-1]]); made.append(round(size, 2))
    print("  patched", made)

def sequins(q, cell=7.0, seed=5, only=None):
    """Small round discs, each tilted its own way: bright and dull ones side by side."""
    base = np.asarray(q["base"]).astype(float); n = base.shape[0]; rng = np.random.default_rng(seed); m = int(n / cell); y, x = np.mgrid[0:n, 0:n] / cell; row = np.floor(y / .87).astype(int); xs = x + .5 * (row % 2); col = np.floor(xs).astype(int); dx, dy = xs - col - .5, y / .87 - row - .5
    tilt = rng.normal(0, 1, (m * 2 + 2, m + 3, 2)); shine = rng.random((m * 2 + 2, m + 3)); a = tilt[row % len(tilt), col % (m + 3)]; b = shine[row % len(shine), col % (m + 3)]; d = np.hypot(dx, dy); edge = np.clip((d - .40) / .12, 0, 1)
    lum = base.mean(2); mask = np.ones((n, n)) if only is None else np.clip((only(base) - .4) / .2, 0, 1)
    k = (.62 + .75 * b ** 2.2) * (1 - .55 * edge); q["base"] = Image.fromarray(np.clip(base * (1 + mask * (k - 1))[..., None], 0, 255).astype(np.uint8))
    nm = np.asarray(q["nm"]).astype(float) / 127.5 - 1; nm[..., 0] += mask * a[..., 0] * .22; nm[..., 1] += mask * a[..., 1] * .22; nm /= np.linalg.norm(nm, axis=2, keepdims=True) + 1e-9; q["nm"] = Image.fromarray(((nm * .5 + .5) * 255).astype(np.uint8))
    rm = np.asarray(q["rm"]).astype(float).copy(); rm[..., 1] = rm[..., 1] * (1 - mask) + mask * 255 * (.34 + .25 * edge); q["rm"] = Image.fromarray(rm.astype(np.uint8))

def dye(q, to, keep=(.45, .8), depth=.8):
    """A better colour for the main cloth; buttons and stitching keep theirs (as cloth.gdshader does)."""
    a = np.asarray(q["base"]).astype(float); lum = a.mean(2); on = lum > 12; c = np.median(a[on], 0); hue = np.linalg.norm(a / np.maximum(lum, 5)[..., None] - c / c.mean(), axis=2); m = 1 - np.clip((hue - keep[0]) / (keep[1] - keep[0]), 0, 1); k = (np.maximum(lum, 3) / c.mean()) ** depth; new = np.array(to, float) * k[..., None]; q["base"] = Image.fromarray(np.clip(a * (1 - m[..., None]) + new * m[..., None], 0, 255).astype(np.uint8))

def outline(v, ys, half, limit):
    """Front, back and side of a trunk at several heights."""
    rows = []
    for y in ys:
        p = v[(np.abs(v[:, 1] - y) < half) & (np.abs(v[:, 2]) < limit(y))]
        rows.append([np.percentile(p[:, 0], 99), np.percentile(p[:, 0], 1), np.percentile(np.abs(p[:, 2]), 99)] if len(p) > 5 else [np.nan] * 3)
    a = np.array(rows)
    for k in range(3): ok = ~np.isnan(a[:, k]); a[:, k] = np.interp(ys, ys[ok], a[ok, k])
    return a

def hug(q, body, pairs, h, sleeves):
    """Scale every height of the garment so that its outline is the body's plus some room."""
    from scipy.ndimage import gaussian_filter1d
    at, room = np.array([h(a) for a, _ in pairs]), np.array([r for _, r in pairs], float); ys = np.linspace(at[0], at[-1], 28)
    pit = lambda y: np.interp(y, [h(.70), h(.745)], [.17, .108])
    mine = outline(q["v"], ys, .010, pit if sleeves else (lambda y: .3)); goal = outline(body["v"], ys, .010, pit)
    r = np.interp(ys, at, room); goal = goal + np.column_stack([r, -r, r]); mine, goal = (gaussian_filter1d(a, 1.5, axis=0, mode="nearest") for a in (mine, goal))
    v = q["v"]; y = np.clip(v[:, 1], ys[0], ys[-1]); t = np.clip(1 - (ys[0] - v[:, 1]) / .22, 0, 1) ** 2 if pairs[0][0] > .3 else np.ones(len(v))
    if sleeves: t = t * np.clip((.150 - np.abs(v[:, 2])) / .045, 0, 1)
    M, W = (np.column_stack([np.interp(y, ys, a[:, k]) for k in range(3)]) for a in (mine, goal))
    mid, to = (M[:, 0] + M[:, 1]) / 2, (W[:, 0] + W[:, 1]) / 2
    x = to + (v[:, 0] - mid) * (W[:, 0] - W[:, 1]) / np.maximum(M[:, 0] - M[:, 1], .02); z = v[:, 2] * W[:, 2] / np.maximum(M[:, 2], .02)
    v[:, 0] += t * (x - v[:, 0]); v[:, 2] += t * (z - v[:, 2])

def hang(q, body, top, h):
    """A skirt hangs from the hips, below that from both thighs, below the knees from both shins."""
    names = [body["g"].j["nodes"][i]["name"] for i in body["g"].j["skins"][0]["joints"]]; b = lambda n: names.index("mixamorig:" + n); y, z = q["v"][:, 1], q["v"][:, 2]
    ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1)); down = ease((h(top) - y) / .10); right = 1 / (1 + np.exp(-z / np.where(q["v"][:, 0] > 0, .016, .024))); shin = ease((h(.335) - y) / .07)
    W = np.zeros((len(y), len(names))); np.add.at(W, (np.arange(len(y))[:, None], q["j"]), q["w"]); S = np.zeros_like(W)
    for side, part in (("Right", right), ("Left", 1 - right)): S[:, b(side + "UpLeg")] = part * (1 - shin); S[:, b(side + "Leg")] = part * shin
    W = W * (1 - down)[:, None] + S * down[:, None]; j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); q["j"], q["w"] = j, w / w.sum(1, keepdims=True)

def lap(q, body, h, room=.35):
    """The seated shape of a skirt. Both legs together are one smooth tube that turns at
    the hip and at the knee; every point goes to its own height and side on that tube."""
    from scipy.ndimage import gaussian_filter1d
    from scipy.spatial import ConvexHull
    g = body["g"]; S = G.pose(g, "sit"); skin = lambda j, w: np.einsum("nk,nkij->nij", w / w.sum(1, keepdims=True), S[j]); app = lambda M, v: np.einsum("nij,nj->ni", M[:, :3, :3], v) + M[:, :3, 3]
    B = app(skin(body["j"], body["w"]), body["v"]); v = body["v"]; leg = (v[:, 1] < h(.55)) & (np.abs(v[:, 2]) < .17); M = skin(q["j"], q["w"]); X = app(M, q["v"])
    names = [g.j["nodes"][i]["name"] for i in g.j["skins"][0]["joints"]]; J = np.linalg.inv(g.acc(g.j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :, 3]
    at = lambda n, T: np.mean([(T[names.index("mixamorig:" + s + n)] @ J[names.index("mixamorig:" + s + n)])[:3] for s in ("Left", "Right")], 0); still = np.tile(np.eye(4), (len(names), 1, 1))
    hip, knee, foot = (at(n, S) for n in ("UpLeg", "Leg", "Foot")); hip0, knee0 = at("UpLeg", still)[1], at("Leg", still)[1]; way = lambda a, b: np.arctan2(*(b - a)[[1, 0]])
    n = 60; s = np.linspace(-.06, .50, n); one, two = way(hip, knee), way(knee, foot); long = np.linalg.norm(knee - hip); a = np.where(s < 0, -np.pi / 2 + (one + np.pi / 2) * .5, np.where(s < long, one, two)); a = gaussian_filter1d(a, 2.6, mode="nearest"); step = s[1] - s[0]
    d = np.column_stack([np.cos(a), np.sin(a), 0 * a]); P = np.cumsum(d * step, 0); k0 = int(np.argmin(np.abs(s))); P = P - P[k0] + hip; k1 = int(np.argmin(np.abs(s - long))); t = np.clip((s - 0) / long, 0, 1)[:, None]; P = P + t * (knee - P[k1]); u = np.column_stack([-d[:, 1], d[:, 0], 0 * a])
    ang = np.linspace(-np.pi, np.pi, 48, endpoint=False); ray = np.column_stack([np.cos(ang), np.sin(ang)]); R = np.full((n, 48), np.nan)
    for i in range(n):
        o = B[leg] - P[i]; near = (np.abs(o @ d[i]) < .014) & (np.abs(o @ u[i]) < .11); c = np.column_stack([o[near] @ u[i], o[near][:, 2]])
        if len(c) < 8 or s[i] < .03: continue
        c = c[ConvexHull(c).vertices]; m = np.roll(c, -1, 0) - c; den = ray[:, None, 0] * m[None, :, 1] - ray[:, None, 1] * m[None, :, 0]; r = (c[None, :, 0] * m[None, :, 1] - c[None, :, 1] * m[None, :, 0]) / np.where(np.abs(den) < 1e-9, 1e-9, den); e = (c[None, :, 0] * ray[:, None, 1] - c[None, :, 1] * ray[:, None, 0]) / np.where(np.abs(den) < 1e-9, 1e-9, den); R[i] = np.where((e >= -1e-6) & (e <= 1 + 1e-6) & (r > 0), r, 0).max(1)
    for k in range(48): ok = ~np.isnan(R[:, k]); R[:, k] = np.interp(s, s[ok], R[ok, k])
    R = gaussian_filter1d(gaussian_filter1d(R, 1.6, axis=0, mode="nearest"), 1.2, axis=1, mode="wrap")
    # The knees stand out where the tube turns: widen it wherever a leg still looks through.
    W = B[leg]; far = np.linalg.norm(W[:, None] - P[None], axis=2) + 9 * (s < 0); i = far.argmin(1); o = W - P[i]; c = np.column_stack([(o * u[i]).sum(1), o[:, 2]]); k = np.round((np.arctan2(c[:, 1], c[:, 0]) + np.pi) / (2 * np.pi) * 48).astype(int) % 48; top_ = np.zeros_like(R); np.maximum.at(top_, (i, k), np.hypot(*c.T))
    from scipy.ndimage import maximum_filter
    more = np.maximum(maximum_filter(top_, size=(3, 3), mode=("nearest", "wrap")) - R, 0); more = np.maximum(more, gaussian_filter1d(gaussian_filter1d(maximum_filter(more, size=(3, 3), mode=("nearest", "wrap")), 1.5, axis=0, mode="nearest"), 1.5, axis=1, mode="wrap")); print("  knees need up to %.3f" % more.max()); R = R + np.minimum(more, .04)
    # Where every point stands now: how far down, on which side, and how far from the legs.
    down = hip0 - q["v"][:, 1]; stand = np.column_stack([q["v"][:, 0] - np.interp(q["v"][:, 1], [foot[1] * 0 + h(.05), knee0, hip0], [-.018, -.010, -.012]), q["v"][:, 2]]); th = np.arctan2(stand[:, 1], stand[:, 0]); rad = np.hypot(*stand.T)
    from scipy.interpolate import RegularGridInterpolator
    wrap = np.concatenate([ang, [np.pi]]); tube = RegularGridInterpolator((s, wrap), np.column_stack([R, R[:, :1]])); lo = np.clip(down, s[0], s[-1]); base = tube(np.column_stack([lo, th]))
    v0 = v[leg]; rings = []
    for y in np.linspace(h(.05), h(.55), 26):
        c = v0[np.abs(v0[:, 1] - y) < .012]; b = np.arctan2(c[:, 2], c[:, 0] + .012); r = np.hypot(c[:, 0] + .012, c[:, 2]); rings.append([max(r[np.abs((b - x + np.pi) % (2 * np.pi) - np.pi) < .30].max(initial=0), .03) for x in wrap])
    own = RegularGridInterpolator((np.linspace(h(.05), h(.55), 26), wrap), np.array(rings))(np.column_stack([np.clip(q["v"][:, 1], h(.05), h(.55)), th])); free = np.maximum(rad - own, 0)
    r = base + .008 + room * np.minimum(free, .05) * np.where(np.cos(th) > -.2, 1, .3); r = np.where(np.cos(th) < 0, np.minimum(r, base + .010), r)
    ip = lambda A: np.column_stack([np.interp(lo, s, A[:, k]) for k in range(3)]); goal = ip(P) + ip(u) * (r * np.cos(th))[:, None]; goal[:, 2] += r * np.sin(th)
    t = np.clip((down - .005) / .075, 0, 1); t = (t * t * (3 - 2 * t))[:, None]; w, inv, f = G.welded(q); mv = (goal - X) * t
    # Even out what is left of the old folds.
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.unique(np.vstack([e, e[:, ::-1]]), axis=0); deg = np.maximum(np.bincount(e[:, 0], minlength=len(w)), 1); cnt = np.bincount(inv, minlength=len(w)); mean = lambda a: np.column_stack([np.bincount(e[:, 0], a[e[:, 1], k], len(w)) for k in range(3)]) / deg[:, None]
    g_ = np.column_stack([np.bincount(inv, (X + mv)[:, k], len(w)) for k in range(3)]) / cnt[:, None]; tt = (np.bincount(inv, t[:, 0], len(w)) / cnt)[:, None]
    legs = trimesh.Trimesh(B, body["f"][leg[body["f"]].all(1)], process=True)
    for k in range(10):  # smooth, but never into a leg
        if k < 5: g_ = g_ + .4 * tt * (mean(g_) - g_)
        p, dist, near = nearest(legs, g_); side = np.einsum("ij,ij->i", g_ - p, legs.face_normals[near]); need = np.where((dist < .05) & (side < .006), .006 - side, 0)[:, None]; g_ = g_ + np.minimum(tt * 1.5, 1) * need * legs.face_normals[near]
    q["sit"] = np.einsum("nij,nj->ni", np.linalg.inv(M[:, :3, :3]), g_[inv] - X); print("  lap moves up to %.3f" % np.linalg.norm(q["sit"], axis=1).max())

def main(name, source, who="female"):
    him = who == "male"; r = dict(RECIPES[name]); r |= r.get("him", {}) if him else {}; h = (lambda y: float(np.interp(y, *HIS_Y))) if him else (lambda y: y)
    her, body = person("female"), person(who); q = load(source); whole = q["uv"], q["f"]; print(name, who, "arrives", q["v"].min(0).round(3), q["v"].max(0).round(3), len(q["f"]))
    if "cut" in r: q["f"] = q["f"][(np.abs(q["v"][q["f"]][..., 2]) < r["cut"]).all(1)]
    if "keep" in r: q["f"] = q["f"][r["keep"](q["v"][q["f"]].mean(1))]
    if "arms" in r: raise_arms(q, *r["arms"])
    G.drop_unseen(q, r.get("unseen", .10)); top = r["slot"] == "top"
    p = r | dict(sy=1, y0=0); G.place(q, {k: v for k, v in p.items() if k != "ymap"}); q["v"][:, 1] = np.interp(q["v"][:, 1], *r["y"])
    G.onto_limbs(q, r, her)
    if "hug" in r: hug(q, her, r["hug"], lambda y: y, "reach" in r)
    if "pull" in r:  # straps and shoulders: narrower or wider by height
        k = np.interp(q["v"][:, 1], *zip(*r["pull"])); q["v"][:, 2] *= k
    if "straps" in r: G.drop_lining(q, trimesh.Trimesh(her["v"], her["f"], process=True), .85, 20)
    drop_inner(q, r.get("inner", 9))
    if him:
        q["v"] = G.to_him(q["v"], r)
        if r["slot"] == "bottom": q["v"][:, 1] = np.interp(q["v"][:, 1], *G.WAIST)
        if "hug" in r: hug(q, body, r.get("his_hug", r["hug"]), h, "reach" in r)
    if him and r.get("neck_room"): G.neck_room(q, body, h(.79))
    solid = trimesh.Trimesh(body["v"], body["f"], process=True); layers = []
    for under in r.get("over", []):
        u = load(OUT / f"{who}_{under}.glb"); lift = trimesh.Trimesh(u["v"], u["f"], process=False); lift = trimesh.Trimesh(lift.vertices + lift.vertex_normals * .010, u["f"], process=True); layers.append(lift)
    def push():
        G.push_out(q, solid, r.get("gap", .005), 25, None, nearest)
        for lift in layers: G.push_out(q, lift, .002, 25, None, nearest)
    G.close_gaps(q, r.get("gaps", .12), within=(h(.16), h(.77)))
    G.drop_scraps(q, 1, 25)
    if top or "skirt" in r: patch_holes(q, h)
    for _ in range(2): push()
    G.ease_folds(q, push, r.get("fine", 2))
    if "calm" in r:  # folds that did not survive the fitting; they stay in the relief
        lo, hi = map(h, r["calm"]); G.calm(q, lambda w: np.clip((w[:, 1] - lo) / .02, 0, 1) * np.clip((hi - w[:, 1]) / .02, 0, 1), r.get("calmer", 12)); push()
    if top and "reach" in r:
        G.calm_collar(q, h(.68)); cuff = r["reach"][3]
        if cuff > .30: G.round_cuffs(q, body, .3685 if him else .376)
        else:  # short sleeves end in one line
            p = q["v"]; end = np.abs(p[:, 2]).max() - .05
            for sd in (1, -1): on = p[:, 2] * sd > end; mid = (p[on][:, :2].min(0) + p[on][:, :2].max(0)) / 2; p[:, 2] += sd * G.level(q, p[:, 2] * sd, on, np.arctan2(p[:, 1] - mid[1], p[:, 0] - mid[0]), 40, 5, .03)
    if "straps" in r: lay_straps(q, body, h)
    G.drop_scraps(q, 1, 25)
    if top or "skirt" in r: patch_holes(q, h)
    G.even_rims(q)
    if r["slot"] == "bottom" and "skirt" not in r:  # hems of trouser legs without teeth
        low = q["v"][:, 1].min() + .05
        for sd in (1, -1):
            p = q["v"]; on = (p[:, 2] * sd > 0) & (p[:, 1] < low); mid = (p[on].min(0) + p[on].max(0)) / 2; p[:, 1] -= G.level(q, -p[:, 1], on, np.arctan2(p[:, 2] - mid[2], p[:, 0] - mid[0]), 36, 4, .03)
    G.push_faces(q, solid, .003, -1)
    if "front" in r: underlay(q, body, *map(h, r["front"]), r.get("gap", .005) * .6)
    if "flatten" in r: q["base"] = G.flatten(q["base"], r["flatten"], r.get("tint"))
    if "dye" in r: dye(q, *r["dye"])
    G.smooth_normals(q); q["base"] = G.pad(q["base"], *whole)
    G.weights(q, body, np.ones(len(body["f"]), bool), len(body["g"].j["skins"][0]["joints"]), None, h, "reach" in r)
    if "skirt" in r: hang(q, body, r["skirt"], h)
    q["f"] = thin(q["v"], q["f"], r.get("thin", 3400), None, .0016)
    if "skirt" in r: lap(q, body, h)
    elif "sit" in r: G.seated(q, body, h(r["sit"]), h(.30), .008)
    rm = np.asarray(q["rm"]).copy(); a = rm[..., 1].astype(float); seen = a > 0; rm[..., 1] = np.clip((a - np.median(a[seen])) * .6 + 255 * r.get("rough", .8), 40, 255)  # the sheen the cloth should have, with its own variation
    if "metal" in r: rm[..., 2] = np.minimum(rm[..., 2], int(255 * r["metal"]))
    q["rm"] = Image.fromarray(rm)
    if "sequins" in r: sequins(q, only=r["sequins"])
    G.save(q, body, OUT / f"{who}_{name}.glb"); print("  saved", len(q["v"]), "points", len(q["f"]), "triangles, heights", q["v"][:, 1].min().round(3), q["v"][:, 1].max().round(3))

if __name__ == "__main__": main(*sys.argv[1:4])
