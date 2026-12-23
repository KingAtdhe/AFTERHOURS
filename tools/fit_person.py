#!/usr/bin/env python3
"""Fit a decoded Tripo garment to the shared bodies of people of one's own.

python tools/fit_person.py <garment> [<decoded.glb>] [female male]
The counterpart of fit_garment.py for bodies without modelled-in clothes, so bare
arms, skirts and gowns are possible. Recipes are written in the woman's space
(height about 1, +X is the front). The man gets the same placed garment, carried
over point by point: his body has the same points as hers in other places.
Afterwards: people_covers.py, build_covers.gd, optimise_assets.py, import.
Needs the folder PEOPLE_SOURCE, see people_fit.py.
"""
import json, sys
from pathlib import Path
import bpy  # people_clothes needs it, and it must come before numpy
import numpy as np, trimesh
from scipy.spatial import ConvexHull, cKDTree
sys.path.insert(0, str(Path(__file__).parent))
import fit_garment as G
from fit_garment import load, nearest, HIS_Y, OUT
from person_recipes import RECIPES, SOURCES

# The trousers with the widest waists: tops worn over them are kept outside all of these.
UNDER = ("wide_trousers", "cargo_trousers", "straight_jeans", "leather_trousers", "joggers")
ease = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))

def bodies():
    from people_clothes import person
    from people_fit import SOURCE
    return {who: person(SOURCE / "build", who) for who in ("female", "male")}

def profile(q):
    """The outline of a garment by height, to write a recipe from."""
    v = q["v"]; print("  size x %.3f y %.3f z %.3f" % tuple(np.ptp(v, axis=0)), "triangles", len(q["f"]))
    for y in np.linspace(v[:, 1].min(), v[:, 1].max(), 15):
        n = v[np.abs(v[:, 1] - y) < .02 * np.ptp(v[:, 1])]
        if len(n): print("  y %.3f  x %.3f..%.3f  z %.3f" % (y, n[:, 0].min(), n[:, 0].max(), np.abs(n[:, 2]).max()))

def carry_to(q, frm, to, k=48):
    """Move the garment as the skin beneath it moves from one body to the other."""
    move = to - frm; d, i = cKDTree(frm).query(q["v"], k); s = np.maximum(d[:, :1] * .55, .012)
    w = np.exp(-((d - d[:, :1]) / s) ** 2); q["v"] = q["v"] + (w[..., None] * move[i]).sum(1) / w.sum(1, keepdims=True)


def seat(q, p, who, top, gap=.007, slack=.10, shape="sit"):
    """The seated shape of anything skirt-like, short or down to the floor: rings of
    cloth follow the way from the hips over the knees to the feet and lie round both legs."""
    h = (lambda y: float(np.interp(y, *HIS_Y))) if who == "male" else (lambda y: y)
    names = [p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]; ground = shape == "ground"
    if ground:  # written by tools/dump_pose.gd
        rows = json.loads((Path(__file__).parent / "ground_pose.json").read_text())[who]; S = np.array([np.vstack([np.reshape(rows[n.split(":")[-1]], (3, 4)), [0, 0, 0, 1]]) for n in names])
    else:
        S = G.pose(p["g"], "sit")
    skin = lambda j, w: np.einsum("nk,nkij->nij", w / w.sum(1, keepdims=True), S[j]); app = lambda M, v: np.einsum("nij,nj->ni", M[:, :3, :3], v) + M[:, :3, 3]
    b = p["body"]; B = app(skin(b["j"], b["w"]), b["v"]); M = skin(q["j"], q["w"]); v = q["v"]; X = app(M, v)
    J = np.linalg.inv(p["g"].acc(p["g"].j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :, 3]
    at = lambda n: ((S[names.index("mixamorig:Left" + n)] @ J[names.index("mixamorig:Left" + n)])[:3] + (S[names.index("mixamorig:Right" + n)] @ J[names.index("mixamorig:Right" + n)])[:3]) / 2 * [1, 1, 0]
    hip, knee, foot = at("UpLeg"), at("Leg"), at("Foot"); one, two = np.linalg.norm(knee - hip), np.linalg.norm(foot - knee); s = np.clip(h(top) - v[:, 1], 0, None) * 1.0
    a1, a2 = np.arctan2((knee - hip)[1], (knee - hip)[0]), np.arctan2((foot - knee)[1], (foot - knee)[0]); bend = .055
    n = 140; S_ = np.linspace(0, max(s.max(), .05) + .02, n); turn = a1 + (a2 - a1) * ease((S_ - one + bend * .3) / bend); step = S_[1] - S_[0]; way = np.vstack([hip, hip + np.cumsum(np.column_stack([np.cos(turn), np.sin(turn), 0 * turn])[:-1] * step, 0)])
    legs = (np.abs(b["v"][:, 2]) < .17) & (b["v"][:, 1] < h(.53)); L = B[legs]; rest = b["v"][legs][:, 1]; floor = B[:, 1].min() + .002; angle = np.arctan2(v[:, 2], v[:, 0] + .012); A = np.linspace(-np.pi, np.pi, 73); table = np.zeros((n, 73))
    for i in range(n):
        d = np.array([np.cos(turn[i]), np.sin(turn[i]), 0]); up = np.array([-d[1], d[0], 0]); rel = L - way[i]; on = np.abs(rel @ d) < .016; on &= np.linalg.norm(rel[:, :2], axis=1) < .12; on = on & (rest > h(.27)) if S_[i] < one - .02 else on & (rest < h(.34)) if S_[i] > one + .05 else on
        if on.sum() < 8: table[i] = table[i - 1] if i else .06; continue
        P = np.column_stack([rel[on] @ up, rel[on][:, 2]]); P = P[ConvexHull(P).vertices]; D = np.column_stack([np.cos(A), np.sin(A)]); r = np.full(73, 1e9); nx = np.roll(P, -1, 0)
        for e0, e1 in zip(P, nx):  # distance to the hull along each direction
            m = np.array([(e1 - e0)[1], -(e1 - e0)[0]]); m /= np.linalg.norm(m) + 1e-12; c = m @ e0
            if c < 0: m, c = -m, -c
            t = D @ m; r = np.where(t > 1e-6, np.minimum(r, c / np.maximum(t, 1e-6)), r)
        table[i] = np.minimum(r, .16)
    from scipy.ndimage import gaussian_filter1d as gf
    table = gf(gf(table, 2.0, axis=0, mode="nearest"), 1.0, axis=1, mode="wrap") + gap
    from scipy.ndimage import map_coordinates
    # The front takes the short way at the hips and the long way over the knees, the back the other way round.
    c = np.cos(angle); s = s + .070 * c * ease(s / .12); over_ = np.clip(s - one + bend * .5, 0, None); way_ = np.maximum(bend + .055 * c, .012); s = np.where(over_ > 0, one - bend * .5 + np.where(over_ < way_, over_ * bend / way_, over_ - way_ + bend), s)
    r = map_coordinates(table, [s / step, (angle + np.pi) / (2 * np.pi) * 72], order=1, mode="nearest"); mine = np.hypot(v[:, 0] + .012, v[:, 2]); body_r = np.interp(s, S_, table.mean(1)); r = r + np.maximum(mine - np.maximum(r, body_r), 0) * slack * 4 * ease((s - one) / .1) + np.maximum(mine - r, 0) * slack
    T = np.interp(s, S_, turn); C = np.column_stack([np.interp(s, S_, way[:, 0]), np.interp(s, S_, way[:, 1]), 0 * s]); up = np.column_stack([-np.sin(T), np.cos(T), 0 * T]); goal = C + up * (r * np.cos(angle))[:, None]; goal[:, 2] += r * np.sin(angle)
    k = ease(s / .10)[:, None]; goal = X * (1 - k) + goal * k
    w, inv, f = G.welded(q); g = np.zeros((len(w), 3)); c = np.bincount(inv, minlength=len(w))[:, None]; np.add.at(g, inv, goal); g /= c; keep = np.zeros(len(w)); np.maximum.at(keep, inv, k[:, 0])
    e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]]); deg = np.maximum(np.bincount(e[:, 0], minlength=len(w)), 1); mean = lambda a: np.column_stack([np.bincount(e[:, 0], a[e[:, 1], i], len(w)) for i in range(3)]) / deg[:, None]
    solid = trimesh.Trimesh(B, b["f"][(b["v"][b["f"]][..., 1] < h(top) + .03).all(1) & (np.abs(b["v"][b["f"]][..., 2]) < .17).all(1)], process=True)
    for _ in range(8):
        g = g + .45 * keep[:, None] * (mean(g) - g); c_, d_, t = nearest(solid, g); m = solid.face_normals[t]; out = ((g - c_) * m).sum(1); g += m * (np.where((d_ < .03) & (out < gap * .7), gap * .7 - out, 0) * keep)[:, None]
        if ground: g[:, 1] = np.where(keep > 0, np.maximum(g[:, 1], floor), g[:, 1])
    d = np.einsum("nij,nj->ni", np.linalg.inv(M[:, :3, :3]), g[inv] - X); q[shape] = d; print("  seat moves up to %.3f" % np.linalg.norm(d, axis=1).max())

