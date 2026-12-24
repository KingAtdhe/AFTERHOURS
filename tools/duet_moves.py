"""The choreography of the paired emotes (see make_duets.py; channels as in emote_moves.py).

gap     metres between the two; way: "" facing each other, "side" next to each
        other looking the same way, "back" back to back
same    both do the same movement (they mirror each other around the middle)
both, a, b   channels and hands for both or for one role
meet    shared places by name: (x from a to b, height, z) in metres around the middle
Hand places starting with @ belong to the partner ("@back", "@waist", "@shoulderL",
"@shoulderR", "@head"); with "=" at the end the offset and the directions are
the character's own, without it they turn with the partner's body.
"""
import numpy as np
from emote_moves import S, PI, ramp, within, steps, soften
DUETS = {}
def duet(name, **d): DUETS[name] = d
def path(x, y, z): return lambda t: np.column_stack([np.broadcast_to(c(t) if callable(c) else c, t.shape) for c in (x, y, z)])

# --- greetings
pump = lambda t: within(t, .95, 2.05, .25) * S(2 * PI * 2.4 * (t - .95))
SHAKE = ("mid", (.030, 0, .004), (1, .02, 0), (0, .04, -1), dict(hand="grip", pole=(-.35, -1, .35)))
duet("handshake", length=2.9, gap=1.02, same=True, meet=dict(mid=path(0, lambda t: 1.03 + .028 * pump(t), 0)),
     both=dict(Right=[(0, "idle"), (.42, "sh", (.42, -.62, -.02), (.95, .10, 0), (0, .1, -1), dict(hand="flat", pole=(-.4, -1, .3))), (.74,) + SHAKE, (2.12,) + SHAKE, (2.36, "sh", (.42, -.62, .02), (.95, -.05, 0), (0, .1, -1), dict(hand="soft", pole=(-.4, -1, .3))), (2.85, "idle")],
               px=((0, 0), (.7, .035), (2.1, .03), (2.9, 0)), bend=((0, 0), (.7, 5), (1.4, 3), (2.1, 4), (2.9, 0)), nod=((0, 0), (.6, -2), (.95, 7), (1.35, -2), (2.1, 0), (2.9, 0)), twist=((0, 0), (.7, 7), (2.1, 6), (2.9, 0)), cock=((0, 0), (1.2, 4), (2.9, 0)), pz=((0, 0), (.9, .02), (2.9, 0)), py=((0, 0), (.7, -.012), (2.1, -.012), (2.9, 0)), Rheel=0))

BUMP = lambda x: ("mid", (x, 0, 0), (1, .0, 0), (0, -1, -.12), dict(hand="fist", touch="knuckle", pole=(-.3, -1, .55)))
duet("fist_bump", length=2.0, gap=1.16, same=True, meet=dict(mid=(0, 1.17, 0)),
     both=dict(Right=[(0, "idle"), (.45, "sh", (.22, -.42, .10), (1, .1, 0), (0, -1, -.1), dict(hand="fist", pole=(-.7, -1, .5))), (.78,) + BUMP(.028), (.95,) + BUMP(.026), (1.14,) + BUMP(-.10), (1.45, "sh", (.42, -.40, .10), (.8, .5, 0), (0, -.4, -1), dict(hand="open", pole=(-.4, -1, .5))), (1.95, "idle")],
               twist=((0, 0), (.42, -8), (.82, 11), (1.2, 5), (2, 0)), px=((0, 0), (.42, -.02), (.82, .03), (2, 0)), bend=((0, 0), (.42, -2), (.82, 4), (2, 0)), nod=((0, 0), (.5, -4), (.9, 5), (1.3, -2), (2, 0)), cock=((0, 0), (.9, -5), (1.4, 4), (2, 0)), py=((0, 0), (.42, -.02), (.8, -.008), (2, 0)), hipyaw=((0, 0), (.42, -3), (.82, 4), (2, 0))))

PALM = lambda x: ("mid", (x, 0, 0), (.10, 1, 0), (1, -.06, 0), dict(hand="open", pole=(-.35, -1, .45)))
duet("high_five", length=2.0, gap=.98, same=True, meet=dict(mid=(0, 1.60, 0)),
     both=dict(Right=[(0, "idle"), (.42, "sh", (-.02, .22, .52), (-.35, 1, .1), (1, .3, 0), dict(hand="open", pole=(-.5, -.8, .8))), (.74,) + PALM(0), (.84,) + PALM(-.002), (1.05,) + PALM(-.16), (1.4, "sh", (.40, -.20, .20), (.6, .8, 0), (.3, -.3, -1), dict(hand="soft", pole=(-.4, -1, .5))), (1.95, "idle")],
               twist=((0, 0), (.42, -13), (.76, 10), (1.1, 4), (2, 0)), side=((0, 0), (.42, 3), (.76, -6), (1.1, -2), (2, 0)), bend=((0, 0), (.42, -5), (.76, 4), (2, 0)), px=((0, 0), (.42, -.04), (.76, .03), (2, 0)), py=((0, 0), (.42, -.045), (.76, .0), (1.1, -.01), (2, 0)), shrugR=((0, 0), (.42, 8), (.76, 14), (1.1, 8), (2, 0)), nod=((0, 0), (.42, -6), (.8, -8), (1.2, 2), (2, 0)), Lheel=((0, 0), (.5, 0), (.76, 9), (1.15, 0)), Rheel=((0, 0), (.5, 0), (.76, 14), (1.2, 0))))

