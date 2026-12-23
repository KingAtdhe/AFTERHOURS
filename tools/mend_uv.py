#!/usr/bin/env python3
"""Small faces that a low-poly step left without a place in the picture show one flat
colour. Here they take the picture from the good cloth right beside them.
python tools/mend_uv.py client/assets/garments/male_flannel_shirt.glb ..."""
import json, struct, sys
import numpy as np, trimesh
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import nearest
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)
for path in sys.argv[1:]:
    raw = bytearray(open(path, "rb").read()); n = struct.unpack_from("<I", raw, 12)[0]; j = json.loads(raw[20:20 + n]); base = 28 + n
    def view(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = np.dtype(CT[a["componentType"]]); c = NC[a["type"]]; return np.ndarray((a["count"], c), t, raw, base + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or c * t.itemsize, t.itemsize))
    p = j["meshes"][0]["primitives"][0]; v = view(p["attributes"]["POSITION"]).astype(float); uv = view(p["attributes"]["TEXCOORD_0"]); f = view(p["indices"]).reshape(-1, 3).astype(int); assert uv.dtype == np.float32
    c = v[f]; area = np.linalg.norm(np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]), axis=1); u = uv[f].astype(float); e, g = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; flat = np.abs(e[:, 0] * g[:, 1] - e[:, 1] * g[:, 0]); ratio = flat / np.maximum(area, 1e-12); bad = ratio < .06 * np.median(ratio); good = trimesh.Trimesh(v, f[~bad], process=False); lone = np.setdiff1d(np.unique(f[bad]), np.unique(f[~bad]))
    # Corners shared with good faces keep their place; one far away from the others would smear, so such faces are led by their loose corners.
    q, d, t = nearest(good, v[lone], 24); b = np.nan_to_num(trimesh.triangles.points_to_barycentric(good.triangles[t], q), nan=1 / 3); uv[lone] = np.einsum("ij,ijk->ik", b, uv[good.faces[t]].astype(float)); open(path, "wb").write(raw); print(Path(path).name, "faces", len(f), "without picture", int(bad.sum()), "corners moved", len(lone))