def drape(q, p, who, top, split=.030):
    """A closed skirt hangs from both thighs, with a soft change from one to the other."""
    names = [p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]; W = np.zeros((len(q["v"]), len(names))); np.add.at(W, (np.arange(len(W))[:, None], q["j"]), q["w"]); t = ease((top - q["v"][:, 1]) / .10); right = 1 / (1 + np.exp(-q["v"][:, 2] / split)); k = np.where(q["v"][:, 0] > 0, 1, .92) * t; S = np.zeros_like(W)
    for n, a in (("Hips", 1 - k), ("RightUpLeg", k * right), ("LeftUpLeg", k * (1 - right))): S[:, names.index("mixamorig:" + n)] = a
    W = W * (1 - t)[:, None] + S * t[:, None]; j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); q["j"], q["w"] = j, w / w.sum(1, keepdims=True)

def hug(q, solid, h, most=.007):
    """The arms hang down in the game while clothes are fitted with arms held out: cloth
    standing off the top of the shoulder would become a pad on the outside of the arm."""
    w, inv, _ = G.welded(q); p, d, t = nearest(solid, w); z = np.abs(w[:, 2]); up = np.einsum("ij,ij->i", solid.face_normals[t], [[0, 1., 0]] * len(w)); k = ease((z - .080) / .03) * ease((.29 - z) / .08) * ease((up + .1) / .5) * (w[:, 1] > h(.74))
    to = np.minimum(d, most + (d - most).clip(0) * .15); q["v"] = (w + (p - w) * (k * (1 - to / np.maximum(d, 1e-6)))[:, None])[inv]

def outline(who, names, top=.625, bands=60, sectors=48):
    """How far the clothes worn beneath reach from the middle of the trunk, by height and direction."""
    from scipy.ndimage import gaussian_filter, maximum_filter
    table = np.zeros((bands, sectors)); low = .40
    for n in names:
        u = load(OUT / f"{who}_{n}.glb"); t = u["v"][u["f"]]; w = np.random.default_rng(1).dirichlet((1, 1, 1), 24); v = np.vstack([u["v"], np.einsum("bk,tkx->tbx", w, t).reshape(-1, 3)]); on = (v[:, 1] > low) & (v[:, 1] < top); v = v[on]
        np.maximum.at(table, (((v[:, 1] - low) / (top - low) * bands).astype(int).clip(0, bands - 1), ((np.arctan2(v[:, 2], v[:, 0] + .012) / (2 * np.pi)) % 1 * sectors).astype(int) % sectors), np.hypot(v[:, 0] + .012, v[:, 2]))
    table = maximum_filter(table, (3, 3), mode=("nearest", "wrap")); return gaussian_filter(table, (1, .7), mode=("nearest", "wrap")), low, top