# --- the hug: a short, friendly one. Shoulders meet, hips stay apart.
HOLD = 3.0
OVER = lambda dy=0: ("@back=", (.055, -.10 + dy, .02), (.10, -.72, -.62), (-1, -.05, .0), dict(hand="flat", pole=(-.05, .45, 1)))
UNDER = lambda dy=0: ("@back=", (.105, -.27 + dy, .0), (.0, .30, 1), (-1, 0, 0), dict(hand="flat", pole=(-.2, -.6, 1)))
def pat(t): return .010 * within(t, 1.9, 2.75, .2) * (.5 - .5 * np.cos(2 * PI * 2.2 * (t - 1.9)))
duet("hug", length=4.2, gap=.50, same=True,
     both=dict(Right=[(0, "idle"), (.45, "sh", (.62, .02, .42), (.95, .15, -.1), (0, -.3, -1), dict(hand="soft", pole=(-.2, -.6, 1))), (.80, "@shoulderL=", (.08, .12, .05), (.70, -.45, -.55), (-.5, -.8, -.1), dict(hand="flat", pole=(-.1, .3, 1))), (1.15,) + OVER(), (HOLD,) + OVER(-.02), (3.35, "@shoulderL=", (.04, .14, .09), (.80, -.35, -.40), (-.4, -.8, -.2), dict(hand="soft", pole=(-.1, .3, 1))), (3.65, "sh", (.62, -.15, .42), (.95, -.1, .1), (0, -.4, -1), dict(hand="soft", pole=(-.2, -.8, 1))), (4.15, "idle")],
               Left=[(0, "idle"), (.45, "sh", (.62, -.38, .42), (.95, -.05, -.1), (0, .0, -1), dict(hand="soft", pole=(-.2, -.8, 1))), (.82, "@waist=", (.09, .12, -.25), (.75, .1, .65), (-.6, 0, .8), dict(hand="flat", pole=(-.2, -.6, 1))), (1.18,) + UNDER(), (HOLD,) + UNDER(.0), (3.35, "@waist=", (.05, .12, -.27), (.80, 0, .55), (-.5, 0, .8), dict(hand="soft", pole=(-.2, -.6, 1))), (3.65, "sh", (.60, -.50, .45), (.95, -.1, -.1), (0, 0, -1), dict(hand="soft", pole=(-.2, -.8, 1))), (4.15, "idle")],
               px=((0, 0), (.45, .02), (1.1, .035), (HOLD, .035), (3.6, .01), (4.2, 0)), tilt=((0, 0), (1.1, 3), (HOLD, 3), (3.7, 0), (4.2, 0)), bend=((0, 0), (.45, 4), (1.15, 10), (HOLD, 10), (3.7, 1), (4.2, 0)), side=((0, 0), (.5, 2), (1.15, -7), (HOLD, -7), (3.7, 0), (4.2, 0)), cock=((0, 0), (1.15, -7), (HOLD, -7), (3.7, 2), (4.2, 0)), look=((0, 0), (1.15, 10), (HOLD, 10), (3.6, 0), (4.2, 0)), nod=((0, 0), (.5, -3), (1.2, -3), (HOLD, -3), (3.6, 3), (4.2, 0)),
               pz=lambda t: -.012 * within(t, 1.0, 3.1, .4) * S(2 * PI * (t - 1.0) / 2.1), shrugR=((0, 0), (.8, 13), (1.2, 12), (HOLD, 12), (3.6, 3), (4.2, 0)), py=((0, 0), (1.1, -.012), (HOLD, -.012), (4.2, 0)), Lheel=0, Rheel=0))
DUETS["hug"]["both"]["Right+"] = lambda t: np.column_stack([-pat(t), 0 * t, 0 * t])

# --- dances. Beat 1 is time 0, 120 beats a minute; they follow the music that plays.
beat = lambda t, k=1.0: (.5 + .5 * np.cos(4 * PI * t)) ** k
W, LEG = .21, .87                       # side step in leg lengths; a leg in metres
LEAD = [(.42, 1, 0, W), (3.42, 4, W, 0), (5.42, 6, 0, -W), (6.42, 7, -W, 0)]; FOLLOW = [(1.42, 2, 0, W), (2.42, 3, W, 0), (4.42, 5, 0, -W), (7.42, 8, -W, 0)]
drift = soften(lambda t: np.interp((t / .5) % 8, [0, .3, 1.1, 2.3, 3.1, 4.3, 5.1, 6.3, 7.1, 8], [0, 0, W * .55, W * .55, 0, 0, -W * .55, -W * .55, 0, 0]))
def sideways(role):
    """Both go to the same side of the room, so one leads with the left foot and one with the right."""
    k, first, second = (-1, "L", "R") if role == "a" else (1, "R", "L"); d = dict(pz=lambda t: k * drift(t))
    for foot, table in ((first, LEAD), (second, FOLLOW)):
        d[foot + "z"] = lambda t, table=table: k * steps(t, table)[0]; d[foot + "y"] = lambda t, table=table: .08 * steps(t, table)[1]; d[foot + "heel"] = lambda t, table=table: 15 * steps(t, table)[1]
    return d
