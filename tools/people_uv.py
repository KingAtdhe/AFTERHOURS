#!/usr/bin/env python3
"""UV maps of the shared head and body, and the smooth body under the clothes.

python tools/people_uv.py   (folders: PEOPLE_SOURCE, see people_fit.py)
Seams run where nobody looks: down the back of the head, round the ears, along
the sides of trunk, limbs and hands. The face gets extra texture space.
"""
import sys
from pathlib import Path
import bpy, bmesh
import numpy as np, trimesh
sys.path.insert(0, str(Path(__file__).parent))
from people_fit import folders, laplacian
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
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt
    from people_head import loops_of
    def renew(low, high, wide, sign):
        """Cut a patch of the trunk out and lay new faces between its visible points."""
        nonlocal f
        v = b["female"]; m = trimesh.Trimesh(v, f, process=False); c = m.triangles_center; hit = (c[:, 0] * sign > -.004) & (c[:, 1] > low) & (c[:, 1] < high) & (np.abs(c[:, 2]) < wide - .22 * np.clip(c[:, 1] - .745, 0, 1)); hit &= ~np.isin(f, b["neck"]).any(1)
        rest = f[~hit]; parts = trimesh.graph.connected_components(trimesh.Trimesh(v, rest, process=False).face_adjacency, nodes=np.arange(len(rest))); rest = rest[np.sort(max(parts, key=len))]; loop = max((l for l in loops_of(rest) if not np.isin(l, b["neck"]).any()), key=len); used = np.unique(rest)
        for who in ("female", "male"):
            y = b[who].copy()
            for _ in range(8): y[loop] = (np.roll(y[loop], 1, 0) + 2 * y[loop] + np.roll(y[loop], -1, 0)) / 4
            b[who] = y
        v = b["female"]
        cand = np.setdiff1d(np.unique(f[hit]), used); q = v[cand].copy(); q[:, 0] = sign * .5; loc, ray, _ = m.ray.intersects_location(q, np.tile([-sign * 1.0, 0, 0], (len(q), 1)), multiple_hits=False); x = np.full(len(q), 9.0); x[ray] = loc[:, 0]; cand = cand[np.abs(x - v[cand][:, 0]) < .0012]; keep = []
        for i in cand:
            if min((np.linalg.norm(v[i][1:] - v[j][1:]) for j in [*keep, *loop]), default=1) > .0062: keep.append(i)
        ids = np.concatenate([loop, np.array(keep, int)]); pts = [Vector((v[i][2], v[i][1])) for i in ids]; n = len(loop); p, _, tri, orig, *_ = delaunay_2d_cdt(pts, [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-9); assert all(orig), "the patch outline crosses itself"
        new = np.array([[ids[orig[k][0]] for k in t] for t in tri]); g = np.cross(v[new[:, 1]] - v[new[:, 0]], v[new[:, 2]] - v[new[:, 0]]); new[g[:, 0] * sign < 0] = new[g[:, 0] * sign < 0][:, ::-1]; f = np.vstack([rest, new]); print("patch renewed:", int(hit.sum()), "faces out,", len(new), "in"); return np.unique(new)
    fresh = renew(.60, .790, .070, 1); used, inv = np.unique(f, return_inverse=True); at = np.full(len(b["female"]), -1); at[used] = np.arange(len(used)); f = inv.reshape(-1, 3); b["neck"] = at[b["neck"]]; fresh = at[fresh]
    for who in ("female", "male"): b[who] = b[who][used]
    b["f"] = f; e = np.unique(np.sort(np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1), axis=0); print("handles left:", (1 - (len(used) - len(e) + len(f))) / 2)
    L = laplacian(len(used), f); w = np.zeros(len(used)); w[fresh] = 1
    for who in ("female", "male"):
        x = b[who]
        for _ in range(8):
            for by in (.55, -.45): x = x - (by * w)[:, None] * (L @ x)
        n = trimesh.Trimesh(x, f, process=False).face_normals[np.isin(f, fresh).all(1)]; print(who, "faces turned away:", int((n[:, 0] < 0).sum())); b[who] = x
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

if __name__ == "__main__": main(folders("build")[0])
