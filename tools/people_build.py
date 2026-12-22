#!/usr/bin/env python3
"""Write the wearable people: skeleton, clips, body, heads.

python tools/people_build.py   (folders: PEOPLE_SOURCE, see people_fit.py)
client/assets/people/<female|male>.glb   the Studio skeleton with its clips and the new body
client/assets/people/heads.glb           nothing but data: one mesh per face with blend shapes
The body takes its skin weights from the Studio character; fingers get their own
from the bones, so no finger drags its neighbour along.
"""
import json, struct, sys
from pathlib import Path
import numpy as np, trimesh
from scipy.interpolate import RBFInterpolator
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import load, nearest, AVATARS
from people_fit import folders, laplacian
from people_head import CUT, similar, N
from people_paint import vertex_normals, tangents, ease
from people_thin import thin

OUT = Path("client/assets/people")

def skin(who, v, f, seam):
    """Four bones per point for body and head together (v, f welded at the neck)."""
    s = load(AVATARS / f"{who}-avatar-mobile.glb"); g = s["g"]; names = [g.j["nodes"][i]["name"].split(":")[-1] for i in g.j["skins"][0]["joints"]]; J = np.linalg.inv(g.acc(g.j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]; id = {n: i for i, n in enumerate(names)}
    W0 = np.zeros((len(s["v"]), len(names))); np.add.at(W0, (np.arange(len(W0))[:, None], s["j"]), s["w"]); low = s["v"][s["f"]].mean(1); col = np.asarray(s["base"]).astype(float); t = (s["uv"] % 1 * col.shape[0]).astype(int); dark = col[t[:, 1], t[:, 0]].mean(1)[s["f"]].max(1) < 95
    hair = dark & (low[:, 1] > .655) & (np.abs(low[:, 2]) < .13); solid = trimesh.Trimesh(s["v"], s["f"][~hair], process=False); p, d, k = nearest(solid, v, 24); b = np.nan_to_num(trimesh.triangles.points_to_barycentric(solid.triangles[k], p), nan=1 / 3); W = np.einsum("ij,ijk->ik", b, W0[solid.faces[k]])
    trunk = np.abs(v[:, 2]) < .36; hands = [i for n, i in id.items() if "Hand" in n and n not in ("LeftHand", "RightHand")]
    # Neck and head by height, the same for every face.
    a, c = J[id["Neck"]][1], J[id["Head"]][1]; up = ease((v[:, 1] - (a + .010)) / (c - a + .004)); low = ease((v[:, 1] - (a - .028)) / .034); mid = np.abs(v[:, 2]) < np.interp(v[:, 1], (a - .03, a + .01), (.03, .2)); arm = np.zeros(len(v)); T = W.copy()
    for n in ("Head", "Neck", "HeadTop_End"): T[:, id[n]] = 0
    T /= np.maximum(T.sum(1, keepdims=True), 1e-6); bad = T.sum(1) < .5; T[bad] = 0; T[bad, id["Spine2"]] = 1; H = np.zeros_like(T); H[:, id["Neck"]] = 1 - up; H[:, id["Head"]] = up; near = (v[:, 1] > a - .03) & (np.abs(v[:, 2]) < .075); W[near] = (T * (1 - low)[:, None] + H * low[:, None])[near]
    # Fingers.
    for side, z in (("Right", 1), ("Left", -1)):
        hand = v[:, 2] * z > J[id[side + "Hand"]][2] * z + .012; q = v[hand]; best = np.full(len(q), 9.0); who_ = np.zeros(len(q), int); fingers = ("Thumb", "Index", "Middle", "Ring", "Pinky")
        chain = {n: [J[id[f"{side}Hand{n}{i}"]] for i in (1, 2, 3, 4)] for n in fingers}
        for i, n in enumerate(fingers):
            pts = chain[n]
            for m, (x, y) in enumerate(zip(pts[:-1], pts[1:])): t_ = np.clip(((q - x) @ (y - x)) / ((y - x) @ (y - x)), 0, 1 if m < 2 else 1.6); d_ = np.linalg.norm((q - x - t_[:, None] * (y - x)) * [1.15, .8, 1], axis=1); on = d_ < best; best[on] = d_[on]; who_[on] = i
        H = np.zeros((len(q), len(names)))
        for i, n in enumerate(fingers):
            on = who_ == i; pts = np.array(chain[n]); ax = pts[3] - pts[0]; ax /= np.linalg.norm(ax); s_ = (q[on] - pts[0]) @ ax; at = (pts[1:3] - pts[0]) @ ax; soft = .0055; a1 = ease((s_ + (.004 if n != "Thumb" else .010)) / (.012 if n != "Thumb" else .018)); a2 = ease((s_ - at[0]) / (2 * soft) + .5); a3 = ease((s_ - at[1]) / (2 * soft) + .5)
            row = np.zeros((on.sum(), len(names))); row[:, id[side + "Hand"]] = 1 - a1; row[:, id[f"{side}Hand{n}1"]] = a1 * (1 - a2); row[:, id[f"{side}Hand{n}2"]] = a1 * a2 * (1 - a3); row[:, id[f"{side}Hand{n}3"]] = a1 * a2 * a3; H[on] = row
        k_ = ease((q[:, 2] * z - J[id[side + "Hand"]][2] * z - .012) / .015)[:, None]; W[hand] = W[hand] * (1 - k_) + H * k_
    L = laplacian(len(v), f); calm = np.where((np.abs(v[:, 2]) < .37) & (v[:, 1] < c + .03), 1, 0)[:, None]
    for _ in range(5): W = W - .5 * calm * (L @ W)
    W = np.maximum(W, 0); j = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, j, 1); w[w < .01] = 0; w /= w.sum(1, keepdims=True); assert np.isfinite(w).all(); return j, w, g, names