gone = lambda t: -drift(t) * LEG            # where the pair is, across the line between them
slow = lambda t, ph=0.0: S(PI * t / 2 + ph)  # one cycle in the four seconds
def joined(role, spots, up):
    """Both hands held: one offers the palm upwards, the other lays theirs on it."""
    n = 1 if up else -1; k = 1 if role == "a" else -1; out = {}
    for hand, own in (("Right", 1), ("Left", -1)):
        spot = spots[0] if own * k < 0 else spots[1]; key = (spot, (-.012, 0, 0), (1, .12, -.10 * own), (0, n, 0), dict(hand="cup" if up else "soft", pole=(-.25, -1, .7)))
        out[hand] = [(0,) + key, (4.0,) + key]
    return out
def salsa(role):
    k = 1 if role == "a" else -1; d = sideways(role); d.update(joined(role, ("near", "far"), role == "a"))
    d.update(py=lambda t: -.030 - .020 * beat(t - .03), hiproll=lambda t: 5.5 * S(2 * PI * t - .4) , hipyaw=lambda t: 7 * S(2 * PI * t + .5), twist=lambda t: -8 * S(2 * PI * t + .3), side=lambda t: -4 * S(2 * PI * t - .2), bend=lambda t: 1 + 2 * beat(t - .05), nod=lambda t: 3 * beat(t - .06) - 2, cock=lambda t: k * 5 * slow(t, .3), look=lambda t: 5 * slow(t, 1.0) * k, shrug=lambda t: 2.5 * beat(t - .02), knees=5)
    return d
duet("dance_salsa", length=4.0, loop=True, gap=.74, a=salsa("a"), b=salsa("b"),
     meet=dict(near=path(lambda t: .055 * S(2 * PI * t), lambda t: 1.09 + .018 * beat(t - .05) + .02 * slow(t), lambda t: gone(t) - .25 - .03 * slow(t, .5)), far=path(lambda t: -.055 * S(2 * PI * t), lambda t: 1.09 + .018 * beat(t - .05) - .02 * slow(t), lambda t: gone(t) + .25 - .03 * slow(t, .5))))

def boogie(role):
    k = 1 if role == "a" else -1; d = joined(role, ("near", "far"), role == "b"); turn = lambda t: S(2 * PI * t)
    d.update(py=lambda t: -.030 - .030 * beat(t), pz=lambda t: -k * .040 * turn(t), px=lambda t: -.035 + .02 * S(4 * PI * t), twist=lambda t: k * k * 17 * turn(t), hipyaw=lambda t: -9 * turn(t), hiproll=lambda t: -k * 4 * turn(t), bend=lambda t: 6 + 3 * beat(t - .04), nod=lambda t: 6 * beat(t - .05) - 6, look=lambda t: -13 * turn(t), cock=lambda t: k * 6 * slow(t), shrug=lambda t: 4 + 3 * beat(t), knees=9,
             Lheel=lambda t: 17 * np.maximum(0, turn(t) * k) ** 1.4, Rheel=lambda t: 17 * np.maximum(0, -turn(t) * k) ** 1.4)
    return d
# One hand goes out while the other comes back, like pulling a rope; the arms open wide on the second bar.
wide = lambda t: ramp(t, 1.75, 2.25) * (1 - ramp(t, 3.55, 3.95))
duet("dance_boogie", length=4.0, loop=True, gap=.92, a=boogie("a"), b=boogie("b"),
     meet=dict(near=path(lambda t: .13 * S(2 * PI * t), lambda t: 1.08 + .03 * beat(t) + .16 * wide(t), lambda t: -.23 - .17 * wide(t)), far=path(lambda t: -.13 * S(2 * PI * t), lambda t: 1.08 + .03 * beat(t) + .16 * wide(t), lambda t: .23 + .17 * wide(t))))

