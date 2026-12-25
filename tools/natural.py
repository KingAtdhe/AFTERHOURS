#!/usr/bin/env python3
"""Lays recorded or generated motions on the shared skeletons of the women and the men.

A source is a GLB with one clip: a preset of Tripo on one of our rigged people ("mixamo"
names) or a motion made from words (its own 30 joints, metres, T-pose, facing +z). Every
limb gets the direction it has in the source; hips and feet are scaled to our legs, the
feet stay where they stand, hands that meet the face or each other still do. See
natural_moves.py for the list of clips and how each is cut.
"""
import sys
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
from scipy.spatial.transform import Rotation as R, Slerp
sys.path.insert(0, str(Path(__file__).parent))
from fix_motion import Rig, smooth
from make_emotes import Body, SHAPE, FINGERS, fingers, unit

FPS = 30; UP = np.array([0, 1.0, 0])
WORDS = {"Hips": "Hips", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Chest", "Neck": "Neck1", "Head": "Head"} | {s + a: s + b for s in ("Left", "Right") for a, b in (("Shoulder", "Shoulder"), ("Arm", "Arm"), ("ForeArm", "ForeArm"), ("Hand", "Hand"), ("UpLeg", "Leg"), ("Leg", "Shin"), ("Foot", "Foot"), ("ToeBase", "ToeBase"))}
UE = {"Hips": "pelvis", "Spine": "spine_02", "Spine1": "spine_03", "Spine2": "spine_05", "Neck": "neck_01", "Head": "head"} | {s + a: b + "_" + s[0].lower() for s in ("Left", "Right") for a, b in [("Shoulder", "clavicle"), ("Arm", "upperarm"), ("ForeArm", "lowerarm"), ("Hand", "hand"), ("UpLeg", "thigh"), ("Leg", "calf"), ("Foot", "foot"), ("ToeBase", "ball")] + [(f"Hand{f}{k}", f"{f.lower()}_0{k}") for f in ("Thumb", "Index", "Middle", "Ring", "Pinky") for k in (1, 2, 3)]}
NEXT = {"Arm": "ForeArm", "ForeArm": "Hand", "Hand": "HandMiddle1", "UpLeg": "Leg", "Leg": "Foot"}

def least(a, b):
    """The smallest turn that brings direction a to b."""
    a, b = unit(a), unit(b); v = np.cross(a, b); s = np.linalg.norm(v); return R.from_rotvec(v / max(s, 1e-9) * np.arctan2(s, a @ b))
def slerp(a, b, w): return a * R.from_rotvec((a.inv() * b).as_rotvec() * np.reshape(w, (-1, 1)))
def calm(rot, sigma):
    """A rotation track without trembling."""
    v = rot.as_quat().copy()
    for k in range(1, len(v)):
        if v[k] @ v[k - 1] < 0: v[k] *= -1
    return R.from_quat(gaussian_filter1d(v, sigma, axis=0, mode="nearest"))

class Source:
    """Turns of all joints against the rest pose, in our axes (+x ahead, +z to the right)."""
    def __init__(self, path, clip=0):
        if str(path).endswith(".bvh"): return self.recorded(path)
        rig = Rig(path)
        if "pelvis" in rig.id: return self.unreal(rig)
        words = "Chest" in rig.id; clip = list(rig.clips)[clip]; T = int(round(rig.length(clip) * FPS)) + 1; q, p = rig.sample(clip, np.arange(T) / FPS)
        G0, P0 = rig.place(rig.rest(1), {i: np.array([n.get("translation", [0, 0, 0])], float) for i, n in enumerate(rig.nodes)}); G, P = rig.place(q, p)
        C = R.from_euler("y", 90, degrees=True) if words else R.identity(); name = (lambda b: WORDS.get(b)) if words else (lambda b: b); self.words, self.T = words, T
        self.turn, self.at, self.rest = {}, {}, {}
        for b in [*WORDS, *([s + "HandMiddle1" for s in ("Left", "Right")] if not words else [])]:
            i = rig.id[name(b)if b in WORDS else b]; self.turn[b] = C * (G[i] * G0[i].inv()) * C.inv(); self.at[b] = C.apply(P[i]); self.rest[b] = C.apply(P0[i][0])
        if words:
            for s in ("Left", "Right"):
                i = rig.id[s + "HandMiddleEnd"]; h = self.rest[s + "Hand"]; self.rest[s + "HandMiddle1"] = h + .52 * (C.apply(P0[i][0]) - h); self.at[s + "HandMiddle1"] = self.at[s + "Hand"] + .52 * (C.apply(P[i]) - self.at[s + "Hand"])
        else:
            self.finger = {b: (G[i] * G0[i].inv()) for b, i in rig.id.items() if "Hand" in b and b[-1] in "123"}; self.tips = {b: P0[rig.id[b]][0] for b in rig.id if "Hand" in b}
        self.leg = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"))); self.arm = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftArm", "LeftForeArm"), ("LeftForeArm", "LeftHand")))
        self.floor = min(np.percentile(self.at[s + "ToeBase"][:, 1], 4) for s in ("Left", "Right")); self.ankle = np.mean([self.rest[s + "Foot"][1] - self.rest[s + "ToeBase"][1] for s in ("Left", "Right")])

    def recorded(self, path):
        """Real people: the motion library of Carnegie Mellon University (mocap.cs.cmu.edu, free for games) as
        BVH of cgspeed. 120 a second, facing +z; the first picture is the T-pose and serves as the rest."""
        head, data = open(path).read().split("MOTION", 1); names, parent, offset, stack, end = [], [], [], [], False
        for line in head.splitlines():
            w = line.split()
            if not w: continue
            if w[0] in ("ROOT", "JOINT"): names.append(w[1]); parent.append(stack[-1] if stack else -1); stack.append(len(names) - 1)
            elif w[0] == "End": end = True; stack.append(-2)
            elif w[0] == "OFFSET" and not (stack and stack[-1] == -2): offset.append([float(x) for x in w[1:4]])
            elif w[0] == "}": stack.pop()
        rows = data.strip().splitlines(); V = np.array([r.split() for r in rows[2:]], float); step = max(1, int(round(1 / FPS / float(rows[1].split(":")[1])))); move = gaussian_filter1d(V[1:, :3], step / 2.5, axis=0)[::step]
        def turns(row): return R.from_euler("ZYX", row.reshape(-1, 3), degrees=True)
        G, P, Z, Y = {}, {}, {}, {}; T = len(move); C = R.from_euler("y", 90, degrees=True); unit_ = .0565
        for i, n in enumerate(names):
            c = 3 + 3 * i; mine = turns(V[1:, c:c + 3][::step]); zero = turns(V[:1, c:c + 3])
            if parent[i] < 0: G[n], Z[n] = mine, zero; P[n], Y[n] = move, V[:1, :3]
            else: u = names[parent[i]]; G[n], Z[n] = G[u] * mine, Z[u] * zero; P[n], Y[n] = P[u] + G[u].apply(offset[i]), Y[u] + Z[u].apply(offset[i])
        its = {"Hips": "Hips", "Spine": "LowerBack", "Spine1": "Spine", "Spine2": "Spine1", "Neck": "Neck", "Head": "Head"} | {a + b: a + b for a in ("Left", "Right") for b in ("Shoulder", "Arm", "ForeArm", "Hand", "UpLeg", "Leg", "Foot", "ToeBase")}; self.words, self.T = True, T; ground = min(Y["LeftToeBase"][0, 1], Y["RightToeBase"][0, 1])
        self.turn = {b: C * (G[n] * Z[n][0].inv()) * C.inv() for b, n in its.items()}; self.at = {b: C.apply(P[n]) * unit_ for b, n in its.items()}; self.rest = {b: C.apply(Y[n][0] - [0, ground, 0]) * unit_ for b, n in its.items()}
        for a in ("Left", "Right"): d = unit(self.rest[a + "Hand"] - self.rest[a + "ForeArm"]) * .09; self.rest[a + "HandMiddle1"] = self.rest[a + "Hand"] + d; self.at[a + "HandMiddle1"] = self.at[a + "Hand"] + self.turn[a + "Hand"].apply(d)
        self.leg = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"))); self.arm = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftArm", "LeftForeArm"), ("LeftForeArm", "LeftHand")))
        self.floor = min(np.percentile(self.at[s + "ToeBase"][:, 1], 4) for s in ("Left", "Right")); self.ankle = np.mean([self.rest[s + "Foot"][1] - self.rest[s + "ToeBase"][1] for s in ("Left", "Right")])

    def unreal(self, rig):
        """Uthana: the skeleton of the Unreal mannequin, centimetres, arms half down, facing +z."""
        clip = list(rig.clips)[0]; T = int(round(rig.length(clip) * FPS)) + 1; q, p = rig.sample(clip, np.arange(T) / FPS); C = R.from_euler("y", 90, degrees=True); G, P = rig.place(q, p)
        G0, P0 = rig.place(rig.rest(1), {i: np.array([n.get("translation", [0, 0, 0])], float) for i, n in enumerate(rig.nodes)}); its = {b: rig.id[n] for b, n in UE.items()}; self.words, self.T = False, T
        whole = {b: C * (G[i] * G0[i].inv()) * C.inv() for b, i in its.items()}; hands = [b for b in its if "Hand" in b and b[-1] in "123"]; self.turn = {b: v for b, v in whole.items() if b not in hands or b.endswith("Middle1")}; self.finger = {b: whole[b] for b in hands}
        self.at = {b: C.apply(P[i]) / 100 for b, i in its.items() if b in self.turn}; self.rest = {b: C.apply(P0[i][0]) / 100 for b, i in its.items() if b in self.turn}; self.tips = {b: C.apply(P0[i][0]) / 100 for b, i in its.items() if "Hand" in b}
        self.leg = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftUpLeg", "LeftLeg"), ("LeftLeg", "LeftFoot"))); self.arm = sum(np.linalg.norm(self.rest[a] - self.rest[b]) for a, b in (("LeftArm", "LeftForeArm"), ("LeftForeArm", "LeftHand")))
        self.floor = min(np.percentile(self.at[s + "ToeBase"][:, 1], 4) for s in ("Left", "Right")); self.ankle = np.mean([self.rest[s + "Foot"][1] - self.rest[s + "ToeBase"][1] for s in ("Left", "Right")])

    def cut(self, a, b, rate=1.0):
        """Only seconds a to b, played `rate` times as fast."""
        n = int(round((b - a) / rate * FPS)) + 1; at = np.clip(np.linspace(a, b, n) * FPS, 0, self.T - 1); low = np.minimum(at.astype(int), self.T - 2); f = at - low; new = object.__new__(Source); new.__dict__.update(self.__dict__); new.T = n
        new.turn = {k: slerp(v[low], v[low + 1], f) for k, v in self.turn.items()}; new.at = {k: v[low] + (v[low + 1] - v[low]) * f[:, None] for k, v in self.at.items()}
        if not self.words: new.finger = {k: slerp(v[low], v[low + 1], f) for k, v in self.finger.items()}
        return new

    def face(self, yaw=None, at=None):
        """Turned so that the hips look ahead on the whole (or at frame `at`), and standing at the origin."""
        way = self.turn["Hips"].apply([1.0, 0, 0]); way = way[at] if at is not None else way.mean(0); C = R.from_euler("y", np.degrees(np.arctan2(way[2], way[0])) if yaw is None else yaw, degrees=True)
        self.turn = {k: C * v * C.inv() if False else C * v for k, v in self.turn.items()}; feet = (self.at["LeftFoot"] + self.at["RightFoot"]) / 2; mid = (feet[at] if at is not None else feet.mean(0)) * [1, 0, 1]; self.at = {k: C.apply(v - mid) for k, v in self.at.items()}
        if not self.words: self.finger = {k: C * v for k, v in self.finger.items()}
        return self

