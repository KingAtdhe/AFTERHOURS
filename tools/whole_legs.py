#!/usr/bin/env python3
"""Whose trousers go under whose upper clothes: writes client/actor/whole_legs_data.gd.

python tools/whole_legs.py [--show]      after tools/whole_parts.py measure (build/parts_<name>.bin)
Only clothes that hang over the waist are listed as upper ones (HANGS). The trousers have to
reach up to the hem, a gap of a few centimetres is closed by whole_legs.gd; the legs may not
become much longer or shorter than they were made. NOT holds pairs that did not look right.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import whole_view as V
HANGS = "lena ines nadia yuki freya mei hana aisha dante malik kai rio leon theo kofi rafael tomas andre elio marcus dario ravi lars jamal hiro noah diego samir tane milo zuri".split()
LENT = None
NOT = {"aisha": ["tess", "yuki", "carmen"]}   # the tunic hides short ones: as if there were none
GAP = .020    # of a height of one: how much of the trousers may be missing under the hem

def head(name):
    b = (V.BUILD / f"parts_{name}.bin").read_bytes(); return json.loads(b[4:4 + struct.unpack("<I", b[:4])[0]])

def main():
    names = sorted(p.stem for p in V.PICTURES.glob("*.res")); W = {n: head(n).get("waist") for n in names}; H = {n: V.load(n)[0] for n in names}; out = {}
    for a in names:
        if a not in HANGS or not W[a]: continue
        good = []
        for b in names:
            if a == b or not W[b] or H[a]["who"] != H[b]["who"] or b in NOT.get(a, []): continue
            A, B = H[a]["joints"], H[b]["joints"]; up = A["Hips"][1] - B["Hips"][1]; gap = np.array(W[a]["hem"]) - np.array(W[b]["rim"]) - up
            long = (A["LeftUpLeg"][1] - B["LeftFoot"][1]) / (B["LeftUpLeg"][1] - B["LeftFoot"][1])
            if "--show" in sys.argv: print(f"{a:8} {b:8} gap {np.percentile(gap, 90):.3f} long {long:.2f}")
            if np.percentile(gap, 90) < GAP and .84 < long < 1.18: good.append(b)
        if good: out[a] = good
    text = "extends RefCounted\n## Written by tools/whole_legs.py: under whose upper clothes whose trousers can be worn.\nconst UNDER := {\n" + ",\n".join(f'\t"{a}":' + json.dumps(g, separators=(",", ":")) for a, g in out.items()) + "}\n"
    (Path(__file__).parent.parent / "client/actor/whole_legs_data.gd").write_text(text); print(sum(map(len, out.values())), "pairs of", len(out), "upper clothes")

if __name__ == "__main__": main()