SW = .10
SL = [(.8, 2, 0, SW), (4.8, 6, SW, 0)]; SF = [(2.6, 3.6, 0, SW), (6.6, 7.6, SW, 0)]
swayed = lambda t: SW * .5 + SW * .85 * S(PI * t / 2 - PI * .30)
def slowly(role):
    k, first, second = (-1, "L", "R") if role == "a" else (1, "R", "L"); d = dict(pz=lambda t: k * swayed(t))
    for foot, table in ((first, SL), (second, SF)): d[foot + "z"] = lambda t, table=table: k * steps(t, table)[0]; d[foot + "y"] = lambda t, table=table: .022 * steps(t, table)[1]; d[foot + "heel"] = lambda t, table=table: 9 * steps(t, table)[1]
    d.update(py=-.012, hiproll=lambda t: -k * 2.4 * S(PI * t / 2 - PI * .30), side=lambda t: k * 3.0 * S(PI * t / 2 - PI * .30 - .3), bend=2, tilt=0, nod=lambda t: 1.5 * slow(t, .6), knees=2)
    if role == "a":
        ON_BACK = ("@back=", (.040, -.20, .075), (.05, .16, -1), (-1, 0, 0), dict(hand="flat", pole=(-.35, -.55, 1))); OUT = ("side", (0, -.012, 0), (.55, .30, -.75), (.75, .25, .55), dict(hand="cup", pole=(-.45, -1, .8)))
        d.update(Right=[(0,) + ON_BACK, (4.0,) + ON_BACK], Left=[(0,) + OUT, (4.0,) + OUT], look=lambda t: 8 + 2 * slow(t), cock=lambda t: 3 + 1.5 * slow(t, 1))
    else:
        ON_SHOULDER = ("@shoulderR=", (-.085, -.030, -.015), (.48, .82, .14), (.82, -.50, .0), dict(hand="soft", pole=(-.15, -1, .75))); OUT = ("side", (0, .012, 0), (.55, .30, .75), (.75, -.25, -.55), dict(hand="soft", pole=(-.45, -1, .8)))
        d.update(Left=[(0,) + ON_SHOULDER, (4.0,) + ON_SHOULDER], Right=[(0,) + OUT, (4.0,) + OUT], look=lambda t: 7 + 2 * slow(t, 1), cock=lambda t: 5 + 1.5 * slow(t))
    return d
duet("dance_slow", length=4.0, loop=True, gap=.50, a=slowly("a"), b=slowly("b"), meet=dict(side=path(0, lambda t: 1.27 + .012 * slow(t, .4), lambda t: -.50 - swayed(t) * LEG)))

# --- hand in hand: standing, and walking on the walk clip (two strides)
def holding(role, **more):
    k = 1 if role == "a" else -1; hand = "Right" if role == "a" else "Left"; key = ("mid", (0, 0, 0), (.10, -1, 0), (-k, 0, .15 * k), dict(hand="cup", pole=(-1, -.2, .25)))
    return {hand: [(0,) + key, (more["length"],) + key], **{n: v for n, v in more.items() if n != "length"}}
breath = lambda t: S(2 * PI * t / 5)
duet("hands_stand", length=5.0, loop=True, gap=.62, way="side", meet=dict(mid=path(.02, lambda t: .845 + .003 * breath(t), 0)),
     a=holding("a", length=5.0, pz=lambda t: .022 * breath(t), hiproll=lambda t: 1.4 * breath(t), look=lambda t: -12 - 7 * S(2 * PI * t / 5 + 1), cock=lambda t: 2 * breath(t), bend=lambda t: .6 * S(4 * PI * t / 5)),
     b=holding("b", length=5.0, pz=lambda t: -.022 * breath(t), hiproll=lambda t: -1.4 * breath(t), look=lambda t: 12 + 7 * S(2 * PI * t / 5 + 2.4), cock=lambda t: -2 * breath(t), bend=lambda t: .6 * S(4 * PI * t / 5 + 1)))
STRIDE = 2.375
duet("hands_walk", length=STRIDE, loop=True, gap=.62, way="side", meet=dict(mid=path(lambda t: .03 + .045 * S(4 * PI * t / STRIDE), lambda t: .85 - .008 * np.cos(4 * PI * t / STRIDE * 2), 0)),
     a=holding("a", length=STRIDE, clip="walk", free=True, look=-5), b=holding("b", length=STRIDE, clip="walk", free=True, look=5))

# --- poses for a photo together; they breathe but hold still enough to frame
alive = lambda t, ph=0.0: S(2 * PI * t / 5 + ph)
HIP = ("world", (.03, 1.10, .215), (.72, -.42, -.30), (-.15, -.10, -1), dict(hand="soft", pole=(-.55, .0, 1)))
CHEEK = ("eyes", (.02, -.13, .50), (-.05, .95, .25), (1, .05, -.05), dict(hand="peace", pole=(-.1, -1, .55)))
AROUND = ("@shoulderR=", (-.010, .012, .02), (.55, -.35, .60), (-.25, -1, .1), dict(hand="soft", pole=(-1, .15, .2)))
LOW = ("@waist=", (.075, .12, -.03), (.10, .15, -1), (1, 0, .1), dict(hand="flat", pole=(-1, -.55, .4)))
duet("pose_friends", length=5.0, loop=True, gap=.54, way="side",
     a=dict(Right=[(0,) + AROUND, (5.0,) + AROUND], Left=[(0,) + CHEEK, (5.0,) + CHEEK], pz=lambda t: .045 + .006 * alive(t), side=4, hiproll=3, cock=8, nod=-3, look=-3, bend=lambda t: .7 * alive(t, .5), shrugR=8, Lheel=7),
     b=dict(Left=[(0,) + LOW, (5.0,) + LOW], Right=[(0,) + HIP, (5.0,) + HIP], pz=lambda t: -.045 + .006 * alive(t), side=-4, hiproll=-3, cock=-8, nod=-3, look=3, bend=lambda t: .7 * alive(t, 1.4), Rheel=12))