class Writer:
    """Small GLB writer that starts from the Studio file's skeleton and clips."""
    def __init__(s, g=None): s.j = json.loads(json.dumps(g.j)) if g else dict(asset=dict(version="2.0"), nodes=[], scenes=[dict(nodes=[])], scene=0); s.blob, s.views, s.acc = b"", [], []
    def put(s, data, target=None): s.blob += b"\0" * (-len(s.blob) % 4); s.views.append(dict(buffer=0, byteOffset=len(s.blob), byteLength=len(data), **({"target": target} if target else {}))); s.blob += data; return len(s.views) - 1
    def arr(s, a, ty, target=34962, dt=np.float32, mm=False):
        a = np.ascontiguousarray(a, dt); d = dict(bufferView=s.put(a.tobytes(), target), componentType={np.float32: 5126, np.uint8: 5121, np.uint16: 5123}[dt], count=len(a), type=ty)
        if mm: d |= dict(min=a.min(0).tolist(), max=a.max(0).tolist())
        s.acc.append(d); return len(s.acc) - 1
    def mesh(s, m, shapes=()):
        at = dict(POSITION=s.arr(m["v"], "VEC3", mm=True), NORMAL=s.arr(m["n"], "VEC3"), TANGENT=s.arr(m["t"], "VEC4"), TEXCOORD_0=s.arr(np.column_stack([m["uv"][:, 0], 1 - m["uv"][:, 1]]), "VEC2"), JOINTS_0=s.arr(m["j"], "VEC4", dt=np.uint8), WEIGHTS_0=s.arr(m["w"], "VEC4"))
        p = dict(attributes=at, indices=s.arr(m["f"].ravel(), "SCALAR", 34963, np.uint16), material=0); names = []
        if shapes: p["targets"] = [dict(POSITION=s.arr(d, "VEC3", mm=True), NORMAL=s.arr(n, "VEC3")) for _, d, n in shapes]; names = [n for n, _, _ in shapes]
        return dict(name=m["name"], primitives=[p], **(dict(extras=dict(targetNames=names), weights=[0.0] * len(names)) if names else {}))
    def save(s, path):
        s.j |= dict(accessors=s.acc, bufferViews=s.views, buffers=[dict(byteLength=len(s.blob))]); [s.j.pop(k, None) for k in ("extensionsUsed", "extensionsRequired", "images", "textures", "samplers")]; h = json.dumps(s.j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4); b = s.blob + b"\0" * (-len(s.blob) % 4); path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(h) + len(b)) + struct.pack("<I4s", len(h), b"JSON") + h + struct.pack("<I4s", len(b), b"BIN\0") + b); print(path, len(b) // 1024, "KB")

def split(v, f, uv, n, j, w, name):
    """Corners become vertices, once per point and texture place."""
    key = np.column_stack([f.ravel(), np.round(uv.reshape(-1, 2) * 8192)]).astype(np.int64); u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); at = f.ravel()[first]; t = tangents(v, f, uv, n).reshape(-1, 4)[first]
    return dict(name=name, v=v[at], n=n[at], t=t, uv=uv.reshape(-1, 2)[first], j=j[at], w=w[at], f=inv.ravel().reshape(-1, 3), at=at)

