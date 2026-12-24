#!/usr/bin/env python3
"""Generated hairstyles, set on the shared head and added to hair.bin.

python tools/people_wigs.py [name ...]   (after people_hair.py; folders: PEOPLE_SOURCE, HAIR_SOURCE)
godot --headless --path client -s ../tools/build_hair.gd
A wig arrives hollow, facing +x, one unit high (dec_hair_<name>.glb). WIGS says how
wide and deep it becomes, where its top and front lie, and how far the opening for
the face is spread. Everything is then pushed out of head, neck and shoulders. The
picture is kept without its colour (client/assets/people/wig_<name>.png): the game
lays any hair colour over it. UV2: distance from the crown, a number per piece.
"""
import json, os, struct, sys
from pathlib import Path
import numpy as np, trimesh
from PIL import Image
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import close_gaps, load, nearest, pad, welded
from people_paint import ease, scalp, vertex_normals
from people_thin import thin

WORK = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")) / "build"; HAIR = Path(os.environ.get("HAIR_SOURCE", "/home/claude/src3d/hair")); OUT = Path("client/assets/people")
MOST = 4800  # triangles
# file, s: width, sx: depth, sy: height, top and front: where crown and hairline end up,
# open: (from, to, outer from, outer to) half widths of the opening beside the face
WIGS = {
 "bob": dict(file="bob", s=.172, sx=.172, sy=.160, top=.980, front=.054, open=(.034, .047, .064, .070)),
 "crop": dict(file="crop", turn=180, s=.134, sx=.136, sy=.126, top=.982, front=.056, drop=lambda c: (c[:, 1] < .42) & (np.abs(c[:, 2]) > .30), clear=.020, line=.930),
 "ponytail": dict(file="ponytail", turn=-24, white=165, s=.215, sx=.215, sy=.215, top=1.003, front=.050, line=.925),
 "long": dict(file="straight", s=.350, sx=.345, sy=.250, top=.982, front=.057, open=(.041, .048, .066, .070), line=.932),
 "braids": dict(file="braids", s=.255, sx=.275, sy=.285, top=.982, front=.052, open=(.014, .046, .066, .074), line=.938),
 "swept": dict(file="swept", s=.142, sx=.158, sy=.140, top=.985, front=.059, line=.935, clear=.020),
 "bun": dict(file="bun", white=165, s=.158, sx=.156, sy=.156, top=.995, front=.051, line=.925),
 "pixie": dict(file="pixie", s=.153, sx=.158, sy=.138, top=.981, front=.056, open=(.030, .046, .066, .069), line=.935, clear=.015, fringe=.66),
 "locs": dict(file="locs", s=.163, sx=.180, sy=.162, top=.987, front=.056, open=(.022, .046, .068, .073), line=.940),
 "taper": dict(file="gent", white=165, s=.146, sx=.150, sy=.146, top=.985, front=.055, line=.925, near=.0030),
 "curls": dict(file="afro", shell=.046, near=.0015),
 "coils": dict(file="afro", shell=.017, near=.0015),
 "waves": dict(file="long", s=.272, sx=.315, sy=.285, top=.979, front=.052, open=(.026, .047, .066, .073)),
 "glam": dict(file="glam", s=.345, sx=.42, sy=.345, top=.985, front=.060, line=.930, most=5400, gain=.85, room=.011),
}

def shell(q, v, thick):
    """A ball of curls laid over the scalp: full on the crown, flat at the hairline, cut where the hair ends."""
    h = np.load(WORK / "heads_uv.npz"); head = trimesh.Trimesh(h["v_asi"], h["f"], process=False); eyes = np.mean([h["v_asi"][h["r_eye" + e][1]][:, 1].mean() for e in "RL"]); mouth = h["v_asi"][h["r_lips"][3]][:, 1].mean(); c = np.array([-.026, .925, 0]); w = v - (v.min(0) + v.max(0)) / 2; w = w / np.ptp(w, axis=0); far = np.linalg.norm(w, axis=1); d = w / far[:, None]
    loc, ray, _ = head.ray.intersects_location(np.tile(c, (len(d), 1)), d, multiple_hits=True); reach = np.zeros(len(d)); np.maximum.at(reach, ray, np.linalg.norm(loc - c, axis=1)); p = c + d * np.minimum(reach, .115)[:, None]; inside = scalp(p, mouth, eyes); full = np.sqrt(np.clip(inside / .030, 0, 1)); bump = np.clip(far / .5, .82, 1.12)
    q["f"] = q["f"][((inside[q["f"]] > .0005).sum(1) >= 2) & (p[q["f"]][..., 1].min(1) > .852)]; return p + d * (.002 + full * (thick * (1 + (bump - 1) * 2.2)))[:, None]