UPWARD = lambda k: ("mid", (0, 0, 0), (.10, 1, 0), (0, 0, k), dict(hand="grip", pole=(.25, -.4, -.8)))
def raised(role):
    k = 1 if role == "a" else -1; key = UPWARD(k); return {("Right" if role == "a" else "Left"): [(0,) + key, (5.0,) + key], ("Left" if role == "a" else "Right"): [(0,) + HIP, (5.0,) + HIP]}
duet("pose_cheer", length=5.0, loop=True, gap=.76, way="side", meet=dict(mid=path(.05, lambda t: 1.93 + .012 * alive(t), 0)),
     a=dict(**raised("a"), pz=.02, side=1, cock=lambda t: -5 + alive(t), nod=-8, look=-8, hiproll=5, Lheel=10, shrugR=16, bend=lambda t: -3 + .8 * alive(t)),
     b=dict(**raised("b"), pz=-.02, side=-1, cock=lambda t: 5 - alive(t), nod=-8, look=8, hiproll=-5, Rheel=10, shrugL=16, bend=lambda t: -3 + .8 * alive(t, 1)))
FOLD_R = ("chest", (.20, -.50, -.13), (-.22, .22, -1), (-1, -.1, .2), dict(hand="flat", pole=(-.1, -.8, 1)))
FOLD_L = ("chest", (.36, -.46, -.10), (-.30, .10, -1), (-1, -.1, .3), dict(hand="flat", pole=(-.1, -.8, 1)))
duet("pose_back", length=5.0, loop=True, gap=.27, way="back", same=True,
     both=dict(Left=[(0,) + FOLD_R, (5.0,) + FOLD_R], Right=[(0,) + FOLD_L, (5.0,) + FOLD_L], tilt=-3, bend=lambda t: -2 + .7 * alive(t), look=-32, nod=-3, cock=-3, px=.02, twist=-5, pz=.01, hiproll=2, Lheel=0))

# --- round four, for a date. Arm in arm: the left one offers the elbow, the other's hand
# lies on that forearm. Standing and walking, like hand in hand.
def linked(role, **more):
    L_ = more.pop("length")
    if role == "a": key = ("arm", (0, 0, 0), (.62, .02, -.78), (-.30, -.10, -.95), dict(hand="soft", touch="wrist", pole=(-.65, -.75, .55))); hand = "Right"
    else: key = ("lay", (0, 0, 0), (.70, -.10, -.70), (-.10, -1, -.05), dict(hand="soft", pole=(-.75, -.75, -.05))); hand = "Left"
    return {hand: [(0,) + key, (L_,) + key], **more, "length": L_}
LINK = lambda y: dict(arm=path(.225, y, -.165), lay=path(.13, lambda t: (y(t) if callable(y) else y) + .055, -.075))
duet("arms_stand", length=5.0, loop=True, gap=.50, way="side", meet=LINK(lambda t: 1.06 + .003 * breath(t)),
     a=linked("a", length=5.0, pz=lambda t: .02 * breath(t), hiproll=lambda t: 1.4 * breath(t), look=lambda t: -14 - 8 * S(2 * PI * t / 5 + 1), cock=lambda t: 2 * breath(t), bend=lambda t: .6 * S(4 * PI * t / 5)),
     b=linked("b", length=5.0, pz=lambda t: -.03 - .02 * breath(t), side=-3, hiproll=lambda t: -1.4 * breath(t), look=lambda t: 13 + 8 * S(2 * PI * t / 5 + 2.4), cock=lambda t: -5 - 3 * breath(t), bend=lambda t: .6 * S(4 * PI * t / 5 + 1)))
duet("arms_walk", length=STRIDE, loop=True, gap=.50, way="side", meet=LINK(lambda t: 1.06 - .010 * np.cos(4 * PI * t / STRIDE * 2)),
     a=linked("a", length=STRIDE, clip="walk", free=True, look=-7, bend=-2), b=linked("b", length=STRIDE, clip="walk", free=True, look=8, side=-2, cock=-4))

