#!/usr/bin/env python3
"""Walking, running, gestures and dances from generated and recorded motions (Tripo).

All sources lie in one file (moves.glb, docs/round4_motion.md names its clips in order);
natural.py lays them on our skeletons. Walks and runs are put end to end three times and the
middle one is kept, so a stride never ends; then the way they cover is taken out. Dances
are cut to whole beats and played at 120.

python tools/natural_actions.py <folder> [clip ...]          -> <folder>/{emotes,manners}/<body>.bin
godot --headless --path client -s ../tools/build_emotes.gd -- <folder>/emotes add
godot --headless --path client -s ../tools/build_emotes.gd -- <folder>/manners manners add
"""
import json, os, struct, sys
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.signal import find_peaks
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, str(Path(__file__).parent))
from make_emotes import Body, solve, FPS, unit
from natural import Source, lay, seam, seated, mirrored, livelier
FILE = Path(os.environ.get("MOTION_SOURCE", "/home/claude/src3d/motion6")) / "moves.glb"; AVATARS = Path("/home/claude/src3d/avatars")
CLIPS = "walk_w walk_m run_w run_m lively_w lively_m listen_wait wave_clap laugh_cheer think_point dance_groove dance_hiphop dance_latin spar knockdown p_clap p_cheer p_laugh p_look p_hit p_wave".split()
_read = {}
OWN = Path(os.environ.get("MOTION_OWN", "/home/claude/src3d/motion7"))  # <name>.glb, one clip each: made for a woman or for a man (Uthana)
def source(name):
    if name not in _read: _read[name] = Source(FILE, CLIPS.index(name)) if name in CLIPS else Source(OWN / (name + ".glb"))
    s = _read[name]; return s.cut(0, (s.T - 1) / FPS)
PINNED = dict(plant=True, home=True)

# --- on the way: clip, from, seconds of one stride, strides, options
def crossing(s, near):
    """The moment next to `near` at which the right foot passes the left one."""
    x = s.at["LeftFoot"][:, 0] - s.at["RightFoot"][:, 0]; k = np.flatnonzero((x[:-1] > 0) & (x[1:] <= 0)); k = k + x[k] / (x[k] - x[k + 1]); return k[np.abs(k / FPS - near).argmin()] / FPS

def ahead(s, a, b):
    """Turned so that seconds a to b lead along +x."""
    way = s.at["Hips"][min(int(b * FPS), s.T - 1)] - s.at["Hips"][int(a * FPS)]; C = R.from_euler("y", np.degrees(np.arctan2(way[2], way[0])), degrees=True); s.turn = {k: C * v for k, v in s.turn.items()}; s.at = {k: C.apply(v) for k, v in s.at.items()}; s.finger = {k: C * v for k, v in s.finger.items()}; return s

UPPER = ["Spine", "Spine1", "Spine2", "Neck", "Head"] + [a + b for a in ("Left", "Right") for b in ("Shoulder", "Arm", "ForeArm", "Hand")]
def strides(name, near, count, stride, fade):
    """`count` whole strides, from the right foot passing the left one to the same again."""
    s = ahead(source(name), near, near + 2.5); a = crossing(s, near); b = a
    for _ in range(count): b = crossing(s, b + stride)
    s.at = {k: v - s.at["Hips"][int(a * FPS)] * [1, 0, 1] for k, v in s.at.items()}; return seam(s, a, b, fade)

def pockets(body, q, p, x, y, z, deep):
    """Hands in the trousers: wrists at the rim of the pocket, fingers down inside the thigh, where nothing shows."""
    B = body.id; turn = body.world(q)[B["Hips"]] * body.F0[B["Hips"]][0].inv()
    for s, m in (("Left", -1), ("Right", 1)):
        G, P = body.place(q, p); a, el, h = (P[B[s + n]] for n in ("Arm", "ForeArm", "Hand")); goal = P[B[s + "UpLeg"]] + turn.apply([x, y, m * z]); down = P[B[s + "Leg"]] - P[B[s + "UpLeg"]]; aim = P[B[s + "UpLeg"]] + down * deep + turn.apply([.012, 0, m * .012]) - goal
        pole = turn.apply([-1.0, 0, m * .55]); G1, tip, _ = body.limb(q, p, s + "Arm", s + "ForeArm", s + "Hand", goal, pole); elbow = a + G1[B[s + "Arm"]].apply(body.offset[B[s + "ForeArm"]])
        def swing(n, old, v, u):
            c = np.cross(unit(v), unit(u)); k = np.linalg.norm(c, axis=1); W = body.world(q); q[B[s + n]] = (W[body.parent[B[s + n]]].inv() * R.from_rotvec(c / np.maximum(k, 1e-9)[:, None] * np.arctan2(k, (unit(v) * unit(u)).sum(1))[:, None]) * old).as_quat()
        swing("Arm", G[B[s + "Arm"]], el - a, elbow - a); swing("ForeArm", G[B[s + "ForeArm"]], h - el, tip - elbow); W, P = body.place(q, p); swing("Hand", W[B[s + "Hand"]], P[B[s + "HandMiddle1"]] - P[B[s + "Hand"]], aim)
    return q, p

