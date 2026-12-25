#!/usr/bin/env python3
"""Author the paired emotes and write them as raw tracks, like make_emotes.py.

python tools/make_duets.py <folder with <who>-avatar-mobile.glb> <output folder> [duet ...]
godot --headless --path client -s ../tools/build_emotes.gd -- <output folder> duets

The choreography is in duet_moves.py. Each role is solved for every pair of
characters: first both bodies without arms, then the arms, whose hands go to
places both share, or to the partner's moving back, shoulder or waist. Clips are
named <duet>_<role>_<partner>, e.g. "handshake_a_male". Directions are in the
character's own frame: +X forward, +Y up, +Z to the right.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, str(Path(__file__).parent))
from make_emotes import Body, FPS, BACK, CHEST, solve

# Metres per model unit and the small turn of the model in the game (imported_model.gd).
SIZE = {"female": 1.81874, "male": 1.91525}; TURN = {"female": 0.0, "male": 1.4977}

def stand(duet, role):
    """Place and heading of a role around the middle of the pair: x along the line
    from a to b, z to the right of it. Must match client/actor/duets.gd."""
    k = -1 if role == "a" else 1
    if duet.get("way") == "side": return np.array([0, 0, k * duet["gap"] / 2]), 0.0
    if duet.get("way") == "back": return np.array([k * duet["gap"] / 2, 0, 0]), (180.0 if role == "a" else 0.0)
    return np.array([k * duet["gap"] / 2, 0, 0]), (0.0 if role == "a" else 180.0)

class Frame:
    """Between model units of one character and metres around the pair."""
    def __init__(self, duet, role, who):
        self.at, yaw = stand(duet, role); self.turn = R.from_euler("y", yaw + TURN[who], degrees=True); self.size = SIZE[who]
    def out(self, p): return self.turn.apply(np.asarray(p) * self.size) + self.at
    def into(self, p): return self.turn.inv().apply(np.asarray(p) - self.at) / self.size

def spots(body, solved, frame):
    """Named places on a solved body: position (pair metres) and rotation over time."""
    t, q, p = solved; B = body.id; G, P = body.place(q, p); out = {}; S = body.who
    def on(bone, at): Q = G[B[bone]] * body.F0[B[bone]].inv()[0]; return frame.out(P[B[bone]] + Q.apply(np.array(at) - body.P0[B[bone]])), frame.turn * Q
    top = body.P0[B["LeftArm"]][1]; mid = (body.P0[B["Spine"]][1] + body.P0[B["Hips"]][1]) / 2
    out["back"] = on("Spine2", [BACK[S], top, 0]); out["waist"] = on("Spine", [BACK[S] * .9, mid + .055, 0]); out["head"] = on("Head", body.P0[B["Head"]])
    for s, z in (("Left", -1), ("Right", 1)): out["shoulder" + s[0]] = on("Spine2", [0, top + .030, body.P0[B[s + "Arm"]][2] * .80])
    return out

def perform(bodies, name, duet, who):
    """who: {"a": character, "b": character} -> {role: solved clip}."""
    frames = {r: Frame(duet, r, who[r]) for r in "ab"}; T = int(round(duet["length"] * FPS)) + 1; t = np.arange(T) / FPS; plan = {}
    for r in "ab":
        e = dict(length=duet["length"], loop=duet.get("loop", False), sink=1, metre=SIZE[who[r]]); e.update(duet.get("both", {})); e.update(duet.get(r, {})); plan[r] = {k: (v(who[r]) if getattr(v, "per", False) else v) for k, v in e.items()}
    for r in "ab": plan[r].setdefault("life", .55 if name.startswith("pose") or name.endswith("stand") else 0 if name.startswith(("dance", "arm_", "hug")) or name.endswith("walk") else .35); plan[r]["name"] = r if duet.get("loop") else ""
    if "tune" in duet: duet["tune"](plan, who)
    bare = {r: solve(bodies[who[r]], {k: v for k, v in plan[r].items() if k not in ("Left", "Right", "Left+", "Right+")}) for r in "ab"}; result = {}
    for r in "ab":
        o = "b" if r == "a" else "a"; f = frames[r]; e = plan[r]; e["spots"] = {}
        for key, (at, Q) in spots(bodies[who[o]], bare[o], frames[o]).items(): e["spots"]["@" + key] = (f.into(at), f.turn.inv() * Q * R.from_euler("y", 0))
        flat = R.from_quat(np.tile((f.turn.inv() * R.from_euler("y", stand(duet, r)[1], degrees=True)).as_quat(), (T, 1)))
        for key, path in duet.get("meet", {}).items(): e["spots"][key] = (f.into(np.broadcast_to(path(t) if callable(path) else np.array(path, float), (T, 3))), flat)
        # Directions towards the partner's body are written in the character's own frame.
        for key in list(e["spots"]):
            if key.startswith("@"): e["spots"][key + "="] = (e["spots"][key][0], flat)
        result[r] = solve(bodies[who[r]], e)
    return result

def main(folder, out, only):
    from duet_moves import DUETS
    bodies = {w: Body(str(Path(folder) / f"{w}-avatar-mobile.glb"), w) for w in SIZE}; heads = {w: [] for w in SIZE}; blobs = {w: bytearray() for w in SIZE}
    for name, duet in DUETS.items():
        if only and name not in only: continue
        for a in SIZE:
            for b in SIZE:
                done = perform(bodies, name, duet, {"a": a, "b": b})
                for role, me, other in (("a", a, b), ("b", b, a)):
                    if duet.get("same") and role == "b": continue   # both do the same: one clip
                    t, q, p = done[role]; by = 2 if duet.get("coarse") or name.startswith("pose") or name.endswith("stand") else 1; t = t[::by]; q = {i: q[i][::by] for i in q}; p = {i: p[i][::by] for i in p}; body = bodies[me]; tracks = []
                    for n, i in body.id.items():
                        full = body.nodes[i].get("name", "")
                        if not full.startswith("mixamorig:") or n.endswith(("4", "_End")): continue
                        v = q[i].copy()
                        for k in range(1, len(v)):
                            if v[k] @ v[k - 1] < 0: v[k] *= -1
                        tracks.append([full, "r"]); blobs[me] += v.astype("<f4").tobytes()
                    tracks.append(["mixamorig:Hips", "p"]); blobs[me] += p[body.id["Hips"]].astype("<f4").tobytes()
                    heads[me].append(dict(name=f"{name}_{role}_{other}", frames=len(t), fps=FPS // by, loop=bool(duet.get("loop", False)), tracks=tracks))
        print(name, f"{duet['length']:.2f} s", flush=True)
    for w in SIZE:
        j = json.dumps(heads[w]).encode(); Path(out, w + ".bin").write_bytes(struct.pack("<I", len(j)) + j + bytes(blobs[w]))

if __name__ == "__main__": main(sys.argv[1], sys.argv[2], sys.argv[3:])
