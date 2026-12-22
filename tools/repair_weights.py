#!/usr/bin/env python3
"""Repair stray skin weights in a Studio character, in place.

Auto-rigging tied a few hair points to far-away bones, which pulled thin spikes
out of the head when running or sitting. A point whose bones disagree with all
of its neighbours takes the neighbours' weights.
"""
import struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb

for name in sys.argv[1:]:
    g = Glb(name); a = g.j["meshes"][0]["primitives"][0]["attributes"]
    v, j, w = (g.acc(a[k]) for k in ("POSITION", "JOINTS_0", "WEIGHTS_0"))
    W = np.zeros((len(v), len(g.j["skins"][0]["joints"]))); np.add.at(W, (np.arange(len(v))[:, None], j.astype(int)), w)
    dist, idx = cKDTree(v).query(v, 28)
    around = np.median(W[idx], 1); around /= around.sum(1, keepdims=True) + 1e-9
    far = np.abs(W - around).sum(1)
    bad = np.flatnonzero((far > 1.0) & (dist[:, -1] < .03) & (v[:, 1] > .80 * v[:, 1].max()))
    nj, nw = j.copy(), w.astype(np.float32).copy()
    top = np.argsort(-around[bad], 1)[:, :4]; tw = np.take_along_axis(around[bad], top, 1)
    nj[bad], nw[bad] = top, tw / tw.sum(1, keepdims=True)
    raw = bytearray(Path(name).read_bytes()); start = len(raw) - len(g.b)
    for key, data in (("JOINTS_0", nj), ("WEIGHTS_0", nw)):
        acc = g.j["accessors"][a[key]]; view = g.j["bufferViews"][acc["bufferView"]]
        off = start + view.get("byteOffset", 0) + acc.get("byteOffset", 0); step = view.get("byteStride") or data[0].nbytes
        for i in bad: raw[off + i * step:off + i * step + data[i].nbytes] = data[i].tobytes()
    Path(name).write_bytes(raw); print(Path(name).name, "points repaired:", len(bad))