def set_on(r, solid, head_v):
    q = load(HAIR / f"dec_hair_{r['file']}.glb"); v = q["v"].copy()
    if "drop" in r: q["f"] = q["f"][~r["drop"](v[q["f"]].mean(1))]
    if "white" in r:  # it came with a pale bust
        a = np.asarray(q["base"].convert("RGB")).astype(float); t = (q["uv"] % 1)[q["f"]].mean(1); c = a[(t[:, 1] * a.shape[0]).astype(int).clip(0, a.shape[0] - 1), (t[:, 0] * a.shape[1]).astype(int).clip(0, a.shape[1] - 1)]; q["f"] = q["f"][c.min(1) < r["white"]]
    if "turn" in r: a = np.radians(r["turn"]); v = v @ np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]).T
    used = np.unique(q["f"]); at = np.full(len(v), -1); at[used] = np.arange(len(used)); v = v[used]; q["f"] = at[q["f"]]; q["uv"] = q["uv"][used]; q["n"] = q["n"][used]; q["v"] = v; v = v.copy(); v[:, 2] -= r.get("side", (v[:, 2].min() + v[:, 2].max()) / 2); high = v[:, 1] > v[:, 1].max() - .35 * np.ptp(v[:, 1])
    if "shell" in r: v = shell(q, v, r["shell"])
    else: v = v * [r["sx"], r["sy"], r["s"]]; v[:, 1] += r["top"] - v[:, 1].max(); v[:, 0] += r["front"] - v[high, 0].max()
    if "fringe" in r: k = ease((v[:, 0] - .005) / .02) * ease((.052 - np.abs(v[:, 2])) / .012); v[:, 1] = r["top"] - (r["top"] - v[:, 1]) * (1 - k * (1 - r["fringe"]))  # a shorter fringe
    a0, b0, a1, b1 = r.get("open", (0, 0, 1, 1)); z = np.abs(v[:, 2]); wide = np.interp(z, (0, a0, a1, a1 + 1), (0, b0, b1, b1 + 1)); t = ease((v[:, 0] + .012) / .030) * ease((r.get("line", .945) - v[:, 1]) / .025); v[:, 2] = np.sign(v[:, 2]) * (z * (1 - t) + wide * t)
    c = v[q["f"]].mean(1); q["f"] = q["f"][~((c[:, 0] > r.get("clear", .010)) & (c[:, 1] < r.get("line", .945) - .020) & (np.abs(c[:, 2]) < .046))]  # nothing hangs before the face
    q["v"] = v; close_gaps(q, .10); v = q["v"]
    w, inv, f = welded(dict(q, v=v)); near = r.get("near", .0045); first = w.copy()
    for k in range(8):  # over the shoulders there is room for clothes
        p, d, tri = nearest(solid, w); n = solid.face_normals[tri]; out = np.einsum("ij,ij->i", w - p, n); push = np.maximum(near + r.get("room", .017) * ease((.845 - w[:, 1]) / .035) - out, 0) * (d < .05); w = w + n * push[:, None]
        e = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]]); deg = np.maximum(np.bincount(e[:, 0], minlength=len(w)), 1); mean = np.column_stack([np.bincount(e[:, 0], w[e[:, 1], c], len(w)) for c in range(3)]) / deg[:, None]; soft = (push > 1e-5)[:, None] * .35 * (k < 6); w = w * (1 - soft) + mean * soft
    lost = np.linalg.norm(w - first, axis=1) > .06; w[lost] = first[lost]; q["f"] = face_out(w[inv], q["f"], solid); f = inv[q["f"]]; v = w[inv]; n = vertex_normals(w, f)[inv]; piece = np.zeros(len(w)); rng = np.random.default_rng(4)
    for c in trimesh.graph.connected_components(np.vstack([f[:, [0, 1]], f[:, [1, 2]]]), nodes=np.arange(len(w))): piece[c] = .35 + .3 * rng.random()
    most = r.get("most", MOST)
    if len(q["f"]) > most: q["f"] = thin(v, q["f"], most, None, .008)
    return q, v, n, piece[inv]

