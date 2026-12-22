#!/usr/bin/env python3
"""Make the phone version of Street 01: python tools/lighten_street.py <full street.glb>

Every material is reduced on its own, the face least; skin weights, texture
coordinates and materials stay, shading is taken from the full model.
Needs Blender's Python module (pip install bpy) and scipy.
"""
import json, sys
from pathlib import Path
import bpy  # must load before bmesh
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb
from optimise_assets import write

# share of the triangles kept, by material name
KEEP = {"Brass": .24, "Reference | cloth and portrait": .50, "Graphite leather": .42, "Brushed nickel": .30, "Nappa edges": .40, "Washed denim": .42, "Espresso | flowing strands": .34, "Warm tan": .34, "Natural nail": .16, "Rubber": .34}

def reduce(pos, nor, uv, J, W, f, share, bones):
    w, inv = np.unique(pos.round(5), axis=0, return_inverse=True); inv = inv.ravel(); t = inv[f]; ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2]); f, t = f[ok], t[ok]
    first = np.zeros(len(w), int); first[inv] = np.arange(len(inv)); me = bpy.data.meshes.new("m"); me.from_pydata(w.tolist(), [], t.tolist()); me.validate(); ob = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(ob)
    if len(me.polygons) != len(t):  # doubled faces were dropped: match corners again
        seen = {tuple(sorted(a)): i for i, a in reversed(list(enumerate(t.tolist())))}; order = np.array([seen[tuple(sorted(p.vertices))] for p in me.polygons]); f, t = f[order], t[order]
    layer = me.uv_layers.new(name="uv"); at = {}
    for i, p in enumerate(me.polygons):
        corner = dict(zip(t[i], f[i]))
        for l in p.loop_indices: layer.data[l].uv = uv[corner[me.loops[l].vertex_index]]
    full = np.zeros((len(w), bones)); np.add.at(full, (np.arange(len(w))[:, None], J[first]), W[first]); groups = [ob.vertex_groups.new(name=str(b)) for b in range(bones)]
    for v, b in zip(*np.nonzero(full > .001)): groups[b].add([int(v)], float(full[v, b]), "REPLACE")
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = share; m.use_collapse_triangulate = True
    done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); done.calc_loop_triangles(); V = np.array([v.co for v in done.vertices]); L = np.array([x.loops for x in done.loop_triangles]); lv = np.array([l.vertex_index for l in done.loops]); lu = np.array([d.uv for d in done.uv_layers[0].data])
    G = np.zeros((len(V), bones))
    for i, v in enumerate(done.vertices):
        for g in v.groups: G[i, g.group] = g.weight
    # Shading: the full model's normal nearby that faces the same way as the triangle, so edges stay crisp.
    p = V[lv[L]]; n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12; c = L.ravel(); near = cKDTree(pos).query(V[lv[c]], 12)[1]; fit = np.einsum("ijk,ik->ij", nor[near], np.repeat(n, 3, 0)); d = np.linalg.norm(pos[near] - V[lv[c]][:, None], axis=2)
    N = nor[near[np.arange(len(c)), (fit - d * 40 * (fit > .3)).argmax(1)]]; weak = np.einsum("ij,ij->i", N, np.repeat(n, 3, 0)) < .2; N[weak] = np.repeat(n, 3, 0)[weak]
    key = np.column_stack([lv[c], lu[c].round(4), N.round(2)]); _, pick, idx = np.unique(key, axis=0, return_index=True, return_inverse=True); j = np.argsort(-G[lv[c]][pick], 1)[:, :4]; g = np.take_along_axis(G[lv[c]][pick], j, 1); g /= g.sum(1, keepdims=True) + 1e-12
    bpy.data.objects.remove(ob); return V[lv[c]][pick], N[pick], lu[c][pick], j, g, idx.reshape(-1, 3)

def main(source, out=Path("client/actor/street.glb")):
    g = Glb(source); j = json.loads(json.dumps(g.j)); bones = len(j["skins"][0]["joints"]); blob, views, acc = b"", [], []
    def put(a, kind, comp, target=None, box=False):
        nonlocal blob
        a = np.ascontiguousarray(a); views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, **({"target": target} if target else {}))); blob += a.tobytes() + b"\0" * (-a.nbytes % 4)
        acc.append(dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=kind, **(dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if box else {}))); return len(acc) - 1
    total = 0
    for p in j["meshes"][0]["primitives"]:
        a = p["attributes"]; name = j["materials"][p["material"]]["name"]; f = g.acc(p["indices"]).reshape(-1, 3).astype(int)
        v, n, uv, J, W, t = reduce(*(g.acc(a[k]).astype(float) for k in ("POSITION", "NORMAL", "TEXCOORD_0")), g.acc(a["JOINTS_0"]).astype(int), g.acc(a["WEIGHTS_0"]).astype(float), f, KEEP[name], bones)
        print(f"{name}: {len(f)} -> {len(t)}"); total += len(t); f32 = np.float32
        p["attributes"] = dict(POSITION=put(v.astype(f32), "VEC3", 5126, 34962, True), NORMAL=put(n.astype(f32), "VEC3", 5126, 34962), TEXCOORD_0=put(uv.astype(f32), "VEC2", 5126, 34962), JOINTS_0=put(J.astype(np.uint8), "VEC4", 5121, 34962), WEIGHTS_0=put(W.astype(f32), "VEC4", 5126, 34962)); p["indices"] = put(t.astype(np.uint16).ravel(), "SCALAR", 5123, 34963)
    s = j["skins"][0]; s["inverseBindMatrices"] = put(g.acc(s["inverseBindMatrices"]).astype(np.float32), "MAT4", 5126); j |= dict(accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))]); write(out, j, blob); print("total", total)

if __name__ == "__main__": main(sys.argv[1])