def mirrored(src):
    """The same with left and right exchanged."""
    new = object.__new__(Source); new.__dict__.update(src.__dict__); other = lambda b: b.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
    flip = lambda r: R.from_quat(r.as_quat() * [-1, -1, 1, 1]); M = np.array([1, 1, -1.0]); new.turn = {other(k): flip(v) for k, v in src.turn.items()}; new.at = {other(k): v * M for k, v in src.at.items()}; new.rest = {other(k): v * M for k, v in src.rest.items()}
    if not src.words: new.finger = {other(k): flip(v) for k, v in src.finger.items()}; new.tips = {other(k): v * M for k, v in src.tips.items()}
    return new

def livelier(src, much):
    """Arms, trunk and head move this much further from where they are on the whole."""
    new = src.cut(0, (src.T - 1) / FPS)
    for k in ("Spine1", "Spine2", "Neck", "Head", *(s + b for s in ("Left", "Right") for b in ("Shoulder", "Arm", "ForeArm", "Hand"))):
        up = src.turn["Hips"].inv() * src.turn[k]; mean = up.mean(); new.turn[k] = src.turn["Hips"] * mean * R.from_rotvec((mean.inv() * up).as_rotvec() * much)
    return new

def loop_of(src, low, high, start=(0, None), joints=("Hips", "Spine2", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "LeftLeg", "RightLeg")):
    """Where a stretch of low to high seconds ends most like it began: (from, to, how far apart)."""
    X = np.concatenate([src.at[j] - src.at["Hips"] * [1, 0, 1] for j in joints], 1) / src.leg; V = np.gradient(X, axis=0) * 6; F = np.concatenate([X, V], 1); a0, a1 = int(start[0] * FPS), int((start[1] if start[1] else src.T / FPS) * FPS); best = (9e9,)
    for a in range(a0, min(a1, src.T - int(low * FPS)), 2):
        b = np.arange(a + int(low * FPS), min(a + int(high * FPS), src.T - 1)); d = np.sqrt(((F[b] - F[a]) ** 2).sum(1)) if len(b) else np.array([9e9])
        if len(b) and d.min() < best[0]: best = (d.min(), a / FPS, b[d.argmin()] / FPS)
    return best[1], best[2], best[0]