# Offering a flower: brought out from behind, held out, taken, smelled. It changes hands at TAKEN.
TAKEN = 2.35
STEM = lambda x, y, dz=0.0: ("mid", (x, y, dz), (.72, .10, -.35), (.0, -.05, -1), dict(hand="snap", pole=(-.4, -1, .4)))
duet("offer_flower", length=6.0, gap=.98, meet=dict(mid=(0, 1.22, 0)),
     a=dict(Right=[(0, "idle"), (.45, "back", (-.16, -.72, .10), (-.05, -.2, -1), (-1, 0, 0), dict(hand="snap", pole=(-.7, -.3, 1))), (.80, "sh", (.12, -.75, .42), (.6, -.6, .1), (0, 0, -1), dict(hand="snap", pole=(-.7, -.8, .6))), (1.30,) + STEM(-.09, -.02), (2.25,) + STEM(-.08, 0), (TAKEN + .12,) + STEM(-.10, 0), (2.75, "sh", (.52, -.40, .10), (.8, .1, 0), (0, .5, -1), dict(hand="open", pole=(-.4, -1, .5))), (3.35, "chest", (.05, -.26, -.12), (.06, .30, -1), (-1, .05, 0), dict(hand="flat", pole=(-.2, -.75, 1))), (5.0, "chest", (.05, -.26, -.12), (.06, .30, -1), (-1, .05, 0), dict(hand="flat", pole=(-.2, -.75, 1))), (5.9, "idle")],
            tilt=((0, 0), (1.3, 7), (2.3, 8), (3.0, 0), (6, 0)), bend=((0, 0), (.45, -3), (1.3, 9), (2.3, 10), (3.0, -1), (3.7, 6), (4.6, 5), (6, 0)), nod=((0, 0), (1.3, -9), (2.3, -10), (3.0, 0), (3.8, 6), (4.6, 0), (6, 0)), px=((0, 0), (1.3, .05), (2.3, .05), (3.1, 0), (6, 0)), cock=((0, 0), (1.5, 6), (2.3, 6), (3.6, -5), (5, -4), (6, 0)), pz=((0, 0), (3.6, .04), (5, .04), (6, 0)), hiproll=((0, 0), (3.6, 3), (5, 3), (6, 0)), twist=((0, 0), (1.3, 9), (2.3, 9), (3.2, 0), (6, 0)), shrug=((0, 0), (1.4, 4), (2.3, 4), (3.3, 0), (6, 0))),
     b=dict(Right=[(0, "idle"), (1.55, "sh", (.36, -.58, .05), (.8, .3, 0), (0, .3, -1), dict(hand="soft")), (TAKEN - .12,) + STEM(-.055, -.07), (TAKEN + .25,) + STEM(-.09, -.05), (3.05, "chest", (.40, -.20, -.06), (.05, .30, -.95), (-1, .0, -.1), dict(hand="snap", pole=(-.3, -1, .8))), (3.55, "mouth", (.19, -.40, .02), (-.10, .35, -.93), (-1, .0, -.1), dict(hand="snap", pole=(-.3, -1, .9))), (4.55, "mouth", (.20, -.41, .02), (-.10, .35, -.93), (-1, .0, -.1), dict(hand="snap", pole=(-.3, -1, .9))), (5.1, "chest", (.44, -.26, .02), (.15, .30, -.94), (-1, .0, -.1), dict(hand="snap", pole=(-.3, -1, .8))), (6.0, "chest", (.44, -.30, .02), (.15, .30, -.94), (-1, .0, -.1), dict(hand="snap", pole=(-.3, -1, .8)))],
            Left=[(0, "idle"), (.95, "chest", (.05, -.20, -.10), (.05, .35, -1), (-1, .05, 0), dict(hand="flat", pole=(-.2, -.75, 1))), (2.7, "chest", (.05, -.20, -.10), (.05, .35, -1), (-1, .05, 0), dict(hand="flat", pole=(-.2, -.75, 1))), (3.6, "idle")],
            bend=((0, 0), (.95, -4), (2.2, 6), (3.0, 0), (3.6, 7), (4.5, 7), (5.2, 0), (6, 0)), nod=((0, 0), (1.1, 8), (2.2, 5), (3.0, 4), (3.6, 17), (4.5, 16), (5.2, -4), (6, 0)), shrug=((0, 0), (.95, 9), (1.5, 6), (2.4, 0), (3.7, 6), (4.5, 5), (5.3, 0)), px=((0, 0), (1.8, 0), (2.3, .03), (3.0, 0), (6, 0)), cock=((0, 0), (1.2, -7), (2.4, 0), (3.7, 6), (5.2, 8), (6, 0)), pz=((0, 0), (2.8, .0), (3.6, -.04), (5.2, -.04), (6, 0)), hiproll=((0, 0), (2.8, 0), (3.6, -3), (5.2, -3), (6, 0)), Lheel=0, Rheel=0))

