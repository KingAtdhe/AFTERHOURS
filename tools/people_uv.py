#!/usr/bin/env python3
"""UV maps of the shared head and body, and the smooth body under the clothes.

python tools/people_uv.py <work folder>
Seams run where nobody looks: down the back of the head, round the ears, along
the sides of trunk, limbs and hands. The face gets extra texture space.
"""
import sys
from pathlib import Path
import bpy, bmesh
import numpy as np, trimesh
sys.path.insert(0, str(Path(__file__).parent))
from people_fit import laplacian
from people_head import blender_mesh

def unwrap(v, f, seam, margin=.004):
    """uv per corner; seam: set of vertex pairs."""
    me = blender_mesh(v, f); o = bpy.data.objects.new("u", me); bpy.context.collection.objects.link(o); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; me.uv_layers.new(name="uv")
    for e in me.edges: e.use_seam = tuple(sorted(e.vertices)) in seam
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=margin); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=margin, rotate=True); bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); return uv.reshape(-1, 3, 2)

def label_seams(f, label):
    """Edges between faces of different labels."""
    e = np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); l = np.tile(label, 3); order = np.lexsort((e[:, 1], e[:, 0])); e, l = e[order], l[order]; same = (e[1:] == e[:-1]).all(1) & (l[1:] != l[:-1]); return {tuple(x) for x in e[1:][same]}

def settle(v, f, label, turns=4):
    """Give stray faces the label most of their neighbours have."""
    adj = trimesh.Trimesh(v, f, process=False).face_adjacency; k = label.max() + 1
    for _ in range(turns):
        votes = np.zeros((len(f), k)); np.add.at(votes, (adj[:, 0], label[adj[:, 1]]), 1); np.add.at(votes, (adj[:, 1], label[adj[:, 0]]), 1); best = votes.argmax(1); label = np.where(votes.max(1) >= 2, best, label)
    return label

