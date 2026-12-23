#!/usr/bin/env python3
"""Finds eyes, lips and nose of a generated head and writes them for people_head.py.

python tools/people_marks.py draw <name>    front picture of raw/dec_head_<name>.glb -> build/marks_<name>.png
<python with mediapipe 0.10.x> tools/people_marks.py find <name>   -> tools/people_marks.json
The heads face +x. A point in the picture is (pixel x, pixel y) with at = (z of the
left edge, y of the top edge, units per pixel), as in people_head.LANDMARKS.
"""
import json, os, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent; ROOT = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")); SIZE = 1000
LINES = dict(
 eyeR=[[33, 246, 161, 160, 159, 158, 157, 173, 133], [33, 7, 163, 144, 145, 153, 154, 155, 133]],
 eyeL=[[263, 466, 388, 387, 386, 385, 384, 398, 362], [263, 249, 390, 373, 374, 380, 381, 382, 362]],
 lips=[[61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291], None, [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291]], nose=[168, 4, 129, 358, 2])
IN_UP, IN_LOW = [191, 80, 81, 82, 13, 312, 311, 310, 415], [95, 88, 178, 87, 14, 317, 402, 318, 324]

def draw(name):
    import trimesh
    sys.path.insert(0, str(HERE)); from fit_garment import load
    q = load(ROOT / "raw" / f"dec_head_{name}.glb"); v = q["v"]; m = trimesh.Trimesh(v, q["f"], process=False); lo, hi = v.min(0), v.max(0); mid = (lo[2] + hi[2]) / 2
    face = v[v[:, 0] > lo[0] + (hi[0] - lo[0]) * .75]; k = (hi[1] - lo[1]) * .80 / SIZE; z0, y0 = mid + k * SIZE / 2, hi[1] + .01
    gy, gx = np.mgrid[0:SIZE, 0:SIZE]; o = np.column_stack([np.full(SIZE * SIZE, hi[0] + 1), (y0 - (gy + .5) * k).ravel(), (z0 - (gx + .5) * k).ravel()]); loc, ray, tri = m.ray.intersects_location(o, np.tile([-1., 0, 0], (len(o), 1)), multiple_hits=False)
    import trimesh.triangles as tt
    bc = tt.points_to_barycentric(m.triangles[tri], loc); uv = np.einsum("ij,ijk->ik", bc, q["uv"][q["f"][tri]]) % 1; tex = np.asarray(q["base"].convert("RGB")); c = tex[(uv[:, 1] * tex.shape[0]).astype(int).clip(0, tex.shape[0] - 1), (uv[:, 0] * tex.shape[1]).astype(int).clip(0, tex.shape[1] - 1)].astype(float)
    n = m.face_normals[tri]; light = .55 + .45 * np.clip(n @ np.array([.8, .55, .25]), 0, 1); img = np.full((SIZE * SIZE, 3), 150, np.uint8); img[ray] = np.clip(c * light[:, None] * 1.1, 0, 255); Image.fromarray(img.reshape(SIZE, SIZE, 3)).save(ROOT / "build" / f"marks_{name}.png")
    (ROOT / "build" / f"marks_{name}.json").write_text(json.dumps([float(z0), float(y0), float(k)])); print(name, "bounds", lo.round(3), hi.round(3), len(q["f"]), "triangles")

def find(name):
    import mediapipe as mp
    from PIL import ImageDraw
    im = Image.open(ROOT / "build" / f"marks_{name}.png"); a = np.asarray(im)
    with mp.solutions.face_mesh.FaceMesh(static_image_mode=True, max_num_faces=1, refine_landmarks=True, min_detection_confidence=.2) as net: r = net.process(a)
    if not r.multi_face_landmarks: raise SystemExit("no face found in " + name)
    P = np.array([[p.x * SIZE, p.y * SIZE] for p in r.multi_face_landmarks[0].landmark]); out = {k: [P[l].round(1).tolist() if l else None for l in v] if k != "nose" else P[v].round(1).tolist() for k, v in LINES.items()}
    out["lips"][1] = np.vstack([P[61], (P[IN_UP] + P[IN_LOW]) / 2, P[291]]).round(1).tolist(); out["at"] = json.loads((ROOT / "build" / f"marks_{name}.json").read_text())
    store = HERE / "people_marks.json"; every = json.loads(store.read_text()) if store.exists() else {}; every[name] = out; store.write_text(json.dumps(every, separators=(",", ":")).replace('},"', '},\n"') + "\n")
    d = ImageDraw.Draw(im); [d.line([tuple(p) for p in l], fill=(0, 255, 80), width=1) for k in ("eyeR", "eyeL", "lips") for l in out[k]]; [d.ellipse([p[0] - 3, p[1] - 3, p[0] + 3, p[1] + 3], outline=(255, 40, 40)) for p in out["nose"]]; im.save(ROOT / "build" / f"marked_{name}.png")

if __name__ == "__main__": {"draw": draw, "find": find}[sys.argv[1]](sys.argv[2])
