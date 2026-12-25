#!/usr/bin/env python3
"""Rebuild the run, wave and sit clips inside a Studio character GLB.

python tools/fix_motion.py <source.glb> <output.glb>
run:  the generated sprint folds the body 34 degrees forward with flung arms;
      the trunk is raised over the same leg cycle and the arm swing is calmed.
wave: the generated wave is a seated gesture. This one is the standing idle
      with the right arm raised, elbow bent and the forearm waving.
sit:  only the upright part of the clip, played back and forth as a loop.
Always run it on the untouched export, never on its own output.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
sys.path.insert(0, str(Path(__file__).parent))
from glb import Glb

FPS = 30
UPRIGHT = dict(hips=9, spine=5, spine1=5, spine2=4)   # degrees of forward lean removed
ARM_SWING, SIT = .62, (.25, 1.45)
THIGH = (.088, .088)     # wrist height above the thigh bone, as a share of seated height
WAVE, RISE, FALL = 2.3, .38, .42

class Rig:
    def __init__(self, path):
        self.g = Glb(path); j = self.g.j; self.nodes = j["nodes"]
        self.parent = {c: i for i, n in enumerate(self.nodes) for c in n.get("children", [])}
        self.order = []
        def walk(i):
            self.order.append(i)
            for c in self.nodes[i].get("children", []): walk(c)
        for i in range(len(self.nodes)):
            if i not in self.parent: walk(i)
        self.id = {n.get("name", "").replace("mixamorig:", ""): i for i, n in enumerate(self.nodes)}
        self.clips = {a.get("name", str(k)): a for k, a in enumerate(j["animations"])}
    def rest(self, T): return {i: np.tile(n.get("rotation", [0, 0, 0, 1]), (T, 1)).astype(float) for i, n in enumerate(self.nodes)}
    def length(self, clip): return max(float(self.g.acc(s["input"]).max()) for s in self.clips[clip]["samplers"])
    def sample(self, clip, times):
        T = len(times); q = self.rest(T); p = {i: np.tile(n.get("translation", [0, 0, 0]), (T, 1)).astype(float) for i, n in enumerate(self.nodes)}
        for c in self.clips[clip]["channels"]:
            s = self.clips[clip]["samplers"][c["sampler"]]; n = c["target"]["node"]
            t, v = self.g.acc(s["input"]).ravel().astype(float), self.g.acc(s["output"]).astype(float); at = np.clip(times, t[0], t[-1])
            if c["target"]["path"] == "rotation": q[n] = Slerp(t, R.from_quat(v))(at).as_quat() if len(t) > 1 else np.tile(v[0], (T, 1))
            if c["target"]["path"] == "translation": p[n] = np.column_stack([np.interp(at, t, v[:, k]) for k in range(3)])
        return q, p
    def world(self, q):
        G = {}
        for i in self.order: G[i] = G[self.parent[i]] * R.from_quat(q[i]) if i in self.parent else R.from_quat(q[i])
        return G
    def place(self, q, p):
        G = self.world(q); P = {}
        for i in self.order: P[i] = P[self.parent[i]] + G[self.parent[i]].apply(p[i]) if i in self.parent else p[i]
        return G, P
    def local(self, G, i): return (G[self.parent[i]].inv() * G[i]).as_quat()

def mix(a, b, w):
    a, b = R.from_quat(a), R.from_quat(b); return (a * R.from_rotvec((a.inv() * b).as_rotvec() * np.reshape(w, (-1, 1)))).as_quat()

def run(rig):
    end = rig.length("run"); t = np.linspace(0, end, round(end * 60) + 1); q, p = rig.sample("run", t); G = rig.world(q); B = rig.id
    keep = {n: G[B[n]] for n in ("LeftUpLeg", "RightUpLeg", "Head")}
    def raise_(name, deg):  # +X is forward and Z sideways: a positive turn about Z lifts the chest
        G2 = rig.world(q); i = B[name]; q[i] = (G2[rig.parent[i]].inv() * R.from_euler("z", deg, degrees=True) * G2[i]).as_quat()
    raise_("Hips", UPRIGHT["hips"]); W = rig.world(q)
    for n in ("LeftUpLeg", "RightUpLeg"): W[B[n]] = keep[n]; q[B[n]] = rig.local(W, B[n])
    for n in ("Spine", "Spine1", "Spine2"): raise_(n, UPRIGHT[n.lower()])
    for side in ("Left", "Right"):
        for n, k in (("Shoulder", .6), ("Arm", ARM_SWING), ("ForeArm", .8), ("Hand", .6)):
            i = B[side + n]; mean = R.from_quat(q[i][:-1]).mean().as_quat(); q[i] = mix(np.tile(mean, (len(t), 1)), q[i], np.full(len(t), k))
        # Bring the flung elbows closer to the ribs.
        W = rig.world(q); i = B[side + "Arm"]; child = B[side + "ForeArm"]; axis = W[i].apply(np.array(rig.nodes[child]["translation"]) / np.linalg.norm(rig.nodes[child]["translation"]))
        out = axis.copy(); out[:, 2] *= .45; out[:, 1] -= .12; out /= np.linalg.norm(out, axis=1, keepdims=True); c = np.cross(axis, out); s = np.linalg.norm(c, axis=1, keepdims=True)
        W[i] = R.from_rotvec(c / (s + 1e-9) * np.arcsin(np.clip(s, 0, 1))) * W[i]; q[i] = rig.local(W, i)
    W = rig.world(q); W[B["Head"]] = R.from_euler("z", 4, degrees=True) * keep["Head"]; neck = B["Neck"]
    q[B["Head"]] = rig.local(W, B["Head"])
    # Split the turn of the head with the neck so it does not hinge at one joint.
    half = mix(rig.rest(len(t))[B["Head"]], q[B["Head"]], np.full(len(t), .5)); extra = R.from_quat(q[B["Head"]]) * R.from_quat(half).inv()
    q[neck] = (R.from_quat(q[neck]) * extra).as_quat(); W = rig.world(q); W[B["Head"]] = R.from_euler("z", 4, degrees=True) * keep["Head"]; q[B["Head"]] = rig.local(W, B["Head"])
    return t, q, p

def smooth(x): x = np.clip(x, 0, 1); return x * x * x * (x * (6 * x - 15) + 10)

def wave(rig):
    t = np.linspace(0, WAVE, round(WAVE * 60) + 1); q, p = rig.sample("idle", t); B = rig.id; T = len(t); W = rig.world(q); rest = rig.rest(T); F = rig.world(rest)
    env = np.minimum(smooth(t / RISE), smooth((WAVE - t) / FALL)); beat = np.sin(2 * np.pi * 1.75 * (t - .22)); lag = np.sin(2 * np.pi * 1.75 * (t - .22) - .7)
    base = F[B["RightArm"]].apply(np.array(rig.nodes[B["RightForeArm"]]["translation"])); side = np.sign(base[0, 2])
    along = np.array([0, 0, side]); turn = R.from_rotvec(np.array([0, 0, 1.0]) * np.pi / 2)  # front turns up: palm ends facing forward
    upper = np.array([.28, -.42, .86 * side]); upper /= np.linalg.norm(upper); c = np.cross(along, upper); s = np.linalg.norm(c); swing = R.from_rotvec(c / s * np.arcsin(s))
    chest = W[B["Spine2"]] * F[B["Spine2"]].inv(); frame = chest * swing * turn
    # Forearm: straight up, tipping in and out; the hinge is the forward axis.
    rest_fore = base[0] / np.linalg.norm(base[0]); fore0 = (swing * turn).apply(rest_fore)
    tip = np.radians(12 + 17 * beat); target = np.column_stack([np.full(T, .16), np.cos(tip), side * np.sin(tip)]); target /= np.linalg.norm(target, axis=1, keepdims=True)
    c = np.cross(np.tile(fore0, (T, 1)), target); s = np.linalg.norm(c, axis=1); d = target @ fore0; bend = R.from_rotvec(c / s[:, None] * np.arctan2(s, d)[:, None])
    goal = {i: W[i] for i in W}; goal[B["RightArm"]] = frame * F[B["RightArm"]]; goal[B["RightForeArm"]] = chest * bend * swing * turn * F[B["RightForeArm"]]
    wrist = R.from_rotvec(np.outer(np.radians(11 * lag) * side, [1, 0, 0])); goal[B["RightHand"]] = chest * wrist * bend * swing * turn * F[B["RightHand"]]
    for n in ("RightArm", "RightForeArm", "RightHand"): q[B[n]] = mix(q[B[n]], rig.local(goal, B[n]), env)
    for n, i in B.items():
        if n.startswith("RightHand") and n != "RightHand": q[i] = mix(q[i], rest[i], env * .85)
    def lean(name, axis, deg):
        G = rig.world(q); i = B[name]; q[i] = (G[rig.parent[i]].inv() * R.from_rotvec(np.outer(np.radians(deg) * env, axis)) * G[i]).as_quat()
    lean("RightShoulder", [side, 0, 0], np.full(T, -7)); lean("Spine1", [1, 0, 0], np.full(T, -2.5 * side)); lean("Head", [1, 0, 0], 5 * side + 1.2 * lag)
    return t, q, p

def reach(rig, q, p, side, target, palm):
    """Two-bone arm: put the wrist on target with the elbow out and back."""
    B = rig.id; a, f, h = (B[side + n] for n in ("Arm", "ForeArm", "Hand")); G, P = rig.place(q, p); z = np.sign(P[a][0, 2])
    l1 = np.linalg.norm(P[f] - P[a], axis=1); l2 = np.linalg.norm(P[h] - P[f], axis=1); d = target - P[a]; n = np.linalg.norm(d, axis=1); r = np.minimum(n, (l1 + l2) * .995); d /= n[:, None]
    pole = np.tile([-.75, -.15, .65 * z], (len(d), 1)); pole -= (pole * d).sum(1, keepdims=True) * d; pole /= np.linalg.norm(pole, axis=1, keepdims=True)
    c = (l1 ** 2 + r ** 2 - l2 ** 2) / (2 * l1 * r); elbow = P[a] + d * (l1 * c)[:, None] + pole * (l1 * np.sqrt(np.clip(1 - c * c, 0, 1)))[:, None]; wrist = P[a] + d * r[:, None]
    def aim(frm, to):
        frm = frm / np.linalg.norm(frm, axis=1, keepdims=True); to = to / np.linalg.norm(to, axis=1, keepdims=True); ax = np.cross(frm, to); s = np.linalg.norm(ax, axis=1)
        return R.from_rotvec(ax / (s[:, None] + 1e-9) * np.arctan2(s, (frm * to).sum(1))[:, None])
    G[a] = aim(P[f] - P[a], elbow - P[a]) * G[a]; q[a] = rig.local(G, a); G, P = rig.place(q, p)
    G[f] = aim(P[h] - P[f], wrist - P[f]) * G[f]; q[f] = rig.local(G, f); G, P = rig.place(q, p)
    G[h] = palm; q[h] = rig.local(G, h)

def sit(rig):
    a, b = SIT; long = 5.2; t = np.linspace(0, long, round(long * FPS) + 1); q, p = rig.sample("sit", a + (b - a) * (.5 - .5 * np.cos(2 * np.pi * t / long))); B = rig.id
    breath = np.sin(2 * np.pi * 2 * t / long); look = np.sin(2 * np.pi * t / long)
    for name, axis, deg in (("Spine1", [0, 0, 1], .9 * breath), ("Head", [0, 1, 0], 5 * look), ("Head", [0, 0, 1], -.6 * breath)):
        G = rig.world(q); i = B[name]; q[i] = (G[rig.parent[i]].inv() * R.from_rotvec(np.outer(np.radians(deg), axis)) * G[i]).as_quat()
    F = rig.world(rig.rest(len(t))); G, P = rig.place(q, p); size = float(np.ptp([P[B["HeadTop_End"]][0, 1], P[B["LeftFoot"]][0, 1]]))
    for side in ("Left", "Right"):  # the generated hands sank between the thighs
        hip, knee = P[B[side + "UpLeg"]], P[B[side + "Leg"]]; along = knee - hip; along /= np.linalg.norm(along, axis=1, keepdims=True); z = np.sign(hip[0, 2])
        target = hip + (knee - hip) * .56 + np.array([0, THIGH[side == "Right"] * size, -.004 * z])
        yaw = R.from_rotvec([0, np.radians(82) * z, 0]); pitch = R.from_rotvec(np.column_stack([0 * along[:, 0], 0 * along[:, 0], np.arctan2(along[:, 1], along[:, 0]) - .10]))
        reach(rig, q, p, side, target, pitch * yaw * F[B[side + "Hand"]])
        for n, i in B.items():
            if n.startswith(side + "Hand") and n != side + "Hand": q[i] = mix(rig.rest(len(t))[i], q[i], np.full(len(t), .35))
    return t, q, p

def main(source, out):
    rig = Rig(source); j = rig.g.j; blob = bytearray(rig.g.b); blob += b"\0" * (-len(blob) % 4)
    def add(a, kind):
        a = np.ascontiguousarray(a, np.float32); j["bufferViews"].append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes)); blob.extend(a.tobytes())
        d = dict(bufferView=len(j["bufferViews"]) - 1, componentType=5126, count=len(a), type=kind)
        if kind == "SCALAR": d |= dict(min=[float(a.min())], max=[float(a.max())])
        j["accessors"].append(d); return len(j["accessors"]) - 1
    for name, make in (("run", run), ("wave", wave), ("sit", sit)):
        t, q, p = make(rig); clip = rig.clips[name]; inp = add(t, "SCALAR"); samplers, channels = [], []
        for c in clip["channels"]:
            n, path = c["target"]["node"], c["target"]["path"]
            if path == "scale": continue
            v = q[n].copy() if path == "rotation" else p[n]
            if path == "rotation":
                for k in range(1, len(v)):
                    if v[k] @ v[k - 1] < 0: v[k] *= -1
            samplers.append(dict(input=inp, output=add(v, "VEC4" if path == "rotation" else "VEC3"), interpolation="LINEAR")); channels.append(dict(sampler=len(samplers) - 1, target=c["target"]))
        clip["samplers"], clip["channels"] = samplers, channels; print(Path(out).name, name, round(float(t[-1]), 2), "s")
    j["buffers"][0]["byteLength"] = len(blob); head = json.dumps(j, separators=(",", ":")).encode(); head += b" " * (-len(head) % 4)
    Path(out).write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(blob)) + struct.pack("<I4s", len(head), b"JSON") + head + struct.pack("<I4s", len(blob), b"BIN\0") + blob)

if __name__ == "__main__": main(sys.argv[1], sys.argv[2])