def outside(q, table, room=.004):
    """Every point of a top at least this far out, over any of those clothes."""
    from scipy.ndimage import map_coordinates
    T, low, top = table; v = q["v"]; r = np.hypot(v[:, 0] + .012, v[:, 2]); at = [(v[:, 1] - low) / (top - low) * len(T) - .5, (np.arctan2(v[:, 2], v[:, 0] + .012) / (2 * np.pi)) % 1 * T.shape[1] - .5]
    need = np.maximum(map_coordinates(np.pad(T, ((0, 0), (1, 1)), "wrap"), [at[0], at[1] + 1], order=1, mode="nearest") + room - r, 0) * ease((top + .015 - v[:, 1]) / .035) * (np.abs(v[:, 2]) < .18) * (v[:, 1] > low)
    k = (1 + need / np.maximum(r, 1e-6)); v[:, 0] = (v[:, 0] + .012) * k - .012; v[:, 2] *= k

def unseen(q, least, rays=48, patch=6):
    """Like fit_garment.drop_unseen, but whichever way a triangle was generated to face."""
    m = trimesh.Trimesh(q["v"], q["f"], process=False); n, c = m.face_normals, m.triangles_center; most = np.zeros(len(c)); rng = np.random.default_rng(3)
    for side in (1, -1):
        N = n * side; a = np.cross(N, np.where(np.abs(N[:, :1]) > .8, [0, 1., 0], [1., 0, 0])); a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9; b = np.cross(N, a); seen = np.zeros(len(c))
        for k in range(rays):
            s, t = np.sqrt((k + .5) / rays), k * 2.39996 + rng.random(); seen += ~m.ray.intersects_any(c + N * .0006, a * s * np.cos(t) + b * s * np.sin(t) + N * np.sqrt(1 - s * s))
        most = np.maximum(most, seen / rays)
    drop = most < least; _, inv, _ = G.welded(q); adj = trimesh.Trimesh(np.zeros((inv.max() + 1, 3)), inv[q["f"]], process=False).face_adjacency
    for part in trimesh.graph.connected_components(adj[drop[adj].all(1)], nodes=np.flatnonzero(drop)):
        if len(part) < patch: drop[part] = False
    q["f"] = q["f"][~drop]; print("  unseen removed:", int(drop.sum()))

def one_skin(q, solid, reach=.035):
    """What lies wholly behind another layer goes (lining, folded low-poly leftovers), and
    a single layer that faces inwards is turned round."""
    m = trimesh.Trimesh(q["v"], q["f"], process=False); c, n = m.triangles_center, m.face_normals; _, _, t = nearest(solid, c); out = solid.face_normals[t]; T = m.triangles; top = c[:, 1] > solid.bounds[1][1] - .03; behind = np.ones(len(c), bool)
    for b in ([1/3, 1/3, 1/3], [.8, .1, .1], [.1, .8, .1], [.1, .1, .8]):
        o = np.einsum("j,ijk->ik", np.array(b), T); hit = np.zeros(len(c), bool); loc, ray, _ = m.ray.intersects_location(o + out * .0004, out, multiple_hits=False); hit[ray] = (np.linalg.norm(loc - o[ray], axis=1) < reach) & ((loc[:, 2] * o[ray][:, 2] > 0) | (o[ray][:, 1] > .50)); behind &= hit  # the other trouser leg is not a layer of this one
    drop = behind & ~top; turn = ((n * out).sum(1) < -.2) & ~drop & ~top; q["f"][turn] = q["f"][turn][:, ::-1]; q["f"] = q["f"][~drop]; print("  inner faces: %d gone, %d turned" % (drop.sum(), turn.sum()))

def tube(p, who, top=.585):
    """The body for a skirt: one smooth surface round both legs below the hips, so that
    'outside' never means the gap between the thighs."""
    h = (lambda y: float(np.interp(y, *HIS_Y))) if who == "male" else (lambda y: y); v = p["v"]; ys = np.linspace(h(top), .0, 44); A = np.linspace(-np.pi, np.pi, 64, endpoint=False); D = np.column_stack([np.cos(A), np.sin(A)]); R = []
    for y in ys:
        P = v[(np.abs(v[:, 1] - max(y, h(.09))) < .010) & (np.abs(v[:, 2]) < .165)][:, [0, 2]] + [.012, 0]; P = P[ConvexHull(P).vertices]; r = np.full(64, 1e9)
        for a, b in zip(P, np.roll(P, -1, 0)):
            m = np.array([(b - a)[1], -(b - a)[0]]); m /= np.linalg.norm(m) + 1e-12; c = m @ a; m, c = (m, c) if c > 0 else (-m, -c); t = D @ m; r = np.where(t > 1e-6, np.minimum(r, c / np.maximum(t, 1e-6)), r)
        R.append(np.minimum(r, .16))
    from scipy.ndimage import gaussian_filter
    R = np.array(R); R = np.maximum(R, gaussian_filter(R, (1.5, 1), mode=("nearest", "wrap"))) + .002; V = np.stack([-.012 + R * D[:, 0], np.repeat(ys[:, None], 64, 1), R * D[:, 1]], -1).reshape(-1, 3); i = np.arange(len(V)).reshape(R.shape); n = np.roll(i, -1, 1); f = np.vstack([np.stack([i[:-1], n[:-1], i[1:]], -1).reshape(-1, 3), np.stack([n[:-1], n[1:], i[1:]], -1).reshape(-1, 3)])
    g = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]); f = f[:, ::-1] if (g[:, [0, 2]] * (V[f].mean(1) + [.012, 0, 0])[:, [0, 2]]).sum() < 0 else f; keep = (v[p["f"]][..., 1] > h(top) - .004).all(1) | (np.abs(v[p["f"]][..., 2]) > .17).all(1)
    return trimesh.Trimesh(np.vstack([v, V]), np.vstack([p["f"][keep], f + len(v)]), process=False)

