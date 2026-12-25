#!/usr/bin/env python3
"""Author the emotes of a Studio character and write them as raw tracks.

python tools/make_emotes.py <avatar.glb> <female|male> <output.bin> [emote ...]    (or: manners, or: play)
godot --headless --path client -s ../tools/build_emotes.gd     (packs the .res)

Everything is built on the character's own standing idle. The pelvis, spine and
head follow keyed channels; hands are placed by two-bone IK against named spots
on the body (so palms and faces really meet); both shoes stay pinned to one
stance unless an emote steps or jumps. Axes: +X forward, +Y up, +Z the
character's right. Angles are degrees, positions share the limb's own length.
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, str(Path(__file__).parent))
from fix_motion import Rig, mix, smooth
from natural_life import layer, NAMES as LIVING

FPS, STANCE = 30, 9.6            # seconds into the idle where the emotes begin
FACE = {"female": dict(chin=.842, mouth=.861, nose=.884, eyes=.898, brow=.922, x=.047), "male": dict(chin=.797, mouth=.820, nose=.842, eyes=.862, brow=.886, x=.055)}
CHEST = {"female": .064, "male": .062}; BACK = {"female": -.052, "male": -.088}      # front and small of the back in the bind pose
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Pinky")
SHAPE = {  # curl of thumb, index, middle, ring, little finger; spread
    "relax": (.15, .16, .22, .27, .30, .0), "flat": (.05, .02, .02, .03, .04, .15), "soft": (.12, .10, .13, .17, .22, .3), "open": (.0, .02, .02, .02, .02, 1.0),
    "fist": (.75, .95, 1, 1, 1, 0), "point": (.75, .0, .95, 1, 1, 0), "thumb": (-.25, .95, 1, 1, 1, 0), "peace": (.85, .0, .0, 1, 1, .8),
    "grip": (.30, .42, .46, .50, .52, 0), "chin": (.10, .32, .72, .85, .95, 0), "cup": (.25, .30, .33, .36, .40, 0), "heart": (-.30, .14, .18, .24, .32, 0), "snap": (.35, .55, .75, .85, .9, 0)}
UP = np.array([0, 1.0, 0]); WRIST = 62

def unit(v): v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def curve(t, keys):
    """Smooth channel without overshoot: ((time, value), ...)."""
    if np.isscalar(keys): return np.full(len(t), float(keys))
    if callable(keys): return keys(t)
    x, v = zip(*keys); x = np.array(x, float); return PchipInterpolator(np.concatenate([[x[0] - 1], x, [x[-1] + 1]]), np.concatenate([[v[0]], v, [v[-1]]]), axis=0)(np.clip(t, x[0] - 1, x[-1] + 1))
def frame(d, pole):
    """Rotation whose axes are d, the hinge d x pole, and their cross product."""
    d = unit(d); h = unit(np.cross(d, pole)); return R.from_matrix(np.stack([d, h, np.cross(d, h)], -1))

class Body(Rig):
    def __init__(self, path, who):
        super().__init__(path); self.who = who; self.twist = {}; B = self.id; self.F0, P0 = self.place(self.rest(1), {i: np.array([n.get("translation", [0, 0, 0])], float) for i, n in enumerate(self.nodes)})
        self.P0 = {i: P0[i][0] for i in P0}; p = self.P0; self.offset = {i: np.array(n.get("translation", [0, 0, 0]), float) for i, n in enumerate(self.nodes)}
        self.arm = np.linalg.norm(p[B["LeftForeArm"]] - p[B["LeftArm"]]) + np.linalg.norm(p[B["LeftHand"]] - p[B["LeftForeArm"]])
        self.leg = np.linalg.norm(p[B["LeftLeg"]] - p[B["LeftUpLeg"]]) + np.linalg.norm(p[B["LeftFoot"]] - p[B["LeftLeg"]])
        q, tr = self.sample("idle", np.array([2.0, STANCE])); G, P = self.place(q, tr); self.pin = {}  # each shoe is taken where its sole is flat
        for s, k, z, x in (("Left", 0, -1, .012), ("Right", 1, 1, -.010)): foot = B[s + "Foot"]; self.pin[s] = (np.array([-.012 + x, P[foot][k][1], z * .118 * self.leg]), G[foot][k], q[B[s + "ToeBase"]][k])
        self.toe = {s: unit((P[B[s + "ToeBase"]][k] - P[B[s + "Foot"]][k]) * [1, 0, 1]) for k, s in enumerate(("Left", "Right"))}

    def turn(self, q, name, rot):
        """Rotate one bone by a world-space rotation, children follow."""
        G = self.world(q); i = self.id[name]; q[i] = (G[self.parent[i]].inv() * rot * G[i]).as_quat()

    def limb(self, q, p, upper, lower, end, goal, pole):
        B = self.id; a, f, h = B[upper], B[lower], B[end]; G, P = self.place(q, p); T = len(goal)
        l1, l2 = np.linalg.norm(self.offset[f]), np.linalg.norm(self.offset[h]); d = goal - P[a]; n = np.linalg.norm(d, axis=1); r = np.clip(n, abs(l1 - l2) * 1.1, (l1 + l2) * .9985); d = unit(d)
        side = pole - (pole * d).sum(1, keepdims=True) * d; side = unit(side); c = (l1 ** 2 + r ** 2 - l2 ** 2) / (2 * l1 * r)
        knee = P[a] + d * (l1 * c)[:, None] + side * (l1 * np.sqrt(np.clip(1 - c * c, 0, 1)))[:, None]; tip = P[a] + d * r[:, None]
        rest1, rest2 = self.P0[f] - self.P0[a], self.P0[h] - self.P0[f]; fwd = np.array([1.0, 0, 0]); toward = -side if upper.endswith("Arm") else side
        U = frame(knee - P[a], toward); hinge = unit(np.cross(unit(knee - P[a]), toward)); V = frame(tip - knee, np.cross(hinge, unit(tip - knee))); U0, V0 = frame(rest1, fwd), frame(rest2, fwd)
        G[a] = U * U0.inv() * self.F0[a][0]; G[f] = V * V0.inv() * self.F0[f][0]; return G, tip, tip - knee

def fingers(body, q, side, shape):
    """shape: (T, 6) curls and spread, applied from the straight bind pose."""
    B = body.id; z = 1.0 if side == "Right" else -1.0
    for k, name in enumerate(FINGERS):
        for joint in (1, 2, 3):
            i = B[f"{side}Hand{name}{joint}"]; par = body.F0[body.parent[i]][0]; own = body.F0[i][0]; curl = shape[:, k]
            if name == "Thumb":
                rot = R.from_rotvec(np.outer(np.radians(curl * (38, 40, 45)[joint - 1]), unit([.35 * z, -.75 * z, 0])))
            else:
                rot = R.from_rotvec(np.outer(np.radians(curl * (72, 95, 58)[joint - 1]), [z, 0, 0]))
                if joint == 1: rot = rot * R.from_rotvec(np.outer(np.radians(shape[:, 5] * (0, 11, 2, -7, -16)[k]), [0, z, 0]))
            q[i] = (par.inv() * rot * own).as_quat()

def tip_offset(body, q, side, finger, joint):
    """Where a finger joint lies from the wrist, in bind-pose axes."""
    B = body.id; h = B[side + "Hand"]; G = body.F0[h][0]; T = len(q[h]); at = np.zeros((T, 3)); chain = [f"{side}Hand{finger}{k}" for k in range(1, joint + 1)]; W = R.from_quat(np.tile(G.as_quat(), (T, 1)))
    for n in chain: at = at + W.apply(body.offset[B[n]]); W = W * R.from_quat(q[B[n]])
    return at

def solve(body, e):
    """e: dict with length and optional channels; returns local rotations and positions."""
    B = body.id; T = int(round(e["length"] * FPS)) + 1; t = np.arange(T) / FPS; loop = e.get("loop", False); f = FACE[body.who]
    base = STANCE + (.45 * np.sin(2 * np.pi * t / e["length"]) if loop else e.get("rate", .6) * t); q, p = body.sample("idle", base); L, A = body.leg, body.arm; hips = B["Hips"]
    if "clip" in e: q, p = body.sample(e["clip"], t)      # an existing clip, only with the shoes planted
    hands0 = {s: None for s in ("Left", "Right")}
    alive = e.get("life", 0); kind, seed = e.get("from", "stand"), sum(map(ord, e.get("name", ""))) % 23
    def ch(n, lag=0.0):
        v = curve((t - lag) % e["length"] if loop else np.clip(t - lag, 0, e["length"]), e.get(n, 0.0))
        return v + alive * layer(kind, n, t, e["length"], loop, seed) if alive and n in LIVING else v
    # Pelvis: position and tilt first, then the spine shares the bend, then neck and head.
    mid = (body.pin["Left"][0] + body.pin["Right"][0]) / 2
    if e.get("seat"): p[hips][:, 1] += dict(female=-.115 / 1.81874, male=-.04 / 1.91525)[body.who]     # the height of the cushions
    if e.get("seat"): settle(body, e, q, p, ch)
    if e.get("free"): return hands(body, e, t, q, p, ch, mid)       # legs and pelvis stay as in the clip
    p[hips] = np.column_stack([np.full(T, mid[0]), p[hips][:, 1] if "clip" in e else np.zeros(T), np.zeros(T)])
    still = body.sample("idle", np.arange(0, 15, .5))[1][hips][:, 1].max(); p[hips][:, 1] = still if "clip" not in e else p[hips][:, 1]; p[hips][:, 0] += .035 * L  # weight over the middle of the shoe
    p[hips] = p[hips] + np.column_stack([ch("px"), ch("py") * e.get("sink", .4), ch("pz")]) * L
    eul = lambda pitch, yaw, roll: R.from_euler("yxz", np.column_stack([yaw, roll, -np.asarray(pitch)]), degrees=True)
    body.turn(q, "Hips", eul(ch("tilt"), ch("hipyaw"), ch("hiproll")))
    for n, w, lag in (("Spine", .30, .0), ("Spine1", .35, .02), ("Spine2", .35, .04)): body.turn(q, n, eul(ch("bend", lag) * w, ch("twist", lag) * w, ch("side", lag) * w))
    for n, w in (("Neck", .4), ("Head", .6)): body.turn(q, n, eul(ch("nod", .06) * w, ch("look", .06) * w, ch("cock", .06) * w))
    for s, z in (("Left", -1), ("Right", 1)):
        up = ch("shrug", .02) + ch("shrug" + s[0], .02); body.turn(q, s + "Shoulder", R.from_rotvec(np.outer(np.radians(-up * z), [1, 0, 0]) + np.outer(np.radians(ch("reach" + s[0])) * z, [0, 1, 0])))
    # Legs before arms, so that hands can rest on knees. The pelvis sinks if a leg is too short.
    lift = {s: np.column_stack([ch(s[0] + "x"), np.maximum(ch(s[0] + "y"), ch("hop") if "hop" in e else 0), ch(s[0] + "z")]) * L for s in ("Left", "Right")}
    if "hop" in e:
        for s in lift: lift[s][:, 1] = (ch("hop") + ch(s[0] + "y")) * L
    foot = {s: body.pin[s][0] + lift[s] for s in lift}; G, P = body.place(q, p); drop = np.zeros(T)
    for s in foot:
        d = P[B[s + "UpLeg"]] - foot[s]; reach = np.sqrt(np.maximum((L * .9965) ** 2 - d[:, 0] ** 2 - d[:, 2] ** 2, 1e-6)); over = d[:, 1] - reach; drop = np.maximum(drop, over)
    drop = np.where(drop > -.02 * L, (np.maximum(drop, 0) + np.sqrt(np.maximum(drop, 0) ** 2 + (.004 * L) ** 2)) / 2, 0); p[hips][:, 1] -= drop
    knees = {}
    for s, z in (("Left", -1), ("Right", 1)):
        heel = ch(s[0] + "heel"); yaw = ch(s[0] + "yaw"); spin = lambda a: R.from_rotvec(np.outer(np.radians(a), UP)); ground = spin(yaw) * R.from_rotvec(np.outer(np.radians(-heel), np.cross(body.toe[s], UP))); ankle = foot[s].copy()
        back = body.P0[B[s + "ToeBase"]] - body.P0[B[s + "Foot"]]; ball = body.toe[s] * np.hypot(back[0], back[2]) + UP * back[1]; ankle += ball - ground.apply(ball)  # the heel lifts about the ball of the shoe
        pole = spin(yaw - ch("knees") * z).apply(body.toe[s]) + UP * (.1 + 2.2 * np.clip(np.hypot(*(ankle - P[B[s + "UpLeg"]])[:, [0, 2]].T) / L - .15, 0, 1))[:, None]
        G, tip, _ = body.limb(q, p, s + "UpLeg", s + "Leg", s + "Foot", ankle, pole); q[B[s + "UpLeg"]] = body.local(G, B[s + "UpLeg"]); q[B[s + "Leg"]] = body.local(G, B[s + "Leg"])
        G[B[s + "Foot"]] = ground * body.pin[s][1]; q[B[s + "Foot"]] = body.local(G, B[s + "Foot"]); rot = R.from_quat(np.tile(body.pin[s][2], (T, 1))); q[B[s + "ToeBase"]] = rot.as_quat()
        if np.abs(heel).max() > .5: body.turn(q, s + "ToeBase", R.from_rotvec(np.outer(np.radians(heel * .85), np.cross(body.toe[s], UP))))
    return hands(body, e, t, q, p, ch, mid)

def settle(body, e, q, p, ch):
    """On a chair: the hips stir a little on the seat, both soles stay flat on the floor."""
    B = body.id; hips = B["Hips"]; L = body.leg; T = len(p[hips]); eul = lambda pitch, yaw, roll: R.from_euler("yxz", np.column_stack([yaw, roll, -np.asarray(pitch)]), degrees=True)
    P = body.place(q, p)[1]; foot = {}
    for s, z in (("Left", -1), ("Right", 1)): a = P[B[s + "Foot"]].mean(0); foot[s] = np.column_stack([a[0] + dict(female=.055, male=.03)[body.who] + ch(s[0] + "x") * L, body.pin[s][0][1] + ch(s[0] + "y") * L, a[2] + ch(s[0] + "z") * L])
    p[hips] = p[hips] + np.column_stack([ch("px") * .15, 0 * ch("px"), np.clip(ch("pz"), -.1, .1) * .2]) * L; body.turn(q, "Hips", eul(ch("tilt") * .4 + e.get("slump", 0), ch("hipyaw") * .3, ch("hiproll") * .4))
    for s, z in (("Left", -1), ("Right", 1)):
        out = R.from_rotvec(np.outer(np.radians(-ch("knees") * z), UP)); pole = out.apply([1.0, 0, 0]) + UP * 1.3 + np.array([0, 0, z * .12]); G, tip, _ = body.limb(q, p, s + "UpLeg", s + "Leg", s + "Foot", foot[s], pole)
        q[B[s + "UpLeg"]] = body.local(G, B[s + "UpLeg"]); q[B[s + "Leg"]] = body.local(G, B[s + "Leg"]); heel = ch(s[0] + "heel"); G[B[s + "Foot"]] = R.from_rotvec(np.outer(np.radians(ch(s[0] + "yaw")), UP)) * R.from_rotvec(np.outer(np.radians(-heel), np.cross(body.toe[s], UP))) * body.pin[s][1]; q[B[s + "Foot"]] = body.local(G, B[s + "Foot"]); q[B[s + "ToeBase"]] = np.tile(body.pin[s][2], (T, 1))

def hands(body, e, t, q, p, ch, mid):
    """The arms of solve(), on a finished body."""
    B = body.id; T = len(t); loop = e.get("loop", False); f = FACE[body.who]; L, A = body.leg, body.arm
    if e.get("free"):
        eul = lambda pitch, yaw, roll: R.from_euler("yxz", np.column_stack([yaw, roll, -np.asarray(pitch)]), degrees=True)
        body.turn(q, "Spine1", eul(ch("bend"), ch("twist"), ch("side"))); body.turn(q, "Head", eul(ch("nod"), ch("look"), ch("cock")))
    idle = {s: (q[B[s + "Arm"]].copy(), q[B[s + "ForeArm"]].copy(), q[B[s + "Hand"]].copy()) for s in ("Left", "Right")}
    for s in e.get("order", ("Right", "Left")):
        keys = e.get(s)
        if not keys: continue
        if len(keys[-1]) == 2 and keys[-1][1] == "idle": keys = [*keys[:-1], (keys[-1][0] * .62 + keys[-2][0] * .38, "idle", (.34, .08, .20)), keys[-1]]  # swing back around the hip, not through it
        z = 1.0 if s == "Right" else -1.0; mirror = np.array([1, 1, z]); a, h = B[s + "Arm"], B[s + "Hand"]; G, P = body.place(q, p); chest = G[B["Spine2"]] * body.F0[B["Spine2"]].inv()[0]; head = G[B["Head"]] * body.F0[B["Head"]].inv()[0]
        old = {i: q[i].copy() for i in B.values() if self_or(body, i, s)}
        times = [k[0] for k in keys]; shapes = np.stack([SHAPE[(k[5] if len(k) > 5 else {}).get("hand", "relax") if k[1] != "idle" else "relax"] for k in keys]); fingers(body, q, s, curve(t, list(zip(times, shapes))))
        for i in old:
            if i in (a, B[s + "ForeArm"], h): q[i] = old[i]
        goals, frames, poles, offs = [], [], [], []
        other = "Left" if s == "Right" else "Right"
        for k in keys:
            if k[1] == "idle":
                goals.append(P[h] + (chest.apply(np.tile(np.array(k[2]) * mirror * A, (T, 1))) if len(k) > 2 else 0)); offs.append(np.zeros((T, 3))); frames.append((G[h] * body.F0[h].inv()[0]).as_quat()); el = P[B[s + "ForeArm"]] - (P[a] + P[h]) / 2; poles.append(unit(el)); continue
            _, spot, pos, fdir, ndir = k[:5]; o = k[5] if len(k) > 5 else {}; pos = np.array(pos, float)
            if spot in ("chest", "sh"):
                y0 = body.P0[a][1]; org = np.array([CHEST[body.who], y0, 0 if spot == "chest" else body.P0[a][2]]); at = P[B["Spine2"]] + chest.apply(org + pos * mirror * A - body.P0[B["Spine2"]]); Q = chest
            elif spot == "back":
                org = np.array([BACK[body.who], body.P0[a][1], 0]); at = P[B["Spine2"]] + chest.apply(org + pos * mirror * A - body.P0[B["Spine2"]]); Q = chest
            elif spot in f:
                org = np.array([f["x"], f[spot], 0]); at = P[B["Head"]] + head.apply(org + pos * mirror * A - body.P0[B["Head"]]); Q = head
            elif spot == "elbow": at = P[B[other + "ForeArm"]] + chest.apply(np.tile(pos * mirror * A, (T, 1))); Q = chest
            elif spot in e.get("spots", {}):   # a moving place given from outside (make_duets.py): metres and directions as written, not mirrored
                at, Q = e["spots"][spot]; at = at + Q.apply(np.tile(pos / e["metre"], (T, 1)))
            elif spot == "knee": at = P[B[s + "Leg"]] + pos * mirror * L; Q = R.from_quat(np.tile([0, 0, 0, 1], (T, 1)))
            else: at = np.tile(np.array([mid[0], 0, mid[2]]) + pos * mirror * L, (T, 1)); Q = R.from_quat(np.tile([0, 0, 0, 1], (T, 1)))
            plain = np.ones(3) if spot in e.get("spots", {}) else mirror; fd = unit(np.array(fdir, float) * plain); nd = np.array(ndir, float) * plain; nd = unit(nd - fd * (nd @ fd)); m = R.from_matrix(np.column_stack([fd, nd, np.cross(fd, nd)])); m0 = R.from_matrix(np.column_stack([[0, 0, z], [0, -1, 0], np.cross([0, 0, z], [0, -1, 0])])); turn = Q * (m * m0.inv())
            touch = o.get("touch", "palm")
            if touch == "wrist": off = np.zeros((T, 3))
            elif touch == "palm": off = tip_offset(body, q, s, "Middle", 1) * .85 + np.array([0, -.014 if body.who == "female" else -.017, 0]) * (o.get("skin", 1))
            elif touch == "knuckle": off = tip_offset(body, q, s, "Middle", 1) + np.array([0, .004, z * .013])
            else: off = tip_offset(body, q, s, touch, 4) + np.array([0, -.004, 0])
            goals.append(at - turn.apply(off)); offs.append(off); frames.append(turn.as_quat()); poles.append(Q.apply(np.tile(unit(np.array(o.get("pole", (-.35, -1, .55)), float) * mirror), (T, 1))))
        goals, frames, poles, offs = map(np.stack, (goals, frames, poles, offs)); held = np.empty((T, 3)); goal = np.empty((T, 3)); pole = np.empty((T, 3)); rot = np.empty((T, 4)); pad = [times[0] - 1, *times, times[-1] + 1]; pick = [0, *range(len(times)), len(times) - 1]
        for j in range(T):
            goal[j] = PchipInterpolator(pad, goals[pick, j])(t[j]); pole[j] = PchipInterpolator(pad, poles[pick, j])(t[j]); held[j] = PchipInterpolator(pad, offs[pick, j])(t[j]); n = int(np.clip(np.searchsorted(times, t[j], "right") - 1, 0, len(times) - 2)) if len(times) > 1 else 0
            u = np.clip((t[j] - times[n]) / (times[n + 1] - times[n]), 0, 1) if len(times) > 1 else 0.0; u = u * u * (3 - 2 * u); one = R.from_quat(frames[n, j]); two = R.from_quat(frames[min(n + 1, len(times) - 1), j]); rot[j] = (one * R.from_rotvec((one.inv() * two).as_rotvec() * u)).as_quat()
        if s + "+" in e: goal = goal + chest.apply(e[s + "+"](t) * mirror * A)
        # A wrist folds no further than WRIST degrees; the palm gives way and keeps its contact.
        f_ = B[s + "ForeArm"]; want = R.from_quat(rot)
        for _ in range(3):
            G2, tip, fore = body.limb(q, p, s + "Arm", s + "ForeArm", s + "Hand", goal, pole); axis = unit(fore); point = want.apply([0, 0, z]); c = np.cross(point, axis); fold = np.arctan2(np.linalg.norm(c, axis=1), (point * axis).sum(1)); extra = np.maximum(fold - np.radians(WRIST), 0)
            new = R.from_rotvec(unit(c) * extra[:, None]) * want; goal = goal + want.apply(held) - new.apply(held); want = new
        G2, tip, fore = body.limb(q, p, s + "Arm", s + "ForeArm", s + "Hand", goal, pole); axis = unit(fore)
        # Turning the forearm takes half of the wrist's twist.
        soft = np.array([1, 2, 3, 2, 1.0]); near = np.clip(np.arange(T)[:, None] + np.arange(-2, 3), 0, T - 1); old_want = want; want = R.concatenate([want[near[j]].mean(soft) for j in range(T)]); goal = goal + old_want.apply(held) - want.apply(held); G2, tip, fore = body.limb(q, p, s + "Arm", s + "ForeArm", s + "Hand", goal, pole); axis = unit(fore)
        hand = want * body.F0[h][0]; plain = G2[f_] * body.F0[f_].inv()[0]; v = (want * plain.inv()).as_quat(); amount = np.unwrap(2 * np.arctan2((v[:, :3] * axis).sum(1), v[:, 3]), period=2 * np.pi); amount -= 2 * np.pi * np.round(np.median(amount[T * 3 // 10:T * 7 // 10]) / 2 / np.pi); amount = np.clip(amount, -2.3, 2.3)
        body.twist[s] = max(body.twist.get(s, 0), float(np.degrees(np.abs(amount)).max())); G2[f_] = R.from_rotvec(axis * (amount * .55)[:, None]) * G2[f_]; G2[h] = hand; w = np.ones(T)
        if keys[0][1] == "idle": w = np.minimum(w, smooth((t - times[0]) / .30))
        if keys[-1][1] == "idle": w = np.minimum(w, smooth((times[-1] - t) / .34))
        q[a] = mix(idle[s][0], body.local(G2, a), w); G3 = body.world(q); G3[f_] = G2[f_]; q[f_] = mix(idle[s][1], body.local(G3, f_), w); G3 = body.world(q); G3[h] = G2[h]; q[h] = mix(idle[s][2], body.local(G3, h), w)
        for i in old:
            if i not in (a, f_, h): q[i] = mix(old[i], q[i], w)
    if loop:
        for i in q: q[i][-1] = q[i][0]
        for i in p: p[i][-1] = p[i][0]
    return t, q, p

def self_or(body, i, s):
    n = body.nodes[i].get("name", "").replace("mixamorig:", ""); return n in (s + "Arm", s + "ForeArm") or n.startswith(s + "Hand")

def clips(manners=False, play=False):
    if manners: from manner_moves import MOVES       # standing, talking, listening
    elif play: from play_moves import MOVES          # what the games need
    else:
        from emote_moves import MOVES, ELSEWHERE
        return {n: e for n, e in MOVES.items() if n not in ELSEWHERE}
    return MOVES

def main(path, who, out, only):
    body = Body(path, who); moves = clips("manners" in only, "play" in only); step = 2 if "manners" in only else 1; only = [n for n in only if n not in ("manners", "play")]; head, blob = [], bytearray(); names = [n.get("name", "") for n in body.nodes]
    for name, e in moves.items():
        if only and name not in only: continue
        t, q, p = solve(body, {**e, "name": name}); by = 2 if e.get("coarse") else step; t = t[::by]; q = {i: q[i][::by] for i in q}; p = {i: p[i][::by] for i in p}; tracks = []
        for n, i in body.id.items():
            if not names[i].startswith("mixamorig:") or n.endswith(("4", "_End")): continue
            v = q[i].copy()
            for k in range(1, len(v)):
                if v[k] @ v[k - 1] < 0: v[k] *= -1
            tracks.append([names[i], "r"]); blob += v.astype("<f4").tobytes()
        tracks.append(["mixamorig:Hips", "p"]); blob += p[body.id["Hips"]].astype("<f4").tobytes(); head.append(dict(name=name, frames=len(t), fps=FPS // by, loop=bool(e.get("loop", False)), tracks=tracks)); print(who, name, f"{t[-1]:.2f} s")
    j = json.dumps(head).encode(); Path(out).write_bytes(struct.pack("<I", len(j)) + j + bytes(blob))

if __name__ == "__main__": main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:])
