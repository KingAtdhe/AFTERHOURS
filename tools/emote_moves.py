"""The choreography: channels and hand spots for every emote (see make_emotes.py).

Body channels are keyed (seconds, value). px/py/pz move the pelvis in leg
lengths; bend/twist/side turn the trunk, nod/look/cock the head, all in degrees
(forward, to the character's left, to its right). Hand keys are
(seconds, spot, position in arm lengths, finger direction, palm direction, options);
z points away from the body's middle for either hand.
"""
import numpy as np
S = np.sin; PI = np.pi
def ramp(t, a, b): x = np.clip((t - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def within(t, a, b, soft=.2): return ramp(t, a, a + soft) * (1 - ramp(t, b - soft, b))
def outward(f): return lambda t: np.column_stack([0 * t, 0 * t, f(t)])
MOVES = {}
def move(name, **e): MOVES[name] = e

# --- the standing idle with both shoes planted and the weight drifting between them
move("idle", length=15 + 11 / 30, clip="idle", loop=True, pz=lambda t: .034 * S(2 * PI * t / 15.36 + .4) + .012 * S(6 * PI * t / 15.36), hiproll=lambda t: 1.6 * S(2 * PI * t / 15.36 + .4),
     side=lambda t: -1.9 * S(2 * PI * t / 15.36 + .2), Lheel=0, Rheel=0)

move("wave", length=2.3, clip="wave", pz=((0, 0), (.6, .03), (1.7, .03), (2.3, 0)))
BEAT = .36; CLAPS = [.52 + BEAT * k for k in range(6)]
def gap(t): return np.where((t > CLAPS[0] - BEAT / 2) & (t < CLAPS[-1] + BEAT / 2), np.abs(S(PI * (t - CLAPS[0]) / BEAT)) ** .85, 1.0)
CLAP = lambda z: [(0, "idle"), (.34, "chest", (.56, -.20, 0), (.62, .76, -.10), (0, .05, -1), dict(hand="flat", pole=(-.3, -1, .75))), (2.52, "chest", (.56, -.20, 0), (.62, .76, -.10), (0, .05, -1), dict(hand="flat", pole=(-.3, -1, .75))), (3.1, "idle")]
bounce = lambda t: within(t, .3, 2.6) * np.cos(2 * PI * (t - CLAPS[0]) / BEAT)
move("clap", length=3.1, Right=CLAP(1), Left=CLAP(-1), **{"Right+": lambda t: np.column_stack([.0 * t, .05 * gap(t), .44 * gap(t)]), "Left+": lambda t: np.column_stack([0 * t, -.03 * gap(t), .20 * gap(t)])},
     py=lambda t: -.012 * within(t, .2, 2.8) - .008 * bounce(t), pz=((0, 0), (.6, .03), (1.6, -.02), (2.5, .02), (3.1, 0)), bend=((0, 0), (.25, -2), (.7, 5), (2.2, 6), (3.1, 0)), nod=lambda t: 3 * within(t, .3, 2.7) + 2.2 * bounce(t),
     cock=((0, 0), (.7, 5), (1.6, -3), (2.4, 4), (3.1, 0)), shrug=lambda t: 3 * within(t, .3, 2.7))

shake = lambda t: within(t, .55, 2.75, .35) * S(2 * PI * 4.4 * t) * (.75 + .25 * S(2 * PI * .9 * t))
BELLY = (.10, -.66, .0)
move("laugh", length=3.6, bend=lambda t: 20 * ramp(t, .35, .95) * (1 - .62 * ramp(t, 1.75, 2.3)) * (1 - ramp(t, 2.9, 3.55)) - 7 * within(t, .05, .75, .3) - 10 * within(t, 1.8, 2.9, .4) + 1.3 * shake(t),
     nod=lambda t: 13 * within(t, .5, 1.8, .4) - 15 * within(t, 1.75, 2.9, .4) - 5 * within(t, .05, .6, .25) + 2.0 * shake(t - .05), cock=((0, 0), (1, -5), (2.2, 6), (3.0, 3), (3.6, 0)), look=((0, 0), (1.1, 6), (2.3, -6), (3.6, 0)),
     shrug=lambda t: 6 * within(t, .4, 3.0, .4) + 3.2 * shake(t), py=lambda t: -.045 * within(t, .4, 2.9, .5) + .006 * shake(t), px=((0, 0), (.3, .012), (1.0, -.05), (2.3, .01), (3.6, 0)), tilt=((0, 0), (1, 6), (2.3, -1), (3.6, 0)), pz=((0, 0), (1.1, -.04), (2.4, .03), (3.6, 0)),
     Right=[(0, "idle"), (.55, "chest", BELLY, (.10, .12, -1), (-1, 0, -.1), dict(hand="soft", pole=(-.1, -.35, 1))), (2.85, "chest", BELLY, (.10, .12, -1), (-1, 0, -.1), dict(hand="soft", pole=(-.1, -.35, 1))), (3.55, "idle")],
     Left=[(0, "idle"), (.38, "chest", (.30, -.55, .30), (.3, .8, -.4), (-.6, .2, -.7), dict(hand="soft", pole=(-.2, -1, .8))), (.78, "mouth", (.11, -.02, .08), (.10, .75, -.65), (-1, .05, -.1), dict(hand="soft", pole=(.1, -1, .55))), (1.75, "mouth", (.11, -.02, .08), (.10, .75, -.65), (-1, .05, -.1), dict(hand="soft", pole=(.1, -1, .55))),
           (2.25, "chest", (.34, -.70, .35), (.7, .2, -.6), (-.3, .8, -.5), dict(hand="soft", pole=(-.2, -1, .8))), (2.75, "chest", (.34, -.74, .35), (.7, .2, -.6), (-.3, .8, -.5), dict(hand="soft", pole=(-.2, -1, .8))), (3.5, "idle")])

SHRUG = [(0, "idle"), (.30, "sh", (.12, -.92, .16), (.75, -.5, .1), (-.2, -.1, -1), dict(hand="soft")), (.62, "sh", (.34, -.58, .50), (.55, .16, .82), (-.10, 1, .0), dict(hand="open", pole=(-.4, -1, .15))), (.78, "sh", (.34, -.62, .47), (.55, .10, .82), (-.10, 1, .0), dict(hand="open", pole=(-.4, -1, .15))),
         (1.55, "sh", (.33, -.62, .46), (.55, .08, .82), (-.10, 1, .0), dict(hand="open", pole=(-.4, -1, .15))), (2.3, "idle")]
move("shrug", length=2.4, Right=SHRUG, Left=[(k[0] + (.03 if 0 < k[0] < 2 else 0),) + k[1:] for k in SHRUG], shrug=((0, 0), (.28, -3), (.62, 17), (.8, 14), (1.5, 13), (1.95, -2), (2.4, 0)),
     cock=((0, 0), (.3, -2), (.72, 11), (1.5, 9), (2.4, 0)), nod=((0, 0), (.3, 4), (.7, -4), (1.5, -2), (2.4, 0)), look=((0, 0), (.7, -4), (1.4, 5), (2.4, 0)), bend=((0, 0), (.3, 3), (.65, -4), (1.5, -3), (2.4, 0)), py=((0, 0), (.3, -.03), (.65, -.004), (1.5, -.006), (1.95, -.02), (2.4, 0)), pz=((0, 0), (.7, .035), (1.6, .03), (2.4, 0)), hiproll=((0, 0), (.7, 2), (1.6, 2), (2.4, 0)))

AIM = dict(hand="point", pole=(-.15, -1, .35)); aimed = lambda x, y: ("sh", (x, y, .12), (.985, .10, .02), (0, -.55, -.85), AIM)
move("point", length=2.6, Right=[(0, "idle"), (.36, "sh", (.16, -.42, .10), (.8, .55, -.1), (0, -.2, -1), dict(hand="point", pole=(-.6, -.9, .7)))] + [(a,) + aimed(x, y) for a, x, y in ((.66, .80, .03), (.80, .74, .0), (1.12, .74, .0), (1.26, .66, .03), (1.40, .80, .01), (1.54, .75, .0), (1.9, .74, -.01))] + [(2.55, "idle")],
     twist=((0, 0), (.36, -13), (.68, 14), (.85, 11), (1.9, 11), (2.6, 0)), hipyaw=((0, 0), (.36, -4), (.7, 5), (1.9, 4), (2.6, 0)), look=((0, 0), (.3, 3), (.7, -11), (1.9, -10), (2.6, 0)), bend=((0, 0), (.36, -3), (.7, 5), (1.9, 4), (2.6, 0)), px=((0, 0), (.36, -.04), (.7, .06), (1.9, .05), (2.6, 0)), py=((0, 0), (.36, -.025), (.7, -.02), (1.9, -.015), (2.6, 0)), pz=((0, 0), (.7, -.02), (1.9, -.02), (2.6, 0)),
     nod=((0, 0), (.7, -2), (1.33, 2), (1.45, -2), (2.6, 0)), Rheel=((0, 0), (.7, 9), (1.9, 8), (2.4, 0)))

HEART_SPOT = ("chest", (.03, -.25, -.12), (.06, .30, -1), (-1, .05, 0), dict(hand="flat", pole=(-.2, -.75, 1)))
move("bow", length=3.3, tilt=((0, 0), (.45, -2), (1.15, 25), (1.75, 26), (2.55, -1), (3.3, 0)), bend=((0, 0), (.45, -3), (1.2, 19), (1.75, 20), (2.6, -2), (3.3, 0)), nod=((0, 0), (.45, -3), (1.25, 14), (1.75, 15), (2.7, -4), (3.3, 0)),
     px=((0, 0), (.45, .01), (1.15, -.17), (1.75, -.175), (2.55, .01), (3.3, 0)), py=((0, 0), (1.15, -.035), (1.75, -.035), (2.55, 0), (3.3, 0)), pz=((0, 0), (.8, .02), (2, .02), (3.3, 0)), look=((0, 0), (.5, 4), (1.3, 0), (3.3, 0)),
     Right=[(0, "idle"), (.28, "sh", (.42, -.72, .30), (.8, -.2, .1), (0, .3, -1), dict(hand="soft"))] + [(a,) + HEART_SPOT for a in (.68, 2.45)] + [(3.2, "idle")],
     Left=[(0, "idle"), (.55, "sh", (-.30, -.86, .30), (-.2, -.95, .1), (.1, 0, -1), dict(hand="soft", pole=(-.7, -.1, .8)))] + [(a, "back", (-.05, -.60, .10), (-.05, .15, -1), (-1, 0, 0), dict(hand="soft", pole=(-.7, -.3, 1))) for a in (1.05, 2.3)] + [(2.75, "sh", (-.30, -.86, .28), (-.2, -.95, .1), (.1, 0, -1), dict(hand="soft", pole=(-.7, -.1, .8))), (3.2, "idle")])

LIPS = dict(hand="flat", touch="Middle", pole=(.0, -.6, 1)); lips = ("mouth", (-.02, .0, .01), (-.40, .86, -.30), (-.90, -.40, -.05), LIPS)
move("blow_kiss", length=3.0, Right=[(0, "idle"), (.34, "sh", (.36, -.45, -.10), (.0, .9, -.3), (-1, 0, 0), dict(hand="flat")), (.68,) + lips, (1.06,) + lips, (1.36, "mouth", (.34, -.10, .10), (.86, .42, .05), (-.1, .9, -.1), dict(hand="flat", pole=(.1, -1, .8))), (1.78, "sh", (.70, -.06, .30), (.88, .10, .46), (-.1, 1, 0), dict(hand="open", pole=(-.1, -1, .6))), (2.12, "sh", (.66, -.12, .36), (.84, .0, .5), (-.1, 1, 0), dict(hand="open", pole=(-.1, -1, .6))), (2.92, "idle")],
     bend=((0, 0), (.6, -4), (1.05, -5), (1.5, 9), (2.0, 6), (3, 0)), nod=((0, 0), (.6, 4), (1.05, 3), (1.45, -7), (2.0, -4), (3, 0)), cock=((0, 0), (.7, 6), (1.1, 6), (1.7, -8), (2.2, -6), (3, 0)), px=((0, 0), (.7, -.03), (1.1, -.035), (1.6, .06), (2.1, .05), (3, 0)), py=((0, 0), (.7, -.012), (1.1, -.03), (1.55, -.012), (3, 0)), twist=((0, 0), (.8, 5), (1.7, -5), (3, 0)), shrug=((0, 0), (.8, 4), (1.6, -2), (3, 0)), hiproll=((0, 0), (1.1, 2), (1.8, -3), (3, 0)), pz=((0, 0), (1.1, .03), (1.9, -.04), (3, 0)), Lheel=((0, 0), (1.2, 0), (1.6, 0), (3, 0)))

CHIN = ("chin", (-.02, -.045, .10), (-.42, .72, -.56), (-.80, .35, .30), dict(hand="chin", touch="wrist", pole=(.35, -1, .10)))
def chin(dx, dy): return ("chin", (.10 + dx, -.25 + dy, .16), (-.34, .86, -.36), (-.80, -.10, -.55), dict(hand="chin", touch="wrist", pole=(.55, -1, .10)))
ARMS = ("elbow", (.17, -.05, .06), (.22, .10, -1), (-.15, 1, .05), dict(hand="cup", pole=(.6, -.35, .9)))
move("think", length=4.2, Right=[(0, "idle"), (.38, "sh", (.34, -.50, .0), (.3, .9, -.2), (-.6, 0, -.8), dict(hand="soft"))] + [(a,) + chin(x, y) for a, x, y in ((.85, 0, 0), (1.9, 0, 0), (2.05, .03, -.02), (2.2, 0, 0), (2.35, .03, -.02), (2.5, 0, 0), (3.2, 0, 0))] + [(3.58, "sh", (.36, -.52, .08), (.6, .6, -.2), (-.4, .1, -1), dict(hand="soft")), (4.1, "idle")],
     Left=[(0, "idle"), (.35, "chest", (.34, -.72, .25), (.7, .1, -.7), (-.4, .8, 0), dict(hand="soft")), (.95,) + ARMS, (3.2,) + ARMS, (3.55, "chest", (.40, -.62, .22), (.7, .1, -.7), (-.4, .8, 0), dict(hand="soft")), (4.05, "idle")], order=("Right", "Left"),
     bend=((0, 0), (.4, 3), (1.0, -2), (3.2, -1), (4.2, 0)), nod=((0, 0), (.6, 6), (1.3, -5), (2.6, -8), (3.2, 3), (4.2, 0)), look=((0, 0), (1.3, 11), (1.9, 12), (2.5, -10), (3.1, -8), (4.2, 0)), cock=((0, 0), (1.2, -7), (2.0, -6), (2.7, 6), (4.2, 0)), pz=((0, 0), (1, .055), (2.1, .05), (2.7, -.045), (3.3, -.04), (4.2, 0)), hiproll=((0, 0), (1, 3), (2.1, 3), (2.7, -3), (4.2, 0)), py=((0, 0), (1, -.01), (4.2, 0)), Lheel=((0, 0), (1, 5), (2.1, 5), (2.5, 0), (4.2, 0)))

FIST = lambda y, z, x=.12: ("sh", (x, y, z), (-.12, 1, .10), (.35, 0, -1), dict(hand="fist", pole=(.25, -.25, 1)))
BACK = ("sh", (-.72, -.72, .22), (-.45, -.85, .1), (0, .1, -1), dict(hand="fist", pole=(-1, -.2, .4)))
def hop(t):
    u = np.clip((t - .56) / .50, 0, 1); return .30 * 4 * u * (1 - u)
move("cheer", sink=1, length=2.9, hop=hop, py=lambda t: -.20 * within(t, .10, .60, .24) * (t < .9) + 1.0 * hop(t) - .155 * ramp(t, 1.02, 1.17) * (1 - ramp(t, 1.17, 1.55)) - .022 * within(t, 1.5, 2.3) * (1 - np.cos(2 * PI * (t - 1.5) / .4)), bend=((0, 0), (.40, 24), (.62, -4), (.9, -6), (1.17, 13), (1.6, -5), (2.2, -4), (2.9, 0)), tilt=((0, 0), (.40, 12), (.62, 0), (1.05, 0), (1.17, 8), (1.6, 0), (2.9, 0)), px=((0, 0), (.4, -.06), (.62, .0), (1.17, -.035), (1.6, 0), (2.9, 0)),
     nod=((0, 0), (.38, -12), (.75, -9), (1.2, -4), (1.6, -11), (2.2, -9), (2.9, 0)), Lheel=((0, 0), (.42, 0), (.56, 30), (.8, 26), (1.02, 14), (1.10, 0), (2.9, 0)), Rheel=((0, 0), (.42, 0), (.56, 30), (.8, 26), (1.02, 14), (1.10, 0), (2.9, 0)), shrug=((0, 0), (.4, -3), (.75, 12), (2.2, 9), (2.9, 0)),
     Right=[(0, "idle"), (.40,) + BACK, (.55, "sh", (.44, -.10, .16), (.75, .60, 0), (0, .1, -1), dict(hand="fist", pole=(-.5, -.8, .7))), (.72,) + FIST(.90, .22), (.98,) + FIST(.88, .25), (1.18,) + FIST(.55, .42), (1.50,) + FIST(.90, .20), (1.70,) + FIST(.62, .36), (1.90,) + FIST(.90, .20), (2.10,) + FIST(.66, .36), (2.85, "idle")],
     Left=[(0, "idle"), (.40,) + BACK, (.55, "sh", (.44, -.10, .16), (.75, .60, 0), (0, .1, -1), dict(hand="fist", pole=(-.5, -.8, .7))), (.72,) + FIST(.90, .22), (.98,) + FIST(.88, .25), (1.18,) + FIST(.52, .45), (1.52,) + FIST(.86, .26), (1.72,) + FIST(.60, .38), (1.92,) + FIST(.86, .26), (2.12,) + FIST(.62, .38), (2.85, "idle")], knees=((0, 0), (.4, 8), (.7, 4), (1.17, 8), (1.6, 0)))

PHONE = lambda x, y: ("sh", (x, y, .46), (.10, .97, .10), (-.80, .10, -.58), dict(hand="grip", pole=(.0, -1, .30)))
PEACE = lambda y: ("eyes", (.02, y, .62), (-.05, .95, .30), (1, .05, -.05), dict(hand="peace", pole=(-.1, -1, .55)))
move("selfie", length=4.4, Right=[(0, "idle"), (.42, "sh", (.34, -.62, .05), (.7, .6, -.1), (-.6, .7, -.2), dict(hand="grip"))] + [(a,) + PHONE(x, y) for a, x, y in ((.95, .52, .30), (1.12, .50, .25), (3.3, .50, .26))] + [(4.3, "idle")], Left=[(0, "idle"), (.70, "sh", (.26, -.50, .25), (.3, .9, 0), (.5, 0, -1), dict(hand="soft"))] + [(a,) + PEACE(y) for a, y in ((1.35, -.12), (1.5, -.16), (3.2, -.15))] + [(4.2, "idle")],
     twist=((0, 0), (1.0, -5), (3.3, -5), (4.4, 0)), look=((0, 0), (1.0, -19), (3.3, -18), (4.4, 0)), nod=((0, 0), (.5, 6), (1.1, -11), (3.3, -10), (4.4, 0)), cock=((0, 0), (1.3, 10), (2.2, 10), (2.7, -5), (3.3, -5), (4.4, 0)), bend=((0, 0), (.5, 4), (1.2, -4), (3.3, -4), (4.4, 0)), pz=((0, 0), (1.2, -.085), (3.3, -.08), (4.4, 0)), hiproll=((0, 0), (1.2, -6), (3.3, -6), (4.4, 0)), side=((0, 0), (1.2, 7), (3.3, 7), (4.4, 0)), py=((0, 0), (1.2, -.012), (3.3, -.012), (4.4, 0)), Rheel=((0, 0), (1.2, 14), (3.3, 14), (4.0, 0)))

HANDS = lambda x, y: ("chest", (x, y, .0), (-.20, .77, -.60), (.97, .12, -.17), dict(hand="heart", touch="Index", pole=(-.2, -.45, 1)))
move("heart_hands", length=3.4, Right=[(0, "idle"), (.40, "chest", (.30, -.60, .25), (.5, .6, -.5), (0, -.3, -1), dict(hand="soft"))] + [(a,) + HANDS(x, y) for a, x, y in ((.85, .42, .02), (1.05, .40, -.02), (1.35, .60, .06), (1.6, .58, .04), (2.4, .58, .04))] + [(3.3, "idle")],
     cock=((0, 0), (.9, -7), (1.6, 8), (2.4, 7), (3.4, 0)), bend=((0, 0), (.4, 3), (.95, -4), (1.4, 5), (2.4, 4), (3.4, 0)), nod=((0, 0), (.9, 4), (1.5, -3), (2.4, -2), (3.4, 0)), pz=((0, 0), (.9, .05), (1.6, -.05), (2.4, -.04), (3.4, 0)), hiproll=((0, 0), (.9, 3), (1.6, -4), (2.4, -3), (3.4, 0)), side=((0, 0), (.9, -3), (1.6, 4), (2.4, 3), (3.4, 0)), px=((0, 0), (.9, -.02), (1.5, .03), (3.4, 0)), py=((0, 0), (.5, -.02), (1.0, -.004), (1.4, -.012), (3.4, 0)), Rheel=((0, 0), (1.0, 0), (1.6, 12), (2.4, 12), (3.1, 0)), shrug=((0, 0), (1, 5), (2.4, 5), (3.4, 0)))
MOVES["heart_hands"]["Left"] = MOVES["heart_hands"]["Right"]

TOP = lambda y, z=.05: ("sh", (-.20, y, -.30), (-.12, .25, -1), (.0, 1, .15), dict(hand="flat", pole=(-.25, .1, 1)))
STRETCH = [(0, "idle"), (.45, "chest", (.34, -.62, .12), (.35, .1, -1), (-.2, -1, 0), dict(hand="soft", pole=(-.2, -.6, 1))), (.85, "brow", (.42, .02, .12), (.0, .15, -1), (.7, .6, 0), dict(hand="flat", pole=(.1, -.3, 1))), (1.30,) + TOP(.93), (1.55,) + TOP(.96), (3.0,) + TOP(.95), (3.35, "sh", (-.05, .55, .78), (-.05, .55, .85), (.3, -.5, .4), dict(hand="open", pole=(-.4, -.3, .6))), (3.70, "sh", (-.05, -.35, .86), (0, -.4, .9), (.2, -.9, -.3), dict(hand="soft", pole=(-.5, -.5, .5))), (4.35, "idle")]
move("stretch", length=4.4, Right=STRETCH, Left=STRETCH, shrug=((0, 0), (.6, 4), (1.4, 17), (3.0, 16), (3.6, 2), (4.4, 0)), bend=((0, 0), (.5, 5), (1.4, -9), (3.0, -8), (3.7, 2), (4.4, 0)), side=((0, 0), (1.45, 0), (1.95, 13), (2.2, 13), (2.7, -13), (2.95, -13), (3.4, 0), (4.4, 0)), nod=((0, 0), (.5, 5), (1.4, -10), (3.0, -8), (3.7, 5), (4.4, 0)), cock=((0, 0), (1.5, 0), (2.0, 5), (2.7, -5), (3.4, 0)),
     pz=((0, 0), (1.5, 0), (2.0, -.05), (2.2, -.05), (2.7, .05), (2.95, .05), (3.5, 0)), px=((0, 0), (1.4, .03), (3.0, .03), (3.7, 0)), py=((0, 0), (.5, -.03), (1.4, .0), (3.0, 0), (3.6, -.02), (4.4, 0)), Lheel=((0, 0), (1.0, 0), (1.45, 11), (3.0, 11), (3.45, 0)), Rheel=((0, 0), (1.0, 0), (1.45, 11), (3.0, 11), (3.45, 0)))

FACED = ("eyes", (.035, -.02, .035), (-.12, .92, -.42), (-1, -.10, .05), dict(hand="flat", pole=(.35, -1, .35)))
move("facepalm", length=3.4, Right=[(0, "idle"), (.36, "sh", (.50, -.28, .20), (.4, .9, 0), (-.8, .3, -.4), dict(hand="open")), (.66,) + FACED, (2.45,) + FACED, (3.3, "idle")],
     nod=((0, 0), (.36, -7), (.70, 13), (.9, 10), (2.4, 12), (3.0, -2), (3.4, 0)), look=lambda t: 9 * within(t, 1.0, 2.5, .3) * S(2 * PI * (t - 1.0) / .8), bend=((0, 0), (.36, -4), (.75, 8), (1.3, 7), (2.4, 9), (3.0, 0), (3.4, 0)), shrug=((0, 0), (.36, 8), (.9, -4), (1.4, 5), (2.2, -4), (3.4, 0)), py=((0, 0), (.75, -.035), (2.4, -.04), (3.4, 0)), pz=((0, 0), (.9, .05), (2.4, .05), (3.4, 0)), hiproll=((0, 0), (.9, 3), (2.4, 3), (3.4, 0)), px=((0, 0), (.75, -.03), (2.4, -.03), (3.4, 0)))

THUMB = lambda x, y: ("sh", (x, y, .02), (.80, .10, -.60), (-.55, .0, -.80), dict(hand="thumb", pole=(-.3, -1, .5)))
move("thumbs_up", length=2.4, Right=[(0, "idle"), (.32, "sh", (.20, -.66, .05), (.8, .1, -.5), (-.5, 0, -.8), dict(hand="fist", pole=(-.5, -1, .5)))] + [(a,) + THUMB(x, y) for a, x, y in ((.60, .56, -.16), (.74, .50, -.23), (1.05, .50, -.22), (1.2, .55, -.17), (1.36, .50, -.23), (1.65, .50, -.23))] + [(2.35, "idle")],
     bend=((0, 0), (.3, -3), (.65, 5), (1.65, 4), (2.4, 0)), nod=((0, 0), (.3, -3), (.75, 5), (1.0, 0), (1.3, 5), (1.6, 0), (2.4, 0)), cock=((0, 0), (.8, 6), (1.65, 5), (2.4, 0)), twist=((0, 0), (.3, -7), (.68, 9), (1.65, 8), (2.4, 0)), px=((0, 0), (.3, -.02), (.7, .035), (1.65, .03), (2.4, 0)), pz=((0, 0), (.7, .04), (1.65, .04), (2.4, 0)), hiproll=((0, 0), (.7, 2.5), (1.65, 2.5), (2.4, 0)), py=((0, 0), (.3, -.02), (.7, -.01), (2.4, 0)))

# --- sitting on the ground: down, a breathing loop, up again
ON = lambda dx=0, dy=0: ("knee", (.02 + dx, .055 + dy, -.01), (.86, -.42, -.18), (-.40, -.9, 0), dict(hand="soft", pole=(-.3, -.35, 1)))
SEAT = dict(px=-.70, py=-1.035, tilt=-14, bend=26, nod=-9)
PROP = ("world", (-1.02, .075, .42), (-.55, -.15, .75), (0, -1, 0), dict(hand="open", pole=(-.8, .2, .6)))
down = dict(px=((0, 0), (.25, .02), (.65, -.36), (1.25, -.70), (1.7, -.70)), py=((0, 0), (.2, -.03), (.65, -.55), (1.22, -1.035), (1.32, -1.02), (1.45, -1.035), (1.7, -1.035)), tilt=((0, 0), (.6, 22), (1.2, -10), (1.7, -14)), bend=((0, 0), (.6, 26), (1.2, 24), (1.7, 26)), nod=((0, 0), (.6, -14), (1.2, 4), (1.7, -9)), twist=((0, 0), (.8, -9), (1.2, -8), (1.6, 0)), knees=((0, 0), (.7, 16), (1.7, 9)), side=((0, 0), (.9, 7), (1.6, 0)))
move("sit_ground", sink=1, length=1.75, Right=[(0, "idle"), (.45, "world", (-.55, .85, .62), (-.2, -1, .3), (0, 0, -1), dict(hand="open", pole=(-.6, .1, .8))), (.85,) + PROP, (1.20,) + PROP, (1.70,) + ON()], Left=[(0, "idle"), (.45, "sh", (.62, -.45, .15), (.9, -.2, 0), (0, -1, -.2), dict(hand="soft")), (.72, "knee", (.06, .26, .02), (.86, -.3, -.1), (-.3, -.9, 0), dict(hand="soft", pole=(-.3, -.35, 1))), (1.05,) + ON(.0, .05), (1.35,) + ON(), (1.75,) + ON()], **down)
move("sit_ground_loop", sink=1, length=5.0, loop=True, Right=[(0,) + ON(), (5.0,) + ON()], Left=[(0,) + ON(), (5.0,) + ON()], px=-.70, py=-1.035, tilt=-14, knees=9, bend=lambda t: 26 + 1.3 * S(4 * PI * t / 5), nod=lambda t: -9 - 1.4 * S(4 * PI * t / 5 - .4), look=lambda t: 11 * S(2 * PI * t / 5), cock=lambda t: 3 * S(2 * PI * t / 5 + 1) - 3 * S(1), shrug=lambda t: 1.5 * S(4 * PI * t / 5))
rev = lambda keys, L: tuple((round(L - a, 4), v) for a, v in reversed(keys)); up = {k: rev(v, 1.75) for k, v in down.items()}
up["py"] = ((0, -1.035), (.15, -1.035), (.55, -.92), (1.05, -.42), (1.5, -.02), (1.75, 0)); up["px"] = ((0, -.70), (.15, -.70), (.55, -.48), (1.0, -.20), (1.5, 0), (1.75, 0)); up["tilt"] = ((0, -14), (.5, 18), (1.0, 20), (1.5, 0), (1.75, 0)); up["bend"] = ((0, 26), (.5, 28), (1.0, 24), (1.6, 0), (1.75, 0)); up["nod"] = ((0, -9), (.5, -16), (1.0, -12), (1.75, 0))
move("sit_ground_up", sink=1, length=1.75, Right=[(0,) + ON(), (.4,) + ON(.05, .09), (.75, "knee", (.0, .16, .02), (.92, -.12, -.1), (-.1, -1, 0), dict(hand="soft", pole=(-.4, -.2, 1))), (1.05, "knee", (.0, .20, .02), (.85, -.45, 0), (-.4, -.9, 0), dict(hand="soft", pole=(-.6, -.2, 1))), (1.72, "idle")], Left=[(0,) + ON(), (.4,) + ON(.05, .09), (.75, "knee", (.0, .16, .02), (.92, -.12, -.1), (-.1, -1, 0), dict(hand="soft", pole=(-.4, -.2, 1))), (1.05, "knee", (.0, .20, .02), (.85, -.45, 0), (-.4, -.9, 0), dict(hand="soft", pole=(-.6, -.2, 1))), (1.72, "idle")], **up)

# --- dances at 120 beats a minute, two bars each. Beat 1 is time 0.
B = 2 * PI / .5                       # one cycle a beat
hit = lambda t, k=1.0: (.5 + .5 * np.cos(B * t)) ** k     # 1 on the beat
bar = lambda t, ph=0.0: S(2 * PI * t / 2.0 + ph)          # one cycle in four beats
def steps(t, table):
    """Foot path from (start beat, end beat, from, to); returns position and lift."""
    pos, high = np.zeros(len(t)), np.zeros(len(t)); beats = (t / .5) % 8
    for a, b, x, y in table:
        u = np.clip((beats - a) / (b - a), 0, 1); on = (beats >= a) & (beats < b); pos = np.where(beats >= b, y, np.where(on, x + (y - x) * u * u * (3 - 2 * u), pos)); high = np.where(on, S(PI * u) ** 1.3, high)
    return pos, high
W = .34
RIGHT = [(.45, 1.0, 0, W), (2.45, 3.0, W, W - .16), (3.45, 4.0, W - .16, 0), (4.45, 5.0, 0, W), (6.45, 7.0, W, W - .16), (7.45, 8.0, W - .16, 0)]
RIGHT = [(.4, 1.0, 0, W), (3.4, 4.0, W, 0), (4.4, 5.0, 0, W), (7.4, 8.0, W, 0)]; LEFT = [(1.4, 2.0, 0, W * .8), (2.4, 3.0, W * .8, 0), (5.4, 6.0, 0, W * .8), (6.4, 7.0, W * .8, 0)]
def travel(t): b = (t / .5) % 4; return np.interp(b, [0, .3, 1.15, 2.0, 2.3, 3.15, 4.0], [0, 0, W * .62, W * .62, W * .62, 0, 0])
def soften(f, w=.09):
    def g(t): u = np.linspace(-w, w, 9); return np.mean([f((t + d) % 4.0) for d in u], axis=0)
    return g
def groove(side):
    def key(k, m):
        a = (k * .5) + .0; front = m; return (a, "sh", ((.42 if front else .02), (-.44 if front else -.66), (.02 if front else .34)), ((.62, .72, -.30) if front else (.45, -.45, .3)), ((-.3, .1, -1) if front else (0, -.3, -1)), dict(hand="snap", pole=(-.55, -1, .75)))
    return [key(k, (k % 2 == 0) == (side == 1)) for k in range(9)]
move("dance_two_step", sink=1, length=4.0, loop=True, pz=soften(travel), Rz=lambda t: steps(t, RIGHT)[0], Ry=lambda t: .07 * steps(t, RIGHT)[1], Lz=lambda t: steps(t, LEFT)[0], Ly=lambda t: .07 * steps(t, LEFT)[1], Rheel=lambda t: 16 * steps(t, RIGHT)[1], Lheel=lambda t: 16 * steps(t, LEFT)[1],
     py=lambda t: -.040 - .038 * hit(t - .03), hiproll=lambda t: 5 * bar(t, -.5), hipyaw=lambda t: 7 * bar(t, .3), side=lambda t: -6 * bar(t, -.2), twist=lambda t: -13 * S(2 * PI * t / 1.0 + .3), bend=lambda t: 5 + 3 * hit(t - .05), nod=lambda t: 5 * hit(t - .06) - 3, cock=lambda t: 5 * bar(t, .2), look=lambda t: 9 * S(2 * PI * t / 1.0 + .1), shrug=lambda t: 3 * hit(t - .02), knees=8, Right=groove(1), Left=groove(-1))

def high(side):
    out = []
    for k in range(9):
        top = (k % 2 == 0) == (side == 1); out.append((k * .5, "sh", (.14 if top else .26, .86 if top else .40, .10 if top else .34), (.05 if top else .15, 1, -.12), (.55, 0, -.8), dict(hand="open" if top else "soft", pole=(.15, -.35, 1))))
    return out
circle = lambda t, ph: S(2 * PI * t / 1.0 + ph)
move("dance_hands_up", sink=1, length=4.0, loop=True, py=lambda t: -.045 - .045 * hit(t - .02), pz=lambda t: .075 * circle(t, 0), px=lambda t: -.02 + .035 * circle(t, PI / 2), hiproll=lambda t: 7 * circle(t, 0), hipyaw=lambda t: 6 * circle(t, 1.2), tilt=lambda t: 4 * circle(t, PI / 2), side=lambda t: -10 * circle(t, -.15), twist=lambda t: 8 * bar(t), bend=lambda t: 2 + 4 * hit(t - .04), nod=lambda t: 7 * hit(t - .05) - 7, look=lambda t: 12 * bar(t, .4), cock=lambda t: 5 * circle(t, .3), shrug=lambda t: 11 + 3 * hit(t),
     knees=11, Lheel=lambda t: 11 * np.maximum(0, circle(t, .1)) ** 1.5, Rheel=lambda t: 11 * np.maximum(0, -circle(t, .1)) ** 1.5, Right=high(1), Left=high(-1))

# --- standing with attitude: weight on one leg, a hand on the hip, slow breath
HIP = ("sh", (.03, -.66, -.02), (.62, -.55, -.55), (-.25, -.05, -1), dict(hand="soft", pole=(-.45, .05, 1)))
LOOSE = ("sh", (.06, -.95, .10), (.12, -1, .02), (-.1, 0, -1), dict(hand="relax", pole=(-1, 0, .25)))
breath = lambda t, L=8.0: S(4 * PI * t / L)
move("stance", length=8.0, loop=True, Right=[(0,) + HIP, (8.0,) + HIP], Left=[(0,) + LOOSE, (8.0,) + LOOSE], pz=lambda t: .085 + .006 * S(2 * PI * t / 8), hiproll=lambda t: 8 + .6 * S(2 * PI * t / 8), side=lambda t: -8 - .7 * S(2 * PI * t / 8), hipyaw=-7, twist=9, bend=lambda t: -3 + .8 * breath(t),
     nod=lambda t: 2 + 1.2 * S(4 * PI * t / 8 + 1), cock=lambda t: 5 + 1.5 * S(2 * PI * t / 8), look=lambda t: -4 + 5 * S(2 * PI * t / 8 + .6), shrug=lambda t: .8 * breath(t), Lheel=16, Rheel=0, knees=2)