# A toast: glasses up, together at CLINK, a sip, down again.
CLINK = 1.30
GLASS = lambda x, y=0.0: ("mid", (x, y, .0), (.55, .12, -.80), (-.30, .0, -.95), dict(hand="grip", pole=(-.4, -1, .5)))
LOWGLASS = ("chest", (.42, -.52, .16), (.62, .12, -.75), (-.55, 0, -.8), dict(hand="grip", pole=(-.45, -1, .5)))
SIP = lambda dy=0.0: ("mouth", (.115, -.115 + dy, .09), (.10, .42, -.90), (-.98, .10, -.10), dict(hand="grip", pole=(-.05, -.75, 1)))
duet("toast", length=5.4, gap=1.02, same=True, meet=dict(mid=(0, 1.36, 0)),
     both=dict(Right=[(0, "idle"), (.50,) + LOWGLASS, (.80,) + LOWGLASS, (1.22,) + GLASS(-.075), (CLINK + .04,) + GLASS(-.055), (1.62,) + GLASS(-.13, .02), (2.30,) + SIP(), (2.75,) + SIP(.03), (3.10,) + SIP(.02), (3.75, "chest", (.44, -.34, .14), (.62, .12, -.75), (-.55, 0, -.8), dict(hand="grip", pole=(-.45, -1, .5))), (4.5,) + LOWGLASS, (5.35, "idle")],
               bend=((0, 0), (.8, 0), (1.3, 7), (1.7, 3), (2.4, -4), (3.1, -4), (3.8, 1), (5.4, 0)), nod=((0, 0), (.8, 3), (1.3, -3), (2.2, 1), (2.7, -13), (3.1, -11), (3.7, 5), (5.4, 0)), twist=((0, 0), (1.3, 10), (1.8, 6), (2.5, 0), (5.4, 0)), px=((0, 0), (1.3, .05), (1.9, .0), (5.4, 0)), cock=((0, 0), (1.4, 6), (2.3, 0), (3.8, 7), (4.6, 5), (5.4, 0)), pz=((0, 0), (2.4, .035), (4.4, .035), (5.4, 0)), hiproll=((0, 0), (2.4, 3), (4.4, 3), (5.4, 0)), Lheel=0, Rheel=0))

# The slow dance with a turn under the raised hand: eight steps of 45 degrees in four seconds.
TURN0, TURN1 = 2.0, 6.0
go = lambda t: ramp(t, TURN0 - .7, TURN0 + .1) * (1 - ramp(t, TURN1 - .1, TURN1 + .9))    # 0 close together, 1 arm up
about = lambda t: -360 * np.clip((t - TURN0) / (TURN1 - TURN0), 0, 1)
def stairs(t, first):
    """Heading of a foot, and how high it is: it goes 90 degrees in half a second, then waits."""
    u = (t - TURN0 - first) / 1.0; k = np.floor(u); f = u - k; s = np.where(u < 0, 0, np.where(k >= 4, 4, k + np.clip(f / .36, 0, 1) ** 2 * (3 - 2 * np.clip(f / .36, 0, 1)))); up = np.where((u >= 0) & (k < 4) & (f < .5), np.maximum(S(PI * np.clip(f / .5, 0, 1)), 0) ** .55, 0); return -90 * s, up
# From the middle of the stance to the ball of each shoe, in leg lengths: a foot turns on it
# (make_emotes.py), so the whole way around the body has to be written out here.
BALL = {"L": (.182, -.151), "R": (.128, .163)}
def spun(side, first):
    x, z = BALL[side]; at = lambda t: np.radians(stairs(t, first)[0])
    return {side + "yaw": lambda t: stairs(t, first)[0], side + "x": lambda t: x * (np.cos(at(t)) - 1) + z * S(at(t)), side + "z": lambda t: -x * S(at(t)) + z * (np.cos(at(t)) - 1), side + "y": lambda t: .055 * stairs(t, first)[1], side + "heel": lambda t: 10 * stairs(t, first)[1]}