def seam(src, a, b, fade=.6, rate=1.0):
    """Seconds a to b as a loop: the last `fade` seconds pass over into what came before a."""
    fade = min(fade, a) if a > .1 else 0; new = src.cut(a, b, rate)
    if fade < .1: return ease_shut(new)
    before = src.cut(a - fade, a, rate); n = before.T; w = smooth(np.linspace(0, 1, n)); shift = (src.at["Hips"][int(b * FPS)] - src.at["Hips"][int(a * FPS)]) * [1, 0, 1]
    for k in new.turn: v = new.turn[k].as_quat(); v[-n:] = slerp(new.turn[k][-n:], before.turn[k], w).as_quat(); new.turn[k] = R.from_quat(v)
    for k in new.at: new.at[k] = new.at[k].copy(); new.at[k][-n:] += (before.at[k] + shift - new.at[k][-n:]) * w[:, None]
    return new
def ease_shut(src, seconds=.7):
    """A loop without anything before it: the difference between end and start is shared out over the last moments."""
    n = min(int(seconds * FPS), src.T // 2); w = smooth(np.linspace(0, 1, n))
    for k in src.turn: v = src.turn[k].as_quat(); d = (src.turn[k][-1].inv() * src.turn[k][0]).as_rotvec(); v[-n:] = (src.turn[k][-n:] * R.from_rotvec(w[:, None] * d)).as_quat(); src.turn[k] = R.from_quat(v)
    for k in src.at: src.at[k] = src.at[k].copy(); src.at[k][-n:] += (src.at[k][0] - src.at[k][-1]) * w[:, None]
    return src

def stands(src, s, still=.16, low=.045):
    """Stretches in which a shoe rests on the ground: [(first, last frame)]."""
    k = 1 / src.leg * .85; toe = src.at[s + "ToeBase"] * k; heel = src.at[s + "Foot"] * k; v = np.linalg.norm(np.gradient(gaussian_filter1d(toe, 1.5, axis=0), axis=0) * FPS, axis=1); on = (v < still) & (toe[:, 1] - src.floor * k < low); on = gaussian_filter1d(on.astype(float), 1.5) > .5
    edge = np.flatnonzero(np.diff(np.concatenate([[0], on.astype(int), [0]]))); return [(a, b - 1) for a, b in edge.reshape(-1, 2) if b - a >= 4]

def foot_flat(r): return r if isinstance(r, R) else R.from_quat(r)

FACEOF = {"words": np.array([.075, .035, 0]), "ours": {"female": (.047, .880), "male": (.055, .838)}}

def lay(body, src, e):
    """Rotations and hip places of our skeleton for this source; e: options, see natural_moves.py."""
    B, who, T = body.id, body.who, src.T; t = np.arange(T) / FPS; q = {i: np.tile(R.identity().as_quat(), (T, 1)) for i in range(len(body.nodes))}
    for i, n in enumerate(body.nodes): q[i] = np.tile(n.get("rotation", [0, 0, 0, 1]), (T, 1)).astype(float)
    p = {i: np.tile(body.offset[i], (T, 1)) for i in q}; soft = e.get("calm", 1.2); turn = {k: calm(v, soft) if soft else v for k, v in src.turn.items()}; at = {k: gaussian_filter1d(v, soft, axis=0, mode="nearest") if soft else v for k, v in src.at.items()}
    G = {}
    def want(b):
        F = body.F0[B[b]][0]; A = R.identity(); side = "Left" if b.startswith("Left") else "Right" if b.startswith("Right") else ""; part = b[len(side):]
        if side and part in NEXT:
            ours = body.P0[B[side + NEXT[part]]] - body.P0[B[b]]; its = src.rest[side + NEXT[part]] - src.rest[b]; A = least(ours, its)
            if part in ("ForeArm", "Hand") and not src.words:  # how the palms lie in their rest pose
                a = unit(src.tips[side + "HandMiddle1"] - src.tips[side + "Hand"]); x = src.tips[side + "HandIndex1"] - src.tips[side + "HandPinky1"]; x = unit(x - a * (x @ a)); o = A.apply(body.P0[B[side + "HandIndex1"]] - body.P0[B[side + "HandPinky1"]]); o = unit(o - a * (o @ a)); A = R.from_rotvec(a * np.arctan2(np.cross(o, x) @ a, o @ x)) * A
        return turn[b] * A * F
    def put(b, world): G0 = body.world(q); q[B[b]] = (G0[body.parent[B[b]]].inv() * world).as_quat()
    calmer = e.get("trunk", 1.0)
    for b in WORDS:
        w = want(b)
        if b in ("Spine", "Spine1", "Spine2") and "lean" in e: w = R.from_euler("z", -e["lean"] * {"Spine": .3, "Spine1": .6, "Spine2": 1}[b], degrees=True) * w
        if b == "Head" and "chin" in e: w = turn["Head"] * R.from_euler("z", -e["chin"], degrees=True) * body.F0[B[b]][0]
        put(b, w)
    # --- hips: over the feet as in the source, in the measure of our legs
    k = body.leg / src.leg; ankle = body.P0[B["LeftFoot"]][1]; ground = src.floor + src.ankle; hip = body.P0[B["Hips"]][1] - ankle; its = src.rest["Hips"][1] - src.rest["LeftFoot"][1]
    feet = {s: at[s + "Foot"] * k for s in ("Left", "Right")}; place = at["Hips"] * k; place[:, 1] = ankle + (at["Hips"][:, 1] - ground) * hip / its
    foot, sole = {}, {}
    pins = {s: body.pin[s] for s in feet}; middle = (pins["Left"][0] + pins["Right"][0]) / 2 * [1, 0, 1]
    for s in feet:
        goal = feet[s].copy(); goal[:, 1] = body.pin[s][0][1] + (at[s + "Foot"][:, 1] - ground) * k; flat = R.from_quat(np.tile(body.pin[s][1].as_quat() if isinstance(body.pin[s][1], R) else body.pin[s][1], (T, 1))); own = turn[s + "Foot"] * body.F0[B[s + "Foot"]][0]
        rests = stands(src, s, e.get("still", .16)) if e.get("pin", True) else []; fix = np.zeros((T, 3)); yaw = np.zeros(T); keys, vals = [], []; level = np.zeros(T); heading = lambda r: np.arctan2(-r.apply(np.linalg.inv(np.eye(3)) @ [1, 0, 0])[..., 2], r.apply([1.0, 0, 0])[..., 0])
        delta = turn[s + "Foot"]; a_yaw = np.unwrap(np.arctan2(-delta.apply([1.0, 0, 0])[:, 2], delta.apply([1.0, 0, 0])[:, 0]))
        for n, (a, b) in enumerate(rests):
            spot = np.median(goal[a:b + 1], 0); y = np.median(a_yaw[a:b + 1])
            if e.get("home", True) and (n == 0 and a < 4 or n == len(rests) - 1 and b > T - 5 or e.get("plant")): spot = pins[s][0] + middle * 0; y_home = 0.0
            else: spot = spot * [1, 0, 1] + [0, pins[s][0][1], 0] + e.get("_off", np.zeros(3)); y_home = None
            keys.append((a, b)); vals.append((spot, y, y_home))
        foot[s] = (goal, own, keys, vals, a_yaw, flat)
    # In between two standing places the correction passes over smoothly.
    shift = np.zeros(3)
    if e.get("home", True):
        first = [(foot[s][3][0][0] - np.median(foot[s][0][foot[s][2][0][0]:foot[s][2][0][1] + 1], 0)) * [1, 0, 1] for s in feet if foot[s][2] and foot[s][2][0][0] < 4]; shift = np.mean(first, 0) if first else shift
    move = {}
    for s in feet:
        goal, own, keys, vals, a_yaw, flat = foot[s]; fix = np.tile(shift, (T, 1)); xs, ds, ys = [], [], []; steady = np.zeros(T)
        for (a, b), (spot, y, home) in zip(keys, vals):
            if home is None: spot = spot + shift
            for f in range(a, b + 1): xs.append(f); ds.append(spot - goal[f] if True else 0); ys.append((0.0 if home is None else -a_yaw[f]) + (y - a_yaw[f] if home is None else 0)); steady[f] = 1
        if xs:
            ds = np.array(ds); fix = np.column_stack([np.interp(np.arange(T), xs, ds[:, c]) for c in range(3)]); yaws = np.interp(np.arange(T), xs, ys)
        else: yaws = np.zeros(T)
        goal = goal + fix; goal[:, 1] = np.maximum(goal[:, 1], pins[s][0][1]); steady = smooth(np.clip(gaussian_filter1d(steady, 2.5), 0, 1)); spun = R.from_rotvec(np.outer(yaws, UP)) * own
        lay_flat = R.from_rotvec(np.outer(a_yaw + yaws, UP)) * flat; sole[s] = slerp(spun, lay_flat, steady * e.get("flat", 1.0)); move[s] = goal; foot[s] = goal
    for s in feet:  # no toe below the ground, also when the heel is up
        o = body.offset[B[s + "ToeBase"]]; least_ = pins[s][0][1] + foot_flat(pins[s][1]).apply(o)[1]; foot[s][:, 1] += gaussian_filter1d(maximum_filter1d(np.maximum(least_ - (foot[s][:, 1] + sole[s].apply(o)[:, 1]), 0), 3), .7)
    mean = (np.mean([move[s] - feet[s] for s in feet], 0)) * [1, 0, 1]
    place = place + (gaussian_filter1d(mean, e.get("follow", 6), axis=0, mode="nearest") if not e.get("plant") else mean.mean(0) + (mean - mean.mean(0)) * 0 + 0); place[:, 0] += e.get("px", 0) * body.leg; place[:, 1] += e.get("py", 0) * body.leg; p[B["Hips"]] = place
    if e.get("plant"):  # nobody leans out over shoes that stand closer together than those of the source
        wide = np.mean(np.linalg.norm((at["RightFoot"] - at["LeftFoot"]) * [1, 0, 1], axis=1)) * k; near = min(1.0, np.linalg.norm((pins["Right"][0] - pins["Left"][0]) * [1, 0, 1]) / wide); c = middle[2]; p[B["Hips"]][:, 2] = c + (p[B["Hips"]][:, 2] - c) * near * .92
    if e.get("still_hips"): p[B["Hips"]] = place - (gaussian_filter1d(place, 60, axis=0) - place.mean(0)) * [1, 0, 1]
    P = body.place(q, p)[1]; drop = np.zeros(T)
    for s in foot:
        d = P[B[s + "UpLeg"]] - foot[s]; reach = np.sqrt(np.maximum((body.leg * .996) ** 2 - d[:, 0] ** 2 - d[:, 2] ** 2, 1e-6)); drop = np.maximum(drop, d[:, 1] - reach)
    p[B["Hips"]][:, 1] -= gaussian_filter1d(np.maximum(drop, 0), 1.5)
    for s in foot:
        pole = turn[s + "UpLeg"].apply([1.0, 0, 0]); G1, tip, _ = body.limb(q, p, s + "UpLeg", s + "Leg", s + "Foot", foot[s], pole); q[B[s + "UpLeg"]] = body.local(G1, B[s + "UpLeg"]); q[B[s + "Leg"]] = body.local(G1, B[s + "Leg"]); G1[B[s + "Foot"]] = sole[s]; q[B[s + "Foot"]] = body.local(G1, B[s + "Foot"])
    touch(body, src, e, q, p, turn, at, k)
    # Fingers: a few shapes over time, never quite still.
    for s in ("Left", "Right"):
        keys = e.get("hand" + s[0], e.get("hand", "relax")); keys = ((0, keys),) if isinstance(keys, str) else keys; from make_emotes import curve
        shape = curve(t, [(a, SHAPE[n]) for a, n in keys]) if len(keys) > 1 else np.tile(np.array(SHAPE[keys[0][1]], float), (T, 1)); fingers(body, q, s, shape)
    if e.get("loop"):
        for i in q: q[i][-1] = q[i][0]
        for i in p: p[i][-1] = p[i][0]
    return t, q, p

def touch(body, src, e, q, p, turn, at, k):
    """Hands on the face or against each other keep their place there, arms being of other lengths."""
    B = body.id; T = len(at["Hips"]); G, P = body.place(q, p); ours = body.arm / src.arm; goal = {}; w = {}
    x, y = FACEOF["ours"][body.who]; mark = np.array([x, y, 0]) - body.P0[B["Head"]]; mark[2] = 0; its = FACEOF["words"] if src.words else np.array([.047, .018, 0]) * src.leg / .47
    palm = {s: P[B[s + "HandMiddle1"]] for s in ("Left", "Right")}; seen = {s: at[s + "HandMiddle1"] for s in palm}; between = seen["Right"] - seen["Left"]; near = 1 - smooth((np.linalg.norm(between, axis=1) / src.arm - .24) / .30); mid = (palm["Left"] + palm["Right"]) / 2
    for s, z in (("Left", -1), ("Right", 1)):
        g = palm[s] + (mid + between * ours * .5 * z - palm[s]) * (near * e.get("meet", 1))[:, None]; rel = turn["Head"].inv().apply(seen[s] - at["Head"]) - its; far = np.linalg.norm(rel, axis=1) / src.arm; f = (1 - smooth((far - .22) / .28)) * e.get("onface", 1)
        g = g + (P[B["Head"]] + turn["Head"].apply(mark + rel * ours * .9) - g) * f[:, None]; goal[s] = g - palm[s]; w[s] = np.linalg.norm(goal[s], axis=1)
    for s in goal:
        if w[s].max() < .002 and "arms" not in e: continue
        h = B[s + "Hand"]; keep = G[h]; el = P[B[s + "ForeArm"]]; a = P[B[s + "Arm"]]; line = P[h] - a; pole = el - a - unit(line) * ((el - a) * unit(line)).sum(1, keepdims=True); out = np.linalg.norm(pole, axis=1, keepdims=True); pole = unit(pole + .004 * np.array([-.4, -1, 0]) ); G1, tip, fore = body.limb(q, p, s + "Arm", s + "ForeArm", s + "Hand", P[h] + goal[s], pole)
        old = {n: G[B[s + n]] for n in ("Arm", "ForeArm")}; oldd = {"Arm": el - a, "ForeArm": P[h] - el}; elbow = a + G1[B[s + "Arm"]].apply(body.offset[B[s + "ForeArm"]]); newd = {"Arm": elbow - a, "ForeArm": tip - elbow}
        for n in old:  # only the swing from the old to the new direction, so that no forearm is wrung
            v, u = unit(oldd[n]), unit(newd[n]); c = np.cross(v, u); sn = np.linalg.norm(c, axis=1); G2 = body.world(q); q[B[s + n]] = (G2[body.parent[B[s + n]]].inv() * R.from_rotvec(c / np.maximum(sn, 1e-9)[:, None] * np.arctan2(sn, (v * u).sum(1))[:, None]) * old[n]).as_quat()
        G2 = body.world(q); q[h] = (G2[body.parent[h]].inv() * keep).as_quat()

def seated(body, src, base, lift=0.0, trunk=.7, chin=0.0):
    """The upper half of a standing source on somebody who sits: base is (t, q, p) of a seated clip."""
    B = body.id; T = src.T; n = len(base[0]) - 1; at = np.arange(T) % n; q = {i: v[at].copy() for i, v in base[1].items()}; p = {i: v[at].copy() for i, v in base[2].items()}; G = body.world(q); lean = (G[B["Spine2"]] * body.F0[B["Spine2"]][0].inv()).mean() if False else (G[B["Spine2"]] * body.F0[B["Spine2"]].inv()[0]).mean()
    hips = src.turn["Hips"].inv(); turn = {k: calm(hips * v, 1.2) for k, v in src.turn.items()}; mean = turn["Spine2"].mean()
    def put(b, world): G0 = body.world(q); q[B[b]] = (G0[body.parent[B[b]]].inv() * world).as_quat()
    for b, w in (("Spine1", .5), ("Spine2", 1.0)): put(b, slerp(G[B[b]] * body.F0[B[b]].inv()[0], lean * R.from_rotvec((mean.inv() * turn[b]).as_rotvec()), np.full(T, w * trunk)) * body.F0[B[b]][0])
    now = body.world(q)[B["Spine2"]] * body.F0[B["Spine2"]].inv()[0]; carry = now * turn["Spine2"].inv()
    for s in ("", "Left", "Right"):
        for b in ("Neck", "Head") if not s else (s + "Shoulder", s + "Arm", s + "ForeArm", s + "Hand"):
            A = R.identity()
            if s and b[len(s):] in NEXT: A = least(body.P0[B[s + NEXT[b[len(s):]]]] - body.P0[B[b]], src.rest[s + NEXT[b[len(s):]]] - src.rest[b])
            up = R.from_euler("z", lift, degrees=True) if b.endswith("Arm") or b.endswith("Hand") else R.from_euler("z", -chin * (1 if b == "Head" else .5), degrees=True) if not s else R.identity()
            put(b, (carry if s else lean * mean.inv() * R.from_quat(np.tile(R.identity().as_quat(), (T, 1)))) * up * turn[b] * A * body.F0[B[b]][0])
    for s in ("Left", "Right"): fingers(body, q, s, np.tile(np.array(SHAPE["relax"], float), (T, 1)))
    for i in q: q[i][-1] = q[i][0]
    for i in p: p[i][-1] = p[i][0]
    return np.arange(T) / FPS, q, p