def main(work):
    work = Path(work); b = dict(np.load(work / "body.npz")); f = b["f"]; h = dict(np.load(work / "heads.npz"))
    # The reduction left the cloth's edge folded over in places. Those patches are spread out flat again.
    v = b["female"]; m = trimesh.Trimesh(v, f, process=False); n, c = m.face_normals, m.triangles_center
    mid = np.column_stack([np.full(len(c), -.012), c[:, 1], np.where(c[:, 1] < .50, np.sign(c[:, 2]) * np.interp(c[:, 1], (.1, .3, .42, .5), (.098, .078, .064, .05)), 0)]); out = c - mid; out[:, 1] = 0; out /= np.linalg.norm(out, axis=1, keepdims=True) + 1e-9
    fold = (np.einsum("ij,ij->i", n, out) < -.15) & (c[:, 1] > .53) & (c[:, 1] < .79) & (np.abs(c[:, 2]) < .058) & (np.abs(n[:, 1]) < .9); near = np.zeros(len(v), bool); near[f[fold]] = True
    for _ in range(3): near[f[near[f].any(1)]] = True
    near &= (v[:, 1] < .80) & (v[:, 1] > .10); print("folded faces", int(fold.sum()), "points spread out", int(near.sum()))
    import scipy.sparse as sp
    from scipy.sparse.linalg import spsolve
    L = laplacian(len(v), f).tocsr(); i = np.flatnonzero(near); o = np.flatnonzero(~near)
    for who in ("female", "male"): x = b[who].copy(); A = L[i]; x[i] = spsolve(A[:, i].tocsc(), -(A[:, o] @ x[o])); b[who] = x
    # Strap and hem edges of the generated base layer are smoothed away; the layer itself is painted.
    for who, crotch, neck, cut in (("female", .50, .824, .43), ("male", .425, .781, .345)):
        x = b[who]; L = laplacian(len(x), f); z = np.abs(x[:, 2]); up = np.clip((x[:, 1] - cut) / .03, 0, 1) * np.clip((neck - .004 - x[:, 1]) / .012, 0, 1) * np.clip((.135 - z) / .03, 0, 1); up[b["neck"]] = 0
        for _ in range(26):
            for by in (.55, -.50): x = x - (by * up)[:, None] * (L @ x)
        fr = np.clip((x[:, 0] - .0) / .015, 0, 1) * np.clip((.055 - z) / .02, 0, 1) * np.clip(1 - np.abs(x[:, 1] - (.752 if who == "female" else .690)) / .045, 0, 1) ** .5  # the old neckline left a crease on the breastbone
        for _ in range(40): x = x - (.5 * fr)[:, None] * (L @ x)
        print(who, "smoothed by up to %.4f" % np.linalg.norm(x - b[who], axis=1).max()); b[who] = x
    v = b["female"]; m = trimesh.Trimesh(v, f, process=False); n, c = m.face_normals, m.triangles_center; z = np.abs(c[:, 2]); side = (c[:, 2] > 0).astype(int)
    part = np.zeros(len(f), int); arm = (z > .115) & (c[:, 1] > .70); hand = arm & (z > .383); leg = (c[:, 1] < .505) & (z > .004) & ~arm; foot = c[:, 1] < .045
    part[arm] = 1 + side[arm]; part[hand] = 3 + side[hand]; part[leg] = 5 + side[leg]; part[foot] = 7 + side[foot]
    back = np.zeros(len(f), int); back[~arm & ~foot] = n[~arm & ~foot, 0] < 0; back[arm] = n[arm, 1] < 0; back[foot] = n[foot, 1] < -.55
    # Limbs open along one line on the inside only.
    label = part * 2 + back; label = settle(v, f, label, 6); cuts = label_seams(f, label); keep = set()
    for a, d in cuts:
        p = (v[a] + v[d]) / 2; on = np.abs(p[2])
        outer_leg = p[1] < .49 and p[1] > .05 and on > .083; outer_arm = on > .125 and on < .375 and p[1] > .7 and p[0] < -.036
        if not (outer_leg or outer_arm): keep.add((a, d))
    for _ in range(4):  # no confetti: small islands join their surroundings
        m = trimesh.Trimesh(v, f, process=False); adj, edge = m.face_adjacency, np.sort(m.face_adjacency_edges, 1); cut = np.array([tuple(e) in keep for e in edge]); lab = np.zeros(len(f), int)
        for i, part_ in enumerate(trimesh.graph.connected_components(adj[~cut], nodes=np.arange(len(f)))): lab[part_] = i
        size = np.bincount(lab); pairs = {}
        for e, (p, q) in zip(edge[cut], adj[cut]):
            for x_, y_ in ((lab[p], lab[q]), (lab[q], lab[p])):
                if x_ != y_ and size[x_] < 40: pairs.setdefault(x_, {}).setdefault(y_, []).append(tuple(e))
        done = set()
        for x_, near in pairs.items():
            y_ = max(near, key=lambda k: len(near[k]) + (size[k] >= 40))
            if x_ not in done: keep -= set(near[y_]); done.add(y_)
    uv = unwrap(v, f, keep); b["uv"] = uv
    np.savez(work / "body_uv.npz", **b)
    # Head: one face-and-scalp sheet opened at the back.
    v, f = h["v_asi"], h["f"]; m = trimesh.Trimesh(v, f, process=False); c, n = m.triangles_center, m.face_normals
    label = np.zeros(len(f), int); half = settle(v, f, (c[:, 2] > -.0008).astype(int), 2); back = {e for e in label_seams(f, half) if (v[list(e)][:, 0] < -.02).all() and v[list(e)][:, 1].max() < .966}
    uv = unwrap(v, f, back)
    # The sheet is laid upright with the face magnified in its middle.
    face = label == 0; flat = uv[face].reshape(-1, 2); ids = f[face].ravel(); top, chin = np.argmax(v[:, 1]), h["r_lips"][3][6]; at = lambda i: flat[ids == i].mean(0); d = at(h["r_eyeR"][3][0]) - at(h["r_eyeL"][3][0]); ang = np.arctan2(d[1], d[0]); R = np.array([[np.cos(-ang), -np.sin(-ang)], [np.sin(-ang), np.cos(-ang)]]); p = flat @ R.T; mid = (at(h["r_eyeR"][3][0]) + at(h["r_eyeL"][3][0])) @ R.T / 2
    p -= mid; lip = (at(chin) @ R.T - mid)[1]; p *= -1 if lip > 0 else 1; w = np.abs(p[:, 0]).max(); half_eye = np.linalg.norm(d) / 2 / w; print("sheet: half width of the eyes %.3f of the sheet" % half_eye, "height", np.ptp(p[:, 1]) / w)
    grow = lambda t, k, r: np.sign(t) * (np.abs(t) + (k - 1) * r * np.tanh(np.abs(t) / r)) ; q = p / w; q = np.column_stack([grow(q[:, 0], 4.2, .24), grow(q[:, 1] + .13, 3.8, .24)])
    lo, hi = q.min(0), q.max(0); q = (q - lo) / (hi - lo); out = np.empty((len(f), 3, 2)); out[face] = (np.array([.004, .004]) + q * [.992, .992]).reshape(-1, 3, 2)
    h["uv"] = out; np.savez(work / "heads_uv.npz", **h)

if __name__ == "__main__": main(sys.argv[1])
