#!/usr/bin/env python3
"""Which triangles of the shared body every garment hides.

python tools/people_covers.py   (folders: PEOPLE_SOURCE, see people_fit.py)
godot --headless --path client -s ../tools/build_covers.gd
Run it again after a garment was added or fitted anew. It is the counterpart of
the *_mask.png files, which belong to the Studio characters with their own clothes.
"""
import json, sys
from pathlib import Path
import numpy as np, trimesh
sys.path.insert(0, str(Path(__file__).parent))
from people_fit import folders
from fit_garment import OUT, RECIPES as BOUGHT, MALE, HIS_Y, from_him, load, covered, nearest

from people_clothes import RECIPES as OWN
from person_recipes import RECIPES as FITTED, SHOES
RECIPES = BOUGHT | OWN | FITTED | {k: dict(v, slot="shoes") for k, v in SHOES.items()}

def main(work, out):
    result = {}
    for who in ("female", "male"):
        b = np.load(Path(work) / f"body_{who}.npz"); body = dict(v=b["v"], f=b["f"]); v, f = b["v"], b["f"]; him = who == "male"; h = (lambda y: float(np.interp(y, *HIS_Y))) if him else (lambda y: y); w, inv = np.unique(v.round(5), axis=0, return_inverse=True); adj = trimesh.Trimesh(w, inv.ravel()[f], process=False).face_adjacency
        for path in sorted(OUT.glob(f"{who}_*.glb")):
            name = path.stem[len(who) + 1:]; r = RECIPES.get(name, {}) | (MALE.get(name, {}) if him else {}); q = load(path); hide = covered(body, q)
            if r.get("slot") == "shoes": hide = (v[f][..., 1] < h(r.get("inside", .062))).all(1) | hide & (v[f][..., 1] < h(r["top"]) - .006).all(1)
            else:
                if "hide" in r: hide |= r["hide"](from_him(v) if him else v)[f].all(1)
                if "skirt" in r and name in FITTED: hide |= ((v[f][..., 1] < h(.60)) & (np.abs(v[f][..., 2]) < .17)).all(1)
                if r.get("slot") == "bottom": hide &= (v[f][..., 1].max(1) < h(.585)) | (v[f][..., 0].mean(1) > -.01)  # bending bares the small of the back
                if "bare" in r and r.get("slot") != "shoes": hide &= (v[f][..., 1] > h(r["bare"])).all(1)
                hide &= (v[f][..., 1].mean(1) < h(.775)) | covered(body, q, .016)  # inside an open collar the neck stays
                c = v[f].mean(1); near = nearest(trimesh.Trimesh(q["v"], q["f"], process=False), c)[1] < .008; hide |= near & (c[:, 1] >= h(.775)) & (c[:, 1] < h(.835)) & ((c[:, 0] < -.030) | (np.abs(c[:, 2]) > .055)) & (r.get("slot") == "top")  # shoulders and back must not come through
                if "hood" in r: hide |= (c[:, 0] < -.020) & (c[:, 1] > h(.775)) & (c[:, 1] < h(r["hood"]))  # the nape under a hood
                hide &= (np.abs(v[f][..., 2]) < (.366 if him else .374)).all(1)
                if r.get("sleeveless") or name in ("ribbed_top", "summer_dress"):  # skin beside a strap or an armhole stays, one row under the cloth as well
                    low = c[:, 1] < h(.70); hide = hide & low | covered(body, q)
                    for _ in range(2): n = np.bincount(adj.ravel(), ~hide[adj[:, ::-1].ravel()], len(f)); hide &= low | (n < .5)
            for _ in range(3): n = np.bincount(adj.ravel(), hide[adj[:, ::-1].ravel()], len(f)); hide = (hide | (n >= 2.9)) & ~(n < .5)  # no single triangles left over
            bits = np.packbits(hide, bitorder="little"); result[f"{who}_{name}"] = bits.tolist(); print(who, name, int(hide.sum()), "of", len(f))
    Path(out).write_text(json.dumps(result))

if __name__ == "__main__": main(*folders("build", "build/covers.json")[:2])