def going(body, name, near, count, e):
    if "pace" in e:  # stretched until a standing shoe goes back exactly this fast
        e = dict(e); pace = e.pop("pace"); e["stretch"] = 1.0
        for _ in range(3): *made, v = going(body, name, near, count, {**e, "_speed": 1}); e["stretch"] *= pace / v
        print("   stretched %.2f" % e["stretch"]); return going(body, name, near, count, e)
    c = strides(name, near, count, e["_stride"], e.get("_fade", .3)); s = source(name)
    if "upper" in e:  # her own legs and hips, the trunk and arms of another way to walk, step by step
        u = strides(*e["upper"][:2], count, e["upper"][2], .3); u = u.cut(0, (u.T - 1) / FPS, (u.T - 1) / (c.T - 1))
        for k in UPPER: c.turn[k] = c.turn["Hips"] * u.turn["Hips"].inv() * u.turn[k]
        for k in c.finger: c.finger[k] = c.turn["Hips"] * u.turn["Hips"].inv() * u.finger[k]
    T = c.T; way = c.at["Hips"][-1] - c.at["Hips"][0]; way = way * [1, 0, 1]
    long = object.__new__(Source); long.__dict__.update(c.__dict__); long.T = 3 * (T - 1) + 1; at = np.arange(long.T); n, f = np.divmod(at, T - 1)
    drift = lambda k: np.outer(k, way)
    long.turn = {k: R.from_quat(v.as_quat()[f]) for k, v in c.turn.items()}; long.at = {k: v[f] + drift(n) for k, v in c.at.items()}; long.finger = {k: R.from_quat(v.as_quat()[f]) for k, v in c.finger.items()}
    if "stretch" in e:  # longer strides: everything along the way, and the shoes a little higher
        long.at = {k: v * [e["stretch"], 1, 1] for k, v in long.at.items()}; way = way * e["stretch"]
        for side in ("Left", "Right"):
            for part in ("Foot", "ToeBase"): v = long.at[side + part]; low = v[:, 1].min(); long.at[side + part] = np.column_stack([v[:, 0], low + (v[:, 1] - low) * (1 + .6 * (e["stretch"] - 1)), v[:, 2]])
    if "apart" in e:  # men set their shoes a little wider, metres to each side
        for side, z in (("Left", -1), ("Right", 1)):
            for part in ("Foot", "ToeBase"): long.at[side + part] = long.at[side + part] + [0, 0, z * e["apart"]]
    if "arms" in e:  # shoulders further apart: the arms swing beside the body
        for side, z in (("Left", 1), ("Right", -1)):
            for part in ("Arm", "ForeArm", "Hand"): long.turn[side + part] = R.from_euler("x", z * e["arms"], degrees=True) * long.turn[side + part]
    if "sway" in e:  # how far the pelvis tips and turns
        h = long.turn["Hips"]; mean = h.mean(); long.turn["Hips"] = mean * R.from_rotvec((mean.inv() * h).as_rotvec() * e["sway"])
    if "swing" in e: long = livelier(long, e["swing"])
    t, q, p = lay(body, long, {"home": False, "pin": False, "calm": .7, "touch": 0, "onface": 0, "meet": 0, **{k: v for k, v in e.items() if k not in ("arms", "sway", "swing", "stretch", "upper", "apart", "pocket") and k[0] != "_"}})
    keep = slice(T - 1, 2 * (T - 1) + 1); q = {i: v[keep] for i, v in q.items()}; p = {i: v[keep].copy() for i, v in p.items()}; H = body.id["Hips"]; k = body.leg / s.leg; line = np.linspace(0, 1, T)[:, None]
    p[H] -= way * k * line + [0, 0, 0]; p[H][:, [0, 2]] -= p[H][:, [0, 2]].mean(0); p[H][:, 0] += e.get("_x", 0) * body.leg
    if "pocket" in e and "_speed" not in e: q, p = pockets(body, q, p, *e["pocket"])
    for i in q: q[i][-1] = q[i][0]
    for i in p: p[i][-1] = p[i][0]
    P = body.place(q, p)[1]; v = []
    for side in ("Left", "Right"):
        toe = P[body.id[side + "ToeBase"]]; low = toe[:-1, 1] < toe[:, 1].min() + .012; v += list(-np.diff(toe[:, 0])[low] * FPS)
    if "_speed" in e: return None, np.median(v)
    lands = [round(float(x), 2) for side in ("Left", "Right") for x in find_peaks(np.tile((P[body.id[side + "Foot"]][:-1, 0]), 2), distance=T // 6)[0] / (T - 1) if x < 1]
    print("   %s %s: %.2f s, way of the body %.3f, of a standing shoe %.3f a second (legs of %.3f); shoes furthest ahead at %s" % (body.who, name, (T - 1) / FPS, np.linalg.norm(way) * k * FPS / (T - 1), np.median(v), body.leg, sorted(lands)))
    return np.arange(T) / FPS, q, p
# Everybody has a walk and a run of their own sex; never give one body the clip of the other.
MOVING = {"walk": {"female": ["walk_female", 1.1, 2, dict(_stride=1.0, stretch=1.12)], "male": ["walk_male", 1.1, 2, dict(_stride=1.0, stretch=1.12, apart=.025)]},
          "run": {"female": ["run_female", .6, 2, dict(_stride=.5, stretch=1.24)], "male": ["run_male", .6, 2, dict(_stride=.5, stretch=1.3, apart=.012)]}}
# Other ways to walk (emotes.gd STYLES). Women keep the legs of their own walk where the clip is a man's.
HERS = lambda upper, near, stride, **e: ["walk_female", 1.1, 2, {**dict(_stride=1.0, pace=.65, upper=(upper, near, stride)), **e}]
HIS = lambda name, near, stride, **e: [name, near, 2, {**dict(_stride=stride, pace=.60, apart=.025), **e}]
STYLES = {"walk_easy": {"female": HERS("pockets", 1.2, 1.1, pocket=(.012, .03, .042, .42), hand="fist"), "male": HIS("pockets", 1.2, 1.1, pocket=(.022, .03, .042, .42), hand="fist")},
          "walk_proud": {"female": HERS("proud", 1.1, 1.0, swing=.8), "male": HIS("proud", 1.1, 1.0, swing=.85)},
          "walk_model": {"female": ["hips", 1.0, 2, dict(_stride=.85, pace=.65)], "male": HIS("strut", .9, .8)},
          "walk_bouncy": {"female": HERS("elated", 1.1, 1.0, swing=.7), "male": HIS("shoulders", 1.0, 1.0)},
          "walk_tired": {"female": HERS("depressed", 1.1, 1.0, pace=.563), "male": HIS("depressed", 1.1, 1.0, pace=.52)}}

# --- standing, talking: loops on planted shoes
LOOPS = {
    "idle_e": {"female": ["p_look", .7, 14.9, {}], "male": ["idle_male", 3.0, 9.8, {}]}, "idle_f": ["listen_wait", 12.6, 22.9, {}],
    "talk_c": {"female": ["lively_w", 1.0, 9.8, {"chin": 4}], "male": ["lively_m", 9.8, 19.6, {"mirror": 1, "wide": 1.2, "chin": 3}]}, "talk_d": {"female": ["lively_w", 10.4, 19.6, {"chin": 4}], "male": ["lively_m", 9.8, 19.6, {"wide": 1.35, "chin": 3}]}}
SEATED = {"sit_talk_c": {"female": ["lively_w", 10.4, 19.6, {}], "male": ["lively_m", 9.8, 19.6, {"wide": 1.3}]}}

# --- gestures: from, to, options for lay(). Not used: clapping (uneven), the sparring and the
# knock-down (nobody gets up again; those of play_moves.py meet the other person), walk_m (goes sideways).
ONCE = {"wave": ["wave_clap", 2.15, 5.35, dict(handR=((0, "relax"), (.4, "open"), (2.5, "open"), (2.9, "relax")), onface=0, out=28)],
        "laugh": ["laugh_cheer", 1.95, 6.15, dict(chin=4)], "laugh_hard": ["p_laugh", .15, 5.45, {}], "cheer": ["laugh_cheer", 8.95, 11.35, dict(plant=False, hand=((0, "relax"), (.35, "fist"), (1.6, "fist"), (2.1, "relax")))],
        "think": ["think_point", 2.15, 7.75, dict(handL=((0, "relax"), (.5, "chin"), (4.6, "chin"), (5.2, "relax")))], "point": ["think_point", 10.55, 13.15, dict(handR=((0, "relax"), (.4, "point"), (1.8, "point"), (2.2, "relax")))]}
# --- dances: from about, beats, beats a minute of the source
DANCES = {"dance_hiphop": ["dance_hiphop", (2.4, 3.4), 16, (140, 158), {}], "dance_latin": {"female": ["dance_latin", (1.0, 4.2), 16, (165, 180), {}], "male": ["latin_male", (2.9, 3.8), 8, (114, 121), dict(lean=-23, chin=-8, hand="cup", first=4, twice=1, py=.02, apart=.035)]}}

def beats(s, low, high, a, b):
    """Tempo and first beat: the moments at which hands, feet and head come to rest."""
    v = sum(np.linalg.norm(np.gradient(gaussian_filter1d(s.at[j] - (0 if "Foot" in j or j == "Hips" else s.at["Hips"]), 1, axis=0), axis=0), axis=1) for j in ("Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Head", "LeftForeArm", "RightForeArm"))
    w = v[int(a * FPS):int(b * FPS)]; t = find_peaks(-w, prominence=np.std(w) * .25)[0] / FPS + a; f = np.arange(low, high, .25) / 60; z = np.array([np.exp(2j * np.pi * x * t).mean() for x in f]); k = np.abs(z).argmax(); return f[k] * 60, (np.angle(z[k]) / (2 * np.pi * f[k])) % (1 / f[k])

def dancing(body, name, start, count, tempo, e):
    s = source(name).face(); bpm, first = beats(s, *tempo, start[0], start[0] + count * 60 / tempo[0] + 1); beat = 60 / bpm; long = count * beat; best = (9e9, 0)
    J = [j for j in s.at if j != "Hips"]
    for k in range(200):
        a = first + k * beat
        if a < start[0] or a > start[1] or a + long > (s.T - 2) / FPS: continue
        i, j = int(round(a * FPS)), int(round((a + long) * FPS)); d = np.sqrt(np.mean([((s.at[x][j] - s.at["Hips"][j] * [1, 0, 1] - s.at[x][i] + s.at["Hips"][i] * [1, 0, 1]) ** 2).sum() for x in J])) / s.leg; best = min(best, (d, a))
    a = best[1]; rate = long / (count * .5); c = seam(s, a, a + long, .55, rate); c.at = {k: v - np.outer(np.linspace(0, 1, c.T), (c.at["Hips"][-1] - c.at["Hips"][0]) * [1, 0, 1]) for k, v in c.at.items()}
    mid = (c.at["LeftFoot"] + c.at["RightFoot"]).mean(0) / 2 * [1, 0, 1]; c.at = {k: v - mid for k, v in c.at.items()}
    for side, z in (("Left", -1), ("Right", 1)):
        for part in ("Foot", "ToeBase"): c.at[side + part] = c.at[side + part] + [0, 0, z * e.get("apart", 0)]
    print("   %s: %.1f beats a minute, from %.2f, ends %.2f apart, played %.2f as fast" % (name, bpm, a, best[0], rate)); t, q, p = lay(body, c, {"home": False, "loop": True, "calm": 1.0, "onface": 0, **{k: v for k, v in e.items() if k not in ("twice", "apart", "first")}})
    if "first" in e:  # begins this many beats later, where the feet are close together
        k = e["first"] * FPS // 2; q, p = ({i: np.concatenate([v[k:-1], v[:k + 1]]) for i, v in x.items()} for x in (q, p))
    if "twice" in e: q, p = ({i: np.concatenate([v[:-1], v]) for i, v in x.items()} for x in (q, p)); t = np.arange(len(q[0])) / FPS
    return t, q, p

def cut(name, a, b, o, loop):
    s = source(name).face(at=int((a + .1) * FPS)) if not loop else source(name).face(); s = mirrored(s) if o.get("mirror") else s; s = seam(s, a, b, .7, o.get("rate", 1.0)) if loop else s.cut(a, b, o.get("rate", 1.0)); s = livelier(s, o["wide"]) if "wide" in o else s
    if "out" in o:  # a raised right arm further away from the face
        up = np.clip((s.at["RightHand"][:, 1] - s.at["Hips"][:, 1]) / s.leg / .6, 0, 1); up = up * up * (3 - 2 * up)
        for part in ("Arm", "ForeArm", "Hand"): s.turn["Right" + part] = R.from_euler("y", (-o["out"] * up)[:, None], degrees=True) * s.turn["Right" + part]
    return s

def make(body, only):
    want = lambda n: not only or n in only; own = lambda x: x[body.who] if isinstance(x, dict) else x; bare = lambda o: {k: v for k, v in o.items() if k not in ("mirror", "wide", "rate", "out")}
    for n, x in MOVING.items():
        if want(n): name, near, n_, e = own(x); yield "manners", n, 1, True, *going(body, name, near, n_, dict(e))
    for n, x in STYLES.items():
        if want(n): name, near, n_, e = own(x); yield "emotes", n, 1, True, *going(body, name, near, n_, dict(e))
    for n, x in LOOPS.items():
        if want(n): name, a, b, o = own(x); yield "manners", n, 2 if "talk" in n else 3, True, *lay(body, cut(name, a, b, o, True), {**PINNED, "loop": True, **bare(o)})
    if any(want(n) for n in SEATED):
        from manner_moves import MOVES
        base = solve(body, {**MOVES["sit"], "Right": None, "Left": None, "name": "sit", "life": .5, "look": 0, "cock": 0, "side": 0, "bend": 4})
        for n, x in SEATED.items(): name, a, b, o = own(x); yield "manners", n, 2, True, *seated(body, cut(name, a, b, o, True), base, lift=o.get("lift", 24), chin=-12)
    for n, (name, a, b, o) in ONCE.items():
        if want(n): yield "emotes", n, 1, False, *lay(body, cut(name, a, b, o, False), {**PINNED, **bare(o)})
    for n, x in DANCES.items():
        if want(n): name, start, count, tempo, e = own(x); yield "emotes", n, 1, True, *dancing(body, name, start, count, tempo, e)

def write(path, body, made):
    head, blob, names = [], bytearray(), [n.get("name", "") for n in body.nodes]
    for name, step, loop, t, q, p in made:
        n = (len(t) - 1) // step * step + 1
        if n < len(t): near = np.round(np.linspace(0, len(t) - 1, n)).astype(int); q, p = {i: v[near] for i, v in q.items()}, {i: v[near] for i, v in p.items()}
        rows, tracks = len(range(0, n, step)), []
        for b, i in body.id.items():
            if not names[i].startswith("mixamorig:") or b.endswith(("4", "_End")): continue
            v = q[i][::step].copy()
            for k in range(1, len(v)):
                if v[k] @ v[k - 1] < 0: v[k] *= -1
            still = len(v) > 2 and np.abs(v - v[0]).max() < .03 and "Hand" in b and b[-1] in "123"; tracks.append([names[i], "r", 1 if still else rows]); blob += (v[:1] if still else v).astype("<f4").tobytes()
        tracks.append(["mixamorig:Hips", "p", rows]); blob += p[body.id["Hips"]][::step].astype("<f4").tobytes(); head.append(dict(name=name, frames=rows, fps=FPS / step, loop=loop, tracks=tracks)); print(body.who, name, "%.2f s" % ((rows - 1) * step / FPS))
    path.parent.mkdir(parents=True, exist_ok=True); j = json.dumps(head).encode(); path.write_bytes(struct.pack("<I", len(j)) + j + bytes(blob))

if __name__ == "__main__":
    folder = Path(sys.argv[1])
    for who in ("female", "male"):
        body = Body(str(AVATARS / f"{who}-avatar-mobile.glb"), who); made = {"emotes": [], "manners": []}
        for kind, *rest in make(body, sys.argv[2:]): made[kind].append(rest)
        for kind in made: write(folder / kind / f"{who}.bin", body, made[kind])