def main(raw, work):
    work = Path(work); b = dict(np.load(work / "body_uv.npz")); h = dict(np.load(work / "heads_uv.npz")); nb = len(b["female"]); ring_b = b["neck"][h["neck"]]; ring_h = h["r_neck"]; nh = len(h["v_asi"]); weld_ = np.arange(nh) + nb; weld_[ring_h] = ring_b; f_all = np.vstack([b["f"], weld_[h["f"]]]); rows = {}
    for who, head in (("female", "asi"), ("male", "base")):
        v = np.vstack([b[who], h["v_" + head]]); j, w, g, names = skin(who, v, f_all, ring_b); n = vertex_normals(v, f_all); body = split(b[who], b["f"], b["uv"], n[:nb], j[:nb], w[:nb], who + "_body"); rows[who] = (j[weld_], w[weld_], n[weld_[ring_h]])
        out = Writer(g); src = g; joints = (np.sort(body["w"], 1)[:, -1] < .80) & (np.abs(body["v"][:, 2]) < .36); body["f"] = thin(body["v"], body["f"], 7000, joints)  # knees, elbows, hips and shoulders keep every loop
        for i, a in enumerate(out.j["animations"]):
            for s in a["samplers"]:
                for k in ("input", "output"):
                    x = src.acc(s[k]) if not isinstance(s[k], tuple) else None; s[k] = out.arr(x.reshape(len(x), -1) if k == "output" else x, "SCALAR" if x.ndim == 1 else {3: "VEC3", 4: "VEC4"}[x.shape[1]], None, mm=False)
                    if k == "input": out.acc[-1] |= dict(min=[float(x.min())], max=[float(x.max())])
        out.j["skins"][0]["inverseBindMatrices"] = out.arr(g.acc(g.j["skins"][0]["inverseBindMatrices"]), "MAT4", None); out.j["materials"] = [dict(name="skin")]; tiny = {k: (x[:3] if k != "f" else np.array([[0, 1, 2]])) for k, x in body.items() if k not in ("name", "at")} | {"name": "rig"}; out.j["meshes"] = [out.mesh(tiny)]; np.savez(work / f"body_{who}.npz", **{k: x for k, x in body.items() if k != "name"})
        for x in out.j["nodes"]:
            if "mesh" in x: x["name"] = "Body"
        out.save(OUT / f"{who}.glb"); print(who, "body", len(body["v"]), "points", len(body["f"]), "triangles")
    np.savez(work / "skin.npz", **{f"{k}_{w}": x for w, r in rows.items() for k, x in zip(("j", "w", "ring_n"), r)})

if __name__ == "__main__": main(*folders("raw", "build")[:2])