def reweave(q, raw, r, legs, axis=-.012, sides=80, size=1024):
    """Generated skirts are torn double layers. Look at the placed garment from all round and
    weave one clean surface with even rows through what is seen; colour, relief and folds
    are baked onto it. q keeps the part above r["cut"], raw is the whole garment."""
    from scipy.ndimage import gaussian_filter1d as gf, map_coordinates, distance_transform_edt
    from people_clothes import cut
    m = trimesh.Trimesh(raw["v"], raw["f"], process=False); lo, hi = m.bounds[0][1], m.bounds[1][1]; seam = r.get("cut"); top = seam + .005 if seam else hi
    def look(a, y):
        d = -np.stack([np.cos(a), 0 * a, np.sin(a)], -1); o = np.stack([axis + 0 * a, y, 0 * a], -1) - d * .6; at = np.full((len(a), 3), np.nan); face = np.full(len(a), -1); loc, ray, tri = m.ray.intersects_location(o, d, multiple_hits=False); far = np.linalg.norm(loc - o[ray], axis=1) < .598; at[ray[far]] = loc[far]; face[ray[far]] = tri[far]; return at, face
    A = np.linspace(-np.pi, np.pi, 180, endpoint=False); Y = np.linspace(lo, top, 260); g, f = look(np.repeat(A, 260), np.tile(Y, 180)); seen = (f >= 0).reshape(180, 260)
    hem = np.array([Y[max(np.flatnonzero(k)[0], 0)] if k.any() else np.nan for k in seen]); hem = np.where(np.isnan(hem), np.nanmedian(hem), hem); hem = np.clip(hem, np.median(hem) - .02, np.median(hem) + .03); hem = gf(hem, 6, mode="wrap") + .003
    crown = np.full(180, top) if seam else gf(np.array([Y[np.flatnonzero(k)[-1]] if k.any() else top for k in seen]), 6, mode="wrap") - .003
    ring = lambda a, w: np.interp(a, np.append(A, np.pi), np.append(w, w[0]))
    def fill(a):  # nearest seen value for the few rays that met nothing
        bad = np.isnan(a).any(-1); i = distance_transform_edt(bad, return_distances=False, return_indices=True); return a[tuple(i)]
    # The picture: one ray per texel, u once round from the back seam, v from top to hem.
    U, V = np.meshgrid((np.arange(size) + .5) / size, (np.arange(size) + .5) / size); a = (U * 2 - 1) * np.pi; y = ring(a, crown) * (1 - V) + ring(a, hem) * V; at, face = look(a.ravel(), y.ravel()); ok = face >= 0
    b = np.clip(np.nan_to_num(trimesh.triangles.points_to_barycentric(m.triangles[face[ok]], at[ok]), nan=1 / 3), 0, 1); F = raw["f"][face[ok]]; uv = np.einsum("ij,ijk->ik", b, raw["uv"][F]) % 1
    pic = {k: np.zeros((size, size, 3)) for k in ("base", "rm")}; idx = np.flatnonzero(ok); hole = (~ok).reshape(size, size); near = distance_transform_edt(hole, return_distances=False, return_indices=True)
    def read(img, uv): im = np.asarray(img.convert("RGB")).astype(float); h, w = im.shape[:2]; return np.stack([map_coordinates(im[..., c], [uv[:, 1] * h - .5, uv[:, 0] * w - .5], order=1, mode="wrap") for c in range(3)], -1)
    for k in pic: pic[k].reshape(-1, 3)[idx] = read(raw[k], uv); pic[k] = pic[k][near[0], near[1]]
    # Relief: the direction the old surface had there, seen from the new smooth one.
    P0, P1, P2 = (raw["v"][F[:, i]] for i in range(3)); w0, w1, w2 = (raw["uv"][F[:, i]] for i in range(3)); e1, e2, d1, d2 = P1 - P0, P2 - P0, w1 - w0, w2 - w0; det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]; det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]; T = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / det; N = np.cross(e1, e2); unit = lambda x: x / (np.linalg.norm(x, axis=-1, keepdims=True) + 1e-9); N = unit(N); smooth = unit(np.einsum("ij,ijk->ik", b, raw["n"][F])); smooth = np.where((smooth * N).sum(1, keepdims=True) < 0, -smooth, smooth); ray = np.stack([np.cos(a.ravel()[ok]), 0 * at[ok][:, 0], np.sin(a.ravel()[ok])], -1); flip = np.sign((smooth * ray).sum(1, keepdims=True) + 1e-9); T = unit(T - smooth * (T * smooth).sum(1, keepdims=True)); hand = np.sign(det); Bt = -np.cross(smooth, T) * hand; n = read(raw["nm"], uv) / 127.5 - 1; world = unit(T * n[:, :1] + Bt * n[:, 1:2] + smooth * n[:, 2:]) * flip
    full = np.zeros((size * size, 3)); full[idx] = world; full = full.reshape(size, size, 3)[near[0], near[1]]
    rows = max(8, int(round((np.median(crown) - np.median(hem)) / r.get("rows", .026)))); t = np.linspace(0, 1, rows + 1); ang = np.linspace(-np.pi, np.pi, sides, endpoint=False); aa = np.tile(ang, rows + 1); tt = np.repeat(t, sides); yy = ring(aa, crown) * (1 - tt) + ring(aa, hem) * tt; g, _ = look(aa, yy); rad = np.hypot(g[:, 0] - axis, g[:, 2]).reshape(rows + 1, sides, 1); rad = fill(np.concatenate([rad, rad, rad], 1))[:, sides:2 * sides, 0]
    med = np.stack([np.roll(rad, k, 1) for k in (-2, -1, 0, 1, 2)]); rad = np.clip(rad, np.median(med, 0) - .010, np.median(med, 0) + .010); rad = gf(rad, .8, axis=0, mode="nearest")
    # Never tighter than both legs together, and never narrower again on the way down.
    from scipy.ndimage import gaussian_filter, maximum_filter
    yy2 = yy.reshape(rows + 1, sides); o = np.stack([axis + 0 * aa, yy, 0 * aa], -1); d = np.stack([np.cos(aa), 0 * aa, np.sin(aa)], -1); loc, hit, _ = legs.ray.intersects_location(o + d * .4, -d, multiple_hits=False); least = np.zeros(len(aa)); least[hit] = np.hypot(loc[:, 0] - axis, loc[:, 2]); least = np.where(yy < .565, least, 0).reshape(rows + 1, sides) + .006
    short = np.maximum(least - rad, 0) * (yy2 < .565); rad = rad + gaussian_filter(maximum_filter(short, (3, 9), mode=("nearest", "wrap")), (2, 3), mode=("nearest", "wrap")); rad = np.where(yy2 < .565, np.maximum(rad, least), rad)
    for i in range(1, rows + 1): rad[i] = np.where(yy2[i] < .50, np.maximum(rad[i], rad[i - 1] - .0004), rad[i])
    rad = np.where(yy2 < .52, gaussian_filter(rad, (.8, .8), mode=("nearest", "wrap")), rad)
    low_ = yy2 < .52; calm = gf(rad, 3.0, axis=0, mode="nearest"); rad = np.where(low_, np.clip(rad, calm - .003, calm + .003), rad)
    if seam: rad[0] -= .002
    X = np.stack([axis + rad * np.cos(ang), yy.reshape(rows + 1, sides), rad * np.sin(ang)], -1); X = np.concatenate([X, X[:, :1]], 1); W = sides + 1; i = np.arange((rows + 1) * W).reshape(rows + 1, W); f = np.vstack([np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, :-1]], -1).reshape(-1, 3), np.stack([i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 3)]); v = X.reshape(-1, 3)
    gn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); f = f[:, ::-1] if (gn * (v[f].mean(1) - [axis, 0, 0]) * [1, 0, 1]).sum() < 0 else f
    vn = np.zeros((rows + 1, W, 3)); du = np.roll(X[:, :-1], -1, 1) - np.roll(X[:, :-1], 1, 1); dv = np.gradient(X[:, :-1], axis=0); nn = unit(np.cross(dv, du)); nn *= np.sign((nn * (X[:, :-1] - [axis, 0, 0]) * [1, 0, 1]).sum()); vn[:, :-1] = nn; vn[:, -1] = nn[:, 0]; du = unit(np.concatenate([du, du[:, :1]], 1))
    big = lambda z: np.stack([map_coordinates(z[..., c], [V * rows, U * sides], order=1, mode="nearest") for c in range(3)], -1)
    Nb, Tb = unit(big(vn)), unit(big(du)); Tb = unit(Tb - Nb * (Tb * Nb).sum(-1, keepdims=True)); Bb = np.cross(Nb, Tb); Bb *= np.where(Bb[..., 1:2] < 0, -1, 1); relief = np.stack([(full * Tb).sum(-1), (full * Bb).sum(-1), np.maximum((full * Nb).sum(-1), .15)], -1); relief = unit(relief); pic["nm"] = (relief * .5 + .5) * 255
    grid = np.stack([np.tile(np.arange(W) / sides, rows + 1), np.repeat(t, W)], -1); im = lambda z: G.Image.fromarray(z.clip(0, 255).astype(np.uint8))
    if not seam: return dict(v=v, n=vn.reshape(-1, 3), uv=grid * [.998, .996] + [.001, .002], f=f, base=im(pic["base"]), rm=im(pic["rm"]), nm=im(pic["nm"]))
    # A dress: the bodice keeps its own picture in the upper half, the skirt gets the lower one.
    bv, bf, (bn, bu) = cut(q["v"], q["f"], q["v"][:, 1] - seam, [q["n"], q["uv"] % 1 if q["uv"].min() < 0 or q["uv"].max() > 1 else q["uv"]]); out = dict(v=np.vstack([bv, v]), n=np.vstack([bn, vn.reshape(-1, 3)]), uv=np.vstack([bu * [1, .5], grid * [.998, .496] + [.001, .502]]), f=np.vstack([bf, f + len(bv)]))
    padded = G.pad(raw["base"].convert("RGB"), raw["uv"], raw["f"])
    for k, left in (("base", padded), ("rm", raw["rm"]), ("nm", raw["nm"])): both = G.Image.new("RGB", (size, size)); both.paste(left.convert("RGB").resize((size, size // 2), G.Image.LANCZOS), (0, 0)); both.paste(im(pic[k]).resize((size, size // 2), G.Image.LANCZOS), (0, size // 2)); out[k] = both
    return out

def patch_of(q, colour, size=40):
    """The middle of the calmest square of the picture nearest to a colour."""
    a = np.asarray(q["base"].convert("RGB")).astype(float); n = a.shape[0]; best = (1e9, None); used = np.zeros((n, n), bool); T = (q["uv"] % 1)[q["f"]].mean(1); used[(T[:, 1] * n).astype(int).clip(0, n - 1), (T[:, 0] * n).astype(int).clip(0, n - 1)] = True
    for y in range(0, n - size, size // 4):
        for x in range(0, n - size, size // 4):
            c = a[y:y + size, x:x + size].reshape(-1, 3); s = np.linalg.norm(c.mean(0) - colour) + 2 * c.std(0).mean()
            if s < best[0] and used[y:y + size, x:x + size].any(): best = (s, ((x + size / 2) / n, (y + size / 2) / n))
    return best[1], size * .8 / n

def free_patch(q, colour, size=26):
    """A small square of the picture that no triangle uses, painted in a plain colour."""
    from PIL import ImageDraw
    from scipy.ndimage import uniform_filter
    n = q["base"].size[0]; u = G.Image.new("L", (n, n)); d = ImageDraw.Draw(u)
    for t in (q["uv"][q["f"]] % 1.0001) * n: d.polygon([tuple(a) for a in t], fill=255)
    full = uniform_filter(np.asarray(u).astype(float), size + 6, mode="constant", cval=255); y, x = np.unravel_index(np.argmin(full), full.shape)
    if full[y, x] > 1: raise SystemExit("No free room in the picture")
    box = (int(x - size // 2), int(y - size // 2), int(x + size // 2), int(y + size // 2))
    for k, c in (("base", colour), ("nm", (128, 128, 255)), ("rm", (255, 225, 0))):
        im = q[k].convert("RGB").copy(); f = im.size[0] / n; ImageDraw.Draw(im).rectangle([v * f for v in box], fill=tuple(c)); q[k] = im
    return (x / n, y / n), size * .5 / n

def weave(q, stripes, ground, period):
    """A woven check over the whole garment, front and back alike, laid straight on the
    held-out shape. stripes: (place in the repeat, width, colour, strength)."""
    from people_paint import texels, spread
    n = q["base"].size[0]; T, B = texels((q["uv"] % 1.0001 * [1, -1] + [0, 1])[q["f"]], q["f"], n); on = T >= 0; P = np.einsum("ij,ijk->ik", B[on], q["v"][q["f"][T[on]]]); C = np.tile(np.array(ground, float), (on.sum(), 1)); arm = np.abs(P[:, 2]) > .13
    around = np.arctan2(P[:, 0] + .035, P[:, 1] - .779) * .035; one, two = np.where(arm, np.abs(P[:, 2]), P[:, 2]), np.where(arm, around, P[:, 1])
    for a in (one, two):
        t = (a / period) % 1
        for at, wide, colour, k in stripes: d = np.abs((t - at + .5) % 1 - .5) * period; m = (np.clip((wide * period / 2 - d) / .0007 + .5, 0, 1) * k)[:, None]; C = C * (1 - m) + np.array(colour, float) * m
    twill = 1 + .05 * np.sin((P[:, 1] + np.where(arm, P[:, 0], P[:, 2])) * 5200); im = np.zeros((n, n, 3)); im[on] = C * twill[:, None]; q["base"] = G.Image.fromarray(spread(im, on).clip(0, 255).astype(np.uint8))

def even_sleeves(q):
    """Sleeves that were generated darker than the rest take its brightness and hue."""
    from people_paint import texels
    n = q["base"].size[0]; T, B = texels((q["uv"] % 1.0001 * [1, -1] + [0, 1])[q["f"]], q["f"], n); on = T >= 0; z = np.abs(np.einsum("ij,ijk->ik", B[on], q["v"][q["f"][T[on]]])[:, 2]); a = np.asarray(q["base"].convert("RGB")).astype(float); c = a[on]; gain = np.median(c[z < .09], 0) / np.maximum(np.median(c[z > .22], 0), 1); t = ease((z - .10) / .09)[:, None]
    a[on] = c * (1 + t * (gain - 1)); q["base"] = G.Image.fromarray(a.clip(0, 255).astype(np.uint8))

def shirt(q, p, who, tone, neck, low=.58, paint=False):
    """What shows in the opening of a jacket: a plain front on the body itself, coloured
    by a calm patch of the garment's own picture near the colour `tone`."""
    from people_clothes import surface, top4
    from people_paint import vertex_normals
    field = lambda v: np.minimum(np.minimum(neck + .030 * ease((-.02 - v[:, 0]) / .03) + .040 * np.clip(np.abs(v[:, 2]) / .046, 0, 1.5) ** 4 - v[:, 1], v[:, 1] - low), .080 - np.abs(v[:, 2])); field = (lambda f: lambda v: np.minimum(f(v), v[:, 0] + (.045 if paint else 1)))(field)
    V, F, W, H, _ = surface(p, field, lambda v: np.full(len(v), .0028), 10); (cu, cv), span = free_patch(q, tone) if paint else patch_of(q, np.array(tone, float)); c = H[:, 1:] - H[:, 1:].mean(0); c = c / np.abs(c).max() * span * .4
    j, w = top4(W); n = len(q["v"]); q["v"], q["n"], q["uv"], q["f"] = np.vstack([q["v"], V]), np.vstack([q["n"], vertex_normals(V, F)]), np.vstack([q["uv"], np.column_stack([cu + c[:, 1], cv + c[:, 0]])]), np.vstack([q["f"], F + n]); q["j"], q["w"] = np.vstack([q["j"], j]), np.vstack([q["w"], w])
    for k in ("sit", "ground"):
        if k in q: q[k] = np.vstack([q[k], np.zeros((len(V), 3))])

def below_knee(q, p, who, share):
    """A long skirt takes part of the shins' swing, or the calves come through behind."""
    h = (lambda y: float(np.interp(y, *HIS_Y))) if who == "male" else (lambda y: y); names = [p["g"].j["nodes"][i]["name"] for i in p["g"].j["skins"][0]["joints"]]; W = np.zeros((len(q["v"]), len(names))); np.add.at(W, (np.arange(len(W))[:, None], q["j"]), q["w"]); t = share * ease((h(.40) - q["v"][:, 1]) / .18)
    for S in ("Left", "Right"): a, b = names.index(f"mixamorig:{S}UpLeg"), names.index(f"mixamorig:{S}Leg"); W[:, b] += W[:, a] * t; W[:, a] *= 1 - t
    j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); q["j"], q["w"] = j, w / w.sum(1, keepdims=True)

def raise_arms(q, shoulder, pit, top, end):
    """Sleeves that arrive hanging are turned up to the sides. All four are (side, height) in the garment:
    the middle of the sleeve at the shoulder, the armpit, the shoulder's upper edge, the middle of the cuff."""
    v = q["v"]; P, A, T, E = (np.array(a, float) for a in (shoulder, pit, top, end)); d = E - P; d /= np.linalg.norm(d); b = d + [0, -1]; b /= np.linalg.norm(b); z, y = np.abs(v[:, 2]), v[:, 1]; up = T - A; up /= np.linalg.norm(up)
    far = np.where(y < A[1], b[0] * (y - A[1]) - b[1] * (z - A[0]), up[1] * (z - A[0]) - up[0] * (y - A[1])); t = ease(far / .06 + .35); a = -np.arctan2(d[1], d[0]) * t; r = np.column_stack([z, y]) - P
    v[:, 2] = np.where(v[:, 2] < 0, -1, 1) * (P[0] + r[:, 0] * np.cos(a) - r[:, 1] * np.sin(a)); v[:, 1] = P[1] + r[:, 0] * np.sin(a) + r[:, 1] * np.cos(a); print("  arms raised by %.0f degrees, span now %.3f" % (np.degrees(-np.arctan2(d[1], d[0])), np.abs(v[:, 2]).max()))

def dye(q, to, keep=(.45, .8), depth=.8, frm=None):
    """A better colour for the main cloth; buttons and stitching keep theirs (as cloth.gdshader does)."""
    a = np.asarray(q["base"].convert("RGB")).astype(float); lum = a.mean(2); on = lum > 12; c = np.array(frm, float) if frm else np.median(a[on], 0); hue = np.linalg.norm(a / np.maximum(lum, 5)[..., None] - c / c.mean(), axis=2); m = 1 - np.clip((hue - keep[0]) / (keep[1] - keep[0]), 0, 1); k = (np.maximum(lum, 3) / c.mean()) ** depth; q["base"] = G.Image.fromarray(np.clip(a * (1 - m[..., None]) + np.array(to, float) * k[..., None] * m[..., None], 0, 255).astype(np.uint8))

def repaint(q, pairs, depth=.6):
    """Colour blocks: every point of the picture takes the new colour of the block it is nearest to, folds stay."""
    a = np.asarray(q["base"].convert("RGB")).astype(float); lum = np.maximum(a.mean(2), 3); on = a / lum[..., None]; old, new = (np.array([p[i] for p in pairs], float) for i in (0, 1))
    far = np.stack([np.linalg.norm(on - c / c.mean(), axis=2) for c in old]); w = np.exp(-14 * far); w /= w.sum(0); k = np.clip(lum[None] / old.mean(1)[:, None, None], .25, 1.25) ** depth
    q["base"] = G.Image.fromarray(np.clip(np.einsum("nij,nij,nc->ijc", w, k, new), 0, 255).astype(np.uint8))

def fit(name, source, who, P):
    r = dict(gap=.005, fine=2, rough=.8, unseen=.14) | RECIPES[name]; him = who == "male"
    if him: r |= r.get("him", {})
    if "ymap" in r: r["ymap"] = tuple(zip(*r["ymap"]))
    h = (lambda y: float(np.interp(y, *HIS_Y))) if him else (lambda y: y); p, her = P[who], P["female"]; body = p["body"]; q = load(source); whole = q["uv"], q["f"]; print(name, who)
    if "turn" in r:  # quarter turns, for a garment that does not arrive facing +X
        a = np.radians(90 * r["turn"]); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); q["v"], q["n"] = q["v"] @ R.T, q["n"] @ R.T
    if "drop" in r: q["f"] = q["f"][~r["drop"](q["v"][q["f"]].mean(1))]
    if "lining" in r:  # a dark lining that faces inwards would come through behind the neck
        im = np.asarray(q["base"].convert("L")); t = (q["uv"] % 1)[q["f"]].mean(1); dark = im[(t[:, 1] * im.shape[0]).astype(int).clip(0, im.shape[0] - 1), (t[:, 0] * im.shape[1]).astype(int).clip(0, im.shape[1] - 1)] < r["lining"]
        m = trimesh.Trimesh(q["v"], q["f"], process=False); c = m.triangles_center; q["f"] = q["f"][~(dark & ((m.face_normals * c * [1, 0, 1]).sum(1) < 0) & (np.abs(c[:, 2]) < .16))]
    q["v"][:, 2] -= (q["v"][:, 2].min() + q["v"][:, 2].max()) / 2
    if "arms" in r: raise_arms(q, *r["arms"])
    raw = dict(q)
    if r["unseen"] and ("skirt" not in r or "cut" in r): unseen(q, r["unseen"])
    G.place(q, r); G.onto_limbs(q, r, dict(v=her["v"]))
    if "shape" in r: r["shape"](q["v"])
    if "collar" in r:  # a narrow collar would start inside the neck and be pushed out at the throat
        v = q["v"]; t = ease((v[:, 1] - .792) / .02) * (np.abs(v[:, 2]) < .08); v[:, 0] = -.030 + (v[:, 0] + .030) * (1 + (r["collar"] - 1) * t); v[:, 2] *= 1 + .25 * t
        m = trimesh.Trimesh(v, q["f"], process=False); c = m.triangles_center; inner = (m.face_normals * (c - [-.030, 0, 0]) * [1, 0, 1]).sum(1) < 0; q["f"] = q["f"][~(inner & (c[:, 1] > .800) & (np.abs(c[:, 2]) < .065))]
    if r.get("even"): even_sleeves(q); raw["base"] = q["base"]
    around = lambda who: tube(P[who], who) if "skirt" in r else trimesh.Trimesh(P[who]["v"], P[who]["f"], process=False)
    solid_her = around("female")
    if "skirt" in r:
        G.place(raw, r); G.onto_limbs(raw, r, dict(v=her["v"]))
        if "cut" in r:
            one_skin(q, trimesh.Trimesh(her["v"], her["f"], process=False), .05); flat = trimesh.Trimesh(q["v"], q["f"], process=False); q["f"] = q["f"][~((np.abs(flat.face_normals[:, 1]) > .75) & (np.abs(flat.triangles_center[:, 1] - r["cut"]) < .03))]; G.close_gaps(q, .25, (r["cut"] + .02, .79))
        q = reweave(q, raw, r, solid_her); whole = None
    elif r["unseen"]: one_skin(q, solid_her, .05)
    if "skirt" not in r: G.close_gaps(q, within=(.10, .58) if r["slot"] == "bottom" and "skirt" not in r else (0, 1))
    if him:
        G.push_out(q, solid_her, r["gap"], 25, None, nearest); carry_to(q, her["v"], p["v"])
        if "lift" in r: q["v"][:, 1] = np.interp(q["v"][:, 1], *r["lift"])
    solid = around(who); table = outline(who, UNDER, h(.625)) if r.get("over") else None
    def push():
        G.push_out(q, solid, r["gap"], 25, None, nearest)
        if table: outside(q, table)
    for _ in range(2): push()
    if r["unseen"] and "skirt" not in r: one_skin(q, solid)
    G.ease_folds(q, push, r["fine"])
    sleeves = "reach" in r
    if sleeves and r.get("hug", .007): hug(q, solid, h, r.get("hug", .007)); G.push_out(q, solid, min(r["gap"], .005), 10, None, nearest)
    if r["slot"] == "top" and "skirt" not in r: G.close_gaps(q, .30, (h(.60), h(.80)))
    if sleeves and r["reach"][3] > .36: G.round_cuffs(q, body, .3685 if him else .376)
    G.drop_scraps(q, 1, r.get("scraps", 25)); G.even_rims(q, r.get("rims", 24))
    if r["slot"] == "top" and r.get("level", True):
        v = q["v"]; trunk = np.abs(v[:, 2]) < .2; low = trunk & (v[:, 1] < v[trunk, 1].min() + .10); v[:, 1] -= G.level(q, -v[:, 1], low, np.arctan2(v[:, 2], v[:, 0]))
    if sleeves and r["reach"][3] < .30:  # short sleeves end in one round edge
        G.round_cuffs(q, body, float(np.percentile(np.abs(q["v"][:, 2]), 99.5)) - .006, .022)
    if "neck" in r: G.round_neck(q, h(.785), r["neck"])
    if table: outside(q, table)
    if r["unseen"] and "skirt" not in r: one_skin(q, solid)
    G.push_faces(q, solid, .0025, h(r.get("clear", .56 if "skirt" in r else .05)))
    if "pockets" in r: G.close_gaps(q, .36, tuple(h(y) for y in r["pockets"]))  # seams under pocket lids gape when the hip bends
    if sleeves: G.close_gaps(q, .16, (h(.69), h(.795)), (.095, .175))  # an armpit torn open shows when the arms go up
    if "relief" in r:
        a = np.asarray(q["nm"]).astype(float); a[..., :2] = 127.5 + (a[..., :2] - 127.5) * r["relief"]; a[..., 2] = 127.5 + 127.5 * np.sqrt(np.clip(1 - ((a[..., :2] / 127.5 - 1) ** 2).sum(-1), 0, 1)); q["nm"] = G.Image.fromarray(a.astype(np.uint8))
    if "dye" in r: dye(q, *r["dye"])
    if "blocks" in r: repaint(q, r["blocks"], r.get("depth", .6))
    if "flatten" in r: q["base"] = G.flatten(q["base"], r["flatten"], r.get("tint"))
    G.smooth_normals(q); out = trimesh.Trimesh(q["v"], q["f"], process=False)
    if "check" in r:  # laid straight on the finished fit; both bodies share the picture
        if him: q["base"] = G.Image.open(OUT / f"{name}_basecolor.jpg").convert("RGB")
        else: weave(q, *r["check"])
        # Mended gaps have one single point of the picture: it must not be a pale stripe.
        t = (q["uv"] % 1)[q["f"]]; a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]; none = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) < 1e-8; q["uv"][np.unique(q["f"][none])] = patch_of(q, np.array(r["check"][1]) * .75, 6)[0]
    elif whole: q["base"] = G.pad(q["base"], *whole)
    G.weights(q, body, np.ones(len(body["f"]), bool), 70, None, h, sleeves)
    if sleeves and r["reach"][3] < .30:
        for sd in (1, -1):
            v = q["v"]; on = v[:, 2] * sd > np.abs(v[:, 2]).max() - .02; arm = body["v"][np.abs(body["v"][:, 2] * sd - np.abs(v[:, 2]).max()) < .02][:, :2]; mid = (arm.min(0) + arm.max(0)) / 2; d = v[on][:, :2] - mid; far = np.linalg.norm(d, axis=1); most = np.ptp(arm, axis=0).max() / 2 + .013; v[on, :2] = mid + d * np.minimum(1, most / np.maximum(far, 1e-9))[:, None]
    if "skirt" in r:
        drape(q, p, who, h(r["skirt"]), r.get("split", .030))
        if q["v"][:, 1].min() < h(.26): below_knee(q, p, who, r.get("shin", .95))
        seat(q, p, who, r.get("sit", .56)); seat(q, p, who, r.get("sit", .56), shape="ground")
    elif "sit" in r: G.seated(q, body, h(r["sit"]), h(r.get("cuff", .30)) if r["slot"] == "bottom" or r.get("legs") else -1, .008)
    from people_thin import thin
    if "shirt" in r: shirt(q, p, who, **r["shirt"])
    if len(q["f"]) > r.get("most", 9999 if "skirt" in r else 3600): q["f"] = thin(q["v"], q["f"], r.get("most", 3600), None, .0016)
    rm = np.asarray(q["rm"]).copy(); rm[..., 1] = np.maximum(rm[..., 1], int(255 * r["rough"])); rm[..., 2] = np.minimum(rm[..., 2], int(255 * r.get("metal", 0))); q["rm"] = G.Image.fromarray(rm)
    used, at = np.unique(q["f"], return_inverse=True); q["f"] = at.reshape(-1, 3)
    for k in ("v", "n", "uv", "j", "w", "sit", "ground"):
        if k in q: q[k] = q[k][used]
    G.save(q, body, OUT / f"{who}_{name}.glb"); lo, hi = q["v"].min(0), q["v"].max(0); print("  %d points, %d triangles, height %.3f to %.3f, width %.3f" % (len(q["v"]), len(q["f"]), lo[1], hi[1], hi[2]))

if __name__ == "__main__":
    name = sys.argv[1]; rest = sys.argv[2:]; who = [a for a in rest if a in ("female", "male")]; file = next((a for a in rest if a.endswith(".glb")), str(SOURCES / f"dec_{name}.glb"))
    if "profile" in rest: profile(load(file)); sys.exit()
    P = bodies()
    for w in who or RECIPES[name].get("for", ("female", "male")): fit(name, file, w, P)