lilt = lambda t: S(PI * t / 2)
OVERHEAD = ("top", (0, -.010, 0), (.10, .75, -.60), (.60, .15, .75), dict(hand="cup", pole=(.0, -.55, -1)))
SIDEHOLD = ("side", (0, -.012, 0), (.55, .30, -.75), (.75, .25, .55), dict(hand="cup", pole=(-.45, -1, .8)))
A_BACK = ("@back=", (.040, -.20, .075), (.05, .16, -1), (-1, 0, 0), dict(hand="flat", pole=(-.35, -.55, 1)))
ABOVE = ("sh", (-.16, .80, -.34), (.10, .85, -.45), (.75, .20, .55), dict(hand="soft", pole=(.10, -.30, 1)))
B_SIDE = ("side", (0, .012, 0), (.55, .30, .75), (.75, -.25, -.55), dict(hand="soft", pole=(-.45, -1, .8)))
B_SHOULDER = ("@shoulderR=", (-.085, -.030, -.015), (.48, .82, .14), (.82, -.50, .0), dict(hand="soft", pole=(-.15, -1, .75)))
OUTSIDE = ("sh", (.12, -.72, .52), (.25, -.75, .60), (.0, -.35, -.9), dict(hand="soft", pole=(-.6, -.5, .8)))
duet("dance_turn", length=8.0, loop=True, gap=.56, meet=dict(side=path(0, lambda t: 1.27 + .012 * lilt(t), -.50), top=path(.17, lambda t: 1.985 + .010 * lilt(t), .0)),
     a=dict(Left=[(0,) + SIDEHOLD, (1.2,) + SIDEHOLD, (2.0,) + OVERHEAD, (6.0,) + OVERHEAD, (6.8,) + SIDEHOLD, (8.0,) + SIDEHOLD], Right=[(0,) + A_BACK, (1.2,) + A_BACK, (1.9, "sh", (.42, -.60, .30), (.75, .0, -.1), (0, .4, -1), dict(hand="soft", pole=(-.5, -1, .5))), (4.0, "sh", (.36, -.66, .30), (.75, .0, -.1), (0, .4, -1), dict(hand="soft", pole=(-.5, -1, .5))), (6.1, "sh", (.42, -.60, .30), (.75, .0, -.1), (0, .4, -1), dict(hand="soft", pole=(-.5, -1, .5))), (6.9,) + A_BACK, (8.0,) + A_BACK],
            px=lambda t: -.085 * go(t), pz=lambda t: .035 * lilt(t), hiproll=lambda t: 2.4 * lilt(t), side=lambda t: -2.6 * lilt(t - .2), look=lambda t: 8 * (1 - go(t)), nod=lambda t: -4 * go(t) + 1.5 * lilt(t), cock=lambda t: 3 + 4 * go(t), bend=lambda t: 2 - 3 * go(t), Lheel=lambda t: 7 * np.maximum(0, lilt(t)), Rheel=lambda t: 7 * np.maximum(0, -lilt(t)), knees=2),
     b=dict(Right=[(0,) + B_SIDE, (1.2,) + B_SIDE, (2.0,) + ABOVE, (6.0,) + ABOVE, (6.8,) + B_SIDE, (8.0,) + B_SIDE], Left=[(0,) + B_SHOULDER, (1.1,) + B_SHOULDER, (1.8,) + OUTSIDE, (6.1,) + OUTSIDE, (6.95,) + B_SHOULDER, (8.0,) + B_SHOULDER],
            hipyaw=about, px=lambda t: .035 * (np.cos(np.radians(about(t))) - 1), pz=lambda t: -.035 * S(np.radians(about(t))) + .035 * lilt(t) * (1 - go(t)), hiproll=lambda t: 2.4 * lilt(t) * (1 - go(t)), side=lambda t: -2.6 * lilt(t - .2) * (1 - go(t)), look=lambda t: 7 * (1 - go(t)) - 16 * within(t, 2.4, 5.6, .6), nod=lambda t: -4 * go(t), cock=lambda t: 5 * (1 - go(t)), bend=lambda t: 2 - 5 * go(t), py=lambda t: -.012 + .012 * go(t), knees=2, **spun("R", 0.0), **{k: v for k, v in spun("L", .5).items()}))

# --- a game: arm wrestling at a table 1.04 m high. The clip is a scale, not a time: at 0 s the
# left one (a) has lost, at 2 s both stand still, at 4 s a has won. games drive it by hand.
tip = lambda t: np.radians(74) * (t - 2) / 2
CLASP = lambda n: ("mid", (-.026, 0, 0), (.42, .80, -.30), (.45, -.20, -.86), dict(hand="grip", pole=(-.42, -1, .42)))
EDGE = ("world", (.22, 1.235, .27), (.60, -.05, -.75), (0, -1, 0), dict(hand="soft", pole=(-.7, -.6, .8)))
duet("arm_wrestle", length=4.0, gap=.98, meet=dict(mid=path(0, lambda t: 1.07 + .265 * np.cos(tip(t)), lambda t: -.265 * S(tip(t)))),
     a=dict(Right=[(0,) + CLASP(1), (4.0,) + CLASP(1)], Left=[(0,) + EDGE, (4.0,) + EDGE], px=.055, py=-.06, tilt=13, bend=lambda t: 17 + 3 * S(tip(t)), side=lambda t: -13 * S(tip(t)), twist=lambda t: 10 + 13 * S(tip(t)), nod=-14, look=lambda t: -8 - 9 * S(tip(t)), cock=lambda t: 6 * S(tip(t)), shrug=5, Lx=.10, Rx=-.16, Ryaw=-18, Rheel=16, knees=4),
     b=dict(Right=[(0,) + CLASP(-1), (4.0,) + CLASP(-1)], Left=[(0,) + EDGE, (4.0,) + EDGE], px=.055, py=-.06, tilt=13, bend=lambda t: 17 - 3 * S(tip(t)), side=lambda t: 13 * S(tip(t)), twist=lambda t: 10 - 13 * S(tip(t)), nod=-14, look=lambda t: -8 + 9 * S(tip(t)), cock=lambda t: -6 * S(tip(t)), shrug=5, Lx=.10, Rx=-.16, Ryaw=-18, Rheel=16, knees=4))

for name in ("arms_stand", "offer_flower", "toast", "dance_turn", "arm_wrestle"): DUETS[name]["coarse"] = True   # slow ones need fewer keys