def face_out(v, f, solid, rays=24):
    """Pieces that were generated inside out are turned: the side that sees more sky is the outside."""
    m = trimesh.util.concatenate([trimesh.Trimesh(v, f, process=False), solid]); n, c = m.face_normals[:len(f)], m.triangles_center[:len(f)]; sky = []
    for side in (1, -1):
        N = n * side; a = np.cross(N, np.where(np.abs(N[:, :1]) > .8, [0, 1., 0], [1., 0, 0])); a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9; b = np.cross(N, a); free = np.zeros(len(f))
        for k in range(rays): s, t = np.sqrt((k + .5) / rays), k * 2.39996; free += ~m.ray.intersects_any(c + N * .0004, a * s * np.cos(t) + b * s * np.sin(t) + N * np.sqrt(1 - s * s))
        sky.append(free / rays)
    turn = sky[1] > sky[0] + .12; f = f.copy(); f[turn] = f[turn][:, ::-1]; print("  turned", int(turn.sum())); return f

def picture(q, name, gain=1.7):
    q["base"] = pad(q["base"], q["uv"], q["f"])  # no black between the patches
    a = np.asarray(q["base"].convert("RGB")).astype(float).mean(2); used = a > 8; mid = np.median(a[used]); wide = gaussian_filter(np.where(used, a, mid), 60); a = a / wide ** .6 * mid ** .6; x = np.clip((a / np.median(a[used]) - 1) * gain + 1, .35, 1.9) * 127.5; Image.fromarray(x.astype(np.uint8)).save(OUT / f"wig_{name}.png")

def main(names):
    raw = (WORK / "hair.bin").read_bytes(); n = struct.unpack("<I", raw[:4])[0]; head = json.loads(raw[4:4 + n]); blob = bytearray(raw[4 + n:]); h = np.load(WORK / "heads_uv.npz"); body = np.load(WORK / "body_uv.npz")
    on = np.arange(0, len(h["v_asi"]), 4); a, b = h["v_asi"][on], h["v_base"][on]; k = np.flatnonzero((body["female"][:, 1] > .62) & (np.abs(body["female"][:, 2]) < .15))[::9]; a, b = np.vstack([a, body["female"][k]]), np.vstack([b, body["male"][k]]); him = RBFInterpolator(a, b - a, kernel="linear", smoothing=3e-3, neighbors=60)
    nb = len(body["female"]); solid = trimesh.Trimesh(np.vstack([body["female"], h["v_asi"]]), np.vstack([body["f"], h["f"] + nb]), process=False); keep = (solid.vertices[solid.faces][..., 1] > .55).all(1) & (np.abs(solid.vertices[solid.faces][..., 2]) < .2).all(1); solid = trimesh.Trimesh(solid.vertices, solid.faces[keep], process=False)
    def put(x, t): x = np.ascontiguousarray(x, t); o = len(blob); blob.extend(x.tobytes()); return [o, x.size, t]
    for name in names or WIGS:
        q, v, nn, piece = set_on(WIGS[name], solid, h["v_asi"]); picture(q, name, WIGS[name].get("gain", 1.7)); uv = np.column_stack([q["uv"][:, 0], q["uv"][:, 1]]); top = v[:, 1].max(); far_ = np.clip((top - v[:, 1]) / .30, 0, 1); row = dict(uv=put(uv, "f4"), uv2=put(np.column_stack([far_, piece]), "f4"), f=put(q["f"], "i4"))
        for who, neck, hd in (("female", .828, .870), ("male", .772, .820)):
            x = v if who == "female" else v + him(v); y = x[:, 1]; far = ease((hd - .012 - y) / .05); low = ease((neck + .005 - y) / .05); row[who] = dict(v=put(x, "f4"), n=put(nn, "f4"), w=put(np.stack([1 - far, far * (1 - low), far * low], 1), "f4"))
        row["low"] = float(v[:, 1].min()); head[name] = row; print(name, len(v), "points", len(q["f"]), "triangles, down to %.2f" % row["low"], "half width %.3f" % np.abs(v[:, 2]).max())
    j = json.dumps(head).encode(); (WORK / "hair.bin").write_bytes(struct.pack("<I", len(j)) + j + bytes(blob))

if __name__ == "__main__": main(sys.argv[1:])
