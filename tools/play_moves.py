"""The motions of the games (client/play): sparring, rock-paper-scissors, fishing,
snowballs, showing a card. Channels and hand spots as in emote_moves.py.

python tools/make_emotes.py client/assets/avatars/<who>-avatar-mobile.glb <who> <folder>/<who>.bin play
godot --headless --path client -s ../tools/build_emotes.gd -- <folder> duets add
They are packed with the paired emotes, because games drive them by the same clock
(imported_model.gd together()). The moments when something lands are repeated in
client/play/moves.gd.
"""
import numpy as np
from emote_moves import S, PI, ramp, within, PUSH, MOVES as EMOTES
MOVES = {}

def curve(t, keys):
    if np.isscalar(keys): return np.full(len(t), float(keys))
    if callable(keys): return keys(t)
    from scipy.interpolate import PchipInterpolator
    x, v = zip(*keys); x = np.array(x, float)
    return PchipInterpolator(np.concatenate([[x[0] - 1], x, [x[-1] + 1]]), np.concatenate([[v[0]], v, [v[-1]]]))(np.clip(t, x[0] - 1, x[-1] + 1))

# --- the guard: left foot in front, knees soft, both gloves up. Everything in a bout
# starts and ends in it, so that any move can follow any other.
GUARD = dict(px=.0, py=-.085, pz=.0, hipyaw=-24, twist=-12, bend=9, nod=-6, look=30, tilt=2, shrug=7, knees=6,
             Lx=.17, Rx=-.21, Lz=.035, Rz=.045, Lyaw=-8, Ryaw=-38, Rheel=14)
LEAD = lambda x=.52, y=.05, z=-.16: ("sh", (x, y, z), (.42, .90, -.14), (.05, .05, -1), dict(hand="fist", pole=(-.10, -1, .30)))
REAR = lambda x=.32, y=.10, z=-.20: ("sh", (x, y, z), (.34, .93, -.12), (.05, .05, -1), dict(hand="fist", pole=(-.15, -1, .30)))
STRAIGHT = lambda x, y=1.52, z=.0: ("world", (x, y, z), (1, .02, 0), (0, -1, -.15), dict(hand="fist", touch="knuckle", pole=(-.2, -.75, .75)))

def guard(name, length, Right=None, Left=None, loop=False, **over):
    """A move on top of the guard: every channel given here is added to the stance."""
    e = {k: v for k, v in GUARD.items()}
    for k, v in over.items():
        if k in ("sink", "hop"): e[k] = v; continue
        base = GUARD.get(k, 0.0)
        e[k] = (lambda t, base=base, v=v: base + curve(t, v))
    R = Right or [(0,) + REAR(), (length,) + REAR()]; L = Left or [(0,) + LEAD(), (length,) + LEAD()]
    MOVES[name] = dict(length=length, loop=loop, sink=1, Right=R, Left=L, **e)

beat = lambda t, L, n=1: S(2 * PI * n * t / L)
guard("spar_guard", 1.6, loop=True, py=lambda t: .016 * beat(t, .8), pz=lambda t: .022 * beat(t, 1.6), bend=lambda t: 1.4 * beat(t - .08, .8), side=lambda t: 2.2 * beat(t, 1.6), twist=lambda t: 2.4 * beat(t, 1.6), Rheel=lambda t: 4 * beat(t, .8), Lheel=lambda t: 3 + 3 * beat(t + .2, .8),
      Right=[(0,) + REAR(), (.4,) + REAR(.33, .07), (.8,) + REAR(), (1.2,) + REAR(.31, .08), (1.6,) + REAR()], Left=[(0,) + LEAD(), (.4,) + LEAD(.55, .02), (.8,) + LEAD(.50, .06), (1.2,) + LEAD(.54, .02), (1.6,) + LEAD()])
hopy = lambda t: .05 * within(t, .06, .34, .10)
guard("spar_step", .44, px=((0, 0), (.20, .04), (.44, 0)), py=((0, 0), (.09, -.03), (.22, .015), (.44, 0)), Ly=lambda t: .055 * np.clip(S(PI * t / .26), 0, 1) * (t < .26), Ry=lambda t: .045 * np.clip(S(PI * (t - .15) / .27), 0, 1) * (t > .15) * (t < .42), Lx=((0, 0), (.13, .05), (.28, 0), (.44, 0)), bend=((0, 0), (.2, 3), (.44, 0)))
guard("spar_back", .44, px=((0, 0), (.20, -.05), (.44, 0)), py=((0, 0), (.09, -.03), (.22, .012), (.44, 0)), Ry=lambda t: .055 * np.clip(S(PI * t / .26), 0, 1) * (t < .26), Ly=lambda t: .045 * np.clip(S(PI * (t - .15) / .27), 0, 1) * (t > .15) * (t < .42), Rx=((0, 0), (.13, -.06), (.28, 0), (.44, 0)), bend=((0, 0), (.2, -4), (.44, 0)))

# Two quick ones. The front foot steps in, the shoulder goes behind the glove.
guard("spar_jab", .62, Left=[(0,) + LEAD(), (.12,) + LEAD(.40, -.08, -.12), (.26,) + STRAIGHT(1.05), (.31,) + STRAIGHT(1.06), (.48,) + LEAD(.56, -.02), (.62,) + LEAD()], Right=[(0,) + REAR(), (.26,) + REAR(.30, .02, -.22), (.62,) + REAR()],
      px=((0, 0), (.12, -.03), (.27, .17), (.33, .17), (.62, 0)), py=((0, 0), (.12, -.02), (.27, -.035), (.62, 0)), Lx=((0, 0), (.10, .02), (.25, .16), (.36, .16), (.60, 0)), Ly=lambda t: .045 * np.clip(S(PI * (t - .08) / .16), 0, 1) * (t > .08) * (t < .24) + .035 * np.clip(S(PI * (t - .38) / .20), 0, 1) * (t > .38) * (t < .58),
      twist=((0, 0), (.12, 10), (.27, -22), (.33, -21), (.62, 0)), hipyaw=((0, 0), (.12, 4), (.27, -12), (.62, 0)), look=((0, 0), (.12, -14), (.27, 32), (.62, 0)), bend=((0, 0), (.12, -3), (.27, 7), (.62, 0)), shrugL=((0, 0), (.27, 9), (.62, 0)), Rheel=((0, 0), (.27, 14), (.62, 0)))
guard("spar_cross", .72, Right=[(0,) + REAR(), (.15,) + REAR(.18, -.05, -.02), (.31,) + STRAIGHT(1.06, 1.50), (.37,) + STRAIGHT(1.07, 1.50), (.56,) + REAR(.46, -.02), (.72,) + REAR()], Left=[(0,) + LEAD(), (.31,) + LEAD(.32, .00, -.18), (.72,) + LEAD()],
      px=((0, 0), (.15, -.04), (.32, .19), (.39, .19), (.72, 0)), py=((0, 0), (.15, -.03), (.32, -.045), (.72, 0)), Lx=((0, 0), (.12, .02), (.29, .13), (.44, .13), (.70, 0)), Ly=lambda t: .04 * np.clip(S(PI * (t - .10) / .17), 0, 1) * (t > .10) * (t < .27) + .03 * np.clip(S(PI * (t - .46) / .22), 0, 1) * (t > .46) * (t < .68),
      twist=((0, 0), (.15, -14), (.32, 42), (.39, 42), (.72, 0)), hipyaw=((0, 0), (.15, -6), (.32, 34), (.39, 33), (.72, 0)), look=((0, 0), (.15, 18), (.32, -66), (.39, -65), (.72, 0)), bend=((0, 0), (.15, -3), (.32, 7), (.72, 0)), shrugR=((0, 0), (.32, 9), (.72, 0)), Rheel=((0, 0), (.32, 32), (.4, 30), (.72, 0)), Ryaw=((0, 0), (.32, 34), (.42, 30), (.72, 0)))
# The heavy one: seen from afar. The whole body winds up, waits, and comes round.
WOUND = ("sh", (-.34, -.02, .40), (-.25, .90, .20), (.55, .1, -.8), dict(hand="fist", pole=(-.75, -.55, .8)))
SWING = lambda x, z, y=1.52: ("world", (x, y, z), (.86, .02, -.50), (.30, -.80, -.45), dict(hand="fist", touch="knuckle", pole=(-.35, .10, 1)))
guard("spar_heavy", 1.25, Right=[(0,) + REAR(), (.30,) + WOUND, (.50, "sh", (-.40, .02, .42), (-.30, .88, .20), (.55, .1, -.8), dict(hand="fist", pole=(-.75, -.45, .8))), (.60, "sh", (.10, .06, .62), (.55, .45, .10), (.2, -.6, -.7), dict(hand="fist", pole=(-.7, -.2, 1))), (.69,) + SWING(1.07, .03), (.74,) + SWING(1.06, -.05), (.88, "world", (.80, 1.38, -.34), (.55, -.05, -.84), (-.2, -.75, -.6), dict(hand="fist", pole=(-.1, .10, 1))), (1.08,) + REAR(.44, -.08, -.10), (1.25,) + REAR()],
      Left=[(0,) + LEAD(), (.35,) + LEAD(.62, .02, -.10), (.69,) + LEAD(.26, -.04, -.10), (.90,) + LEAD(.34, -.10), (1.25,) + LEAD()],
      px=((0, 0), (.32, -.13), (.50, -.15), (.70, .21), (.82, .20), (1.25, 0)), py=((0, 0), (.32, -.05), (.50, -.075), (.70, -.05), (.85, -.07), (1.25, 0)), Lx=((0, 0), (.48, .0), (.66, .17), (.92, .17), (1.20, 0)), Ly=lambda t: .07 * np.clip(S(PI * (t - .46) / .20), 0, 1) * (t > .46) * (t < .66) + .035 * np.clip(S(PI * (t - .95) / .25), 0, 1) * (t > .95) * (t < 1.20),
      twist=((0, 0), (.32, -30), (.50, -34), (.70, 46), (.84, 56), (1.25, 0)), hipyaw=((0, 0), (.32, -16), (.50, -18), (.70, 36), (.84, 40), (1.25, 0)), look=((0, 0), (.32, 32), (.50, 34), (.70, -66), (.84, -74), (1.25, 0)), side=((0, 0), (.4, 7), (.70, -7), (.9, -5), (1.25, 0)), bend=((0, 0), (.4, -6), (.70, 10), (.86, 14), (1.25, 0)), shrugR=((0, 0), (.4, 6), (.7, 8), (1.25, 0)), Rheel=((0, 0), (.45, -10), (.70, 36), (.9, 30), (1.25, 0)), Ryaw=((0, 0), (.70, 36), (.9, 30), (1.25, 0)), Lheel=((0, 0), (.4, 16), (.6, 0), (1.25, 0)))

# Guard closed: both forearms in front of the face, and the shake when something lands on them.
SHUT = lambda x=.32, y=.24, z=-.25: ("sh", (x, y, z), (.02, 1, -.10), (.10, .0, -1), dict(hand="fist", pole=(.15, -1, .10)))
CLOSED = dict(bend=9, nod=9, py=-.045, shrug=8)
guard("spar_block", 1.2, loop=True, bend=lambda t: 9 + 1.0 * beat(t, 1.2), nod=9, py=lambda t: -.045 + .006 * beat(t, 1.2), shrug=8, Right=[(0,) + SHUT(), (1.2,) + SHUT()], Left=[(0,) + SHUT(.36, .22), (1.2,) + SHUT(.36, .22)])
guard("spar_blocked", .48, bend=((0, 9), (.07, -4), (.22, 6), (.48, 9)), nod=((0, 9), (.08, 14), (.48, 9)), py=((0, -.045), (.08, -.075), (.48, -.045)), px=((0, 0), (.09, -.085), (.26, -.05), (.48, 0)), shrug=8, Rheel=((0, 0), (.09, -12), (.48, 0)),
      Right=[(0,) + SHUT(), (.07,) + SHUT(.22, .20), (.22,) + SHUT(.34, .25), (.48,) + SHUT()], Left=[(0,) + SHUT(.36, .22), (.07,) + SHUT(.25, .18), (.22,) + SHUT(.38, .23), (.48,) + SHUT(.36, .22)])
for name, k in (("spar_dodge_l", -1), ("spar_dodge_r", 1)):
    guard(name, .66, pz=((0, 0), (.16, .17 * k), (.36, .18 * k), (.66, 0)), py=((0, 0), (.16, -.13), (.36, -.13), (.66, 0)), side=((0, 0), (.15, 24 * k), (.36, 25 * k), (.66, 0)), bend=((0, 0), (.16, 10), (.36, 9), (.66, 0)), cock=((0, 0), (.18, -12 * k), (.38, -10 * k), (.66, 0)), twist=((0, 0), (.16, 13 * k), (.36, 13 * k), (.66, 0)), look=((0, 0), (.16, -13 * k), (.66, 0)),
          **({"Lz": ((0, 0), (.13, -.13), (.42, -.13), (.62, 0)), "Ly": (lambda t: .045 * np.clip(S(PI * t / .14), 0, 1) * (t < .14) + .035 * np.clip(S(PI * (t - .44) / .18), 0, 1) * (t > .44) * (t < .62))} if k < 0 else {"Rz": ((0, 0), (.13, .14), (.42, .14), (.62, 0)), "Ry": (lambda t: .045 * np.clip(S(PI * t / .14), 0, 1) * (t < .14) + .035 * np.clip(S(PI * (t - .44) / .18), 0, 1) * (t > .44) * (t < .62))}))
# Taking one: a light one turns the shoulder, a heavy one costs two steps back.
guard("spar_hit", .52, bend=((0, 0), (.07, -17), (.18, -12), (.52, 0)), nod=((0, 0), (.08, -9), (.24, 6), (.52, 0)), twist=((0, 0), (.08, -17), (.52, 0)), look=((0, 0), (.08, 16), (.52, 0)), px=((0, 0), (.10, -.09), (.26, -.07), (.52, 0)), py=((0, 0), (.10, -.03), (.52, 0)), shrug=((0, 0), (.08, 8), (.52, 0)),
      Right=[(0,) + REAR(), (.09,) + REAR(.42, -.22, .06), (.52,) + REAR()], Left=[(0,) + LEAD(), (.09,) + LEAD(.52, -.30, .10), (.52,) + LEAD()])
FLUNG = lambda x, y, z: ("sh", (x, y, z), (.70, .25, .62), (.1, -.6, -.8), dict(hand="soft", pole=(-.4, -1, .5)))
guard("spar_reel", 1.05, bend=((0, 0), (.09, -21), (.30, -10), (.55, 13), (1.05, 0)), nod=((0, 0), (.09, -15), (.30, 6), (.6, 8), (1.05, 0)), side=((0, 0), (.12, -9), (.4, 6), (1.05, 0)), twist=((0, 0), (.1, -20), (.5, 6), (1.05, 0)), look=((0, 0), (.1, 14), (.5, -6), (1.05, 0)), px=((0, 0), (.12, -.13), (.40, -.10), (.70, -.03), (1.05, 0)), py=((0, 0), (.12, -.02), (.34, -.09), (1.05, 0)),
      Rx=((0, 0), (.20, -.20), (.62, -.20), (.90, 0)), Ry=lambda t: .06 * np.clip(S(PI * (t - .03) / .18), 0, 1) * (t > .03) * (t < .21) + .04 * np.clip(S(PI * (t - .64) / .24), 0, 1) * (t > .64) * (t < .88), Lx=((0, 0), (.24, 0), (.42, -.12), (.74, -.12), (.98, 0)), Ly=lambda t: .05 * np.clip(S(PI * (t - .24) / .18), 0, 1) * (t > .24) * (t < .42) + .04 * np.clip(S(PI * (t - .76) / .22), 0, 1) * (t > .76) * (t < .98), Rheel=((0, 0), (.2, 8), (1.05, 0)),
      Right=[(0,) + REAR(), (.13,) + FLUNG(.58, -.10, .40), (.36,) + FLUNG(.50, -.36, .30), (.80,) + REAR(.40, -.12, -.08), (1.05,) + REAR()], Left=[(0,) + LEAD(), (.13,) + FLUNG(.62, .00, .38), (.36,) + FLUNG(.54, -.32, .30), (.80,) + LEAD(.52, -.12, -.08), (1.05,) + LEAD()])

# Down on the mat, laughing about it, and up again.
BEHIND = lambda z=.40: ("world", (-1.06, .075, z), (-.62, -.10, .70), (0, -1, 0), dict(hand="open", pole=(-.8, .2, .7)))
ha = lambda t, a=0.0, b=9.0: within(t, a, b, .3) * S(2 * PI * 3.75 * t)
MOVES["spar_down"] = dict(length=1.35, sink=1, px=((0, 0), (.22, -.24), (.55, -.62), (.75, -.70), (1.35, -.70)), py=((0, -.085), (.20, -.20), (.56, -.95), (.66, -1.045), (.78, -1.0), (.92, -1.035), (1.35, -1.035)), tilt=((0, 0), (.25, 8), (.60, -26), (.75, -30), (1.0, -19), (1.35, -20)), bend=((0, 4), (.10, -14), (.35, 18), (.62, 34), (.80, 16), (1.35, 20)), nod=((0, 0), (.10, -12), (.40, 14), (.64, 26), (.85, -6), (1.35, -4)),
      hipyaw=((0, -24), (.5, 0)), twist=((0, -12), (.5, 0)), look=((0, 30), (.5, 0)), Lx=((0, .17), (.30, .17), (.55, .06), (1.35, .04)), Rx=((0, -.21), (.12, -.21), (.32, .02), (.55, .0), (1.35, 0)), Ly=lambda t: .10 * np.clip(S(PI * (t - .32) / .42), 0, 1) * (t > .32) * (t < .74), Ry=lambda t: .06 * np.clip(S(PI * (t - .10) / .20), 0, 1) * (t > .10) * (t < .30) + .12 * np.clip(S(PI * (t - .36) / .42), 0, 1) * (t > .36) * (t < .78), Lyaw=((0, -8), (.5, 4), (1.35, 4)), Ryaw=((0, -38), (.35, -6), (1.35, -6)), Rheel=((0, 14), (.4, 0)), knees=((0, 6), (.6, 14), (1.35, 12)),
      Right=[(0,) + REAR(), (.12,) + FLUNG(.55, .02, .35), (.40, "sh", (-.10, -.55, .55), (-.4, -.75, .5), (.1, -.5, -.8), dict(hand="open", pole=(-.8, 0, .8))), (.60,) + BEHIND(), (1.35,) + BEHIND()], Left=[(0,) + LEAD(), (.12,) + FLUNG(.60, .04, .35), (.40, "sh", (-.10, -.55, .55), (-.4, -.75, .5), (.1, -.5, -.8), dict(hand="open", pole=(-.8, 0, .8))), (.60,) + BEHIND(), (1.35,) + BEHIND()])
SEATED = dict(px=-.70, py=-1.035, Lx=.04, Rx=0, Lyaw=4, Ryaw=-6, knees=12)
MOVES["spar_floor"] = dict(length=3.2, loop=True, sink=1, **SEATED, tilt=lambda t: -20 + .6 * S(2 * PI * t * 3.75), bend=lambda t: 20 + 5 * S(2 * PI * t / 3.2) + 1.6 * S(2 * PI * t * 3.75), nod=lambda t: -4 - 12 * S(2 * PI * t / 3.2 - .5) + 2.0 * S(2 * PI * t * 3.75 - .5), look=lambda t: 9 * S(2 * PI * t / 3.2 + 1), cock=lambda t: 7 * S(2 * PI * t / 3.2), shrug=lambda t: 10 + 3 * S(2 * PI * t * 3.75),
      Right=[(0,) + BEHIND(), (3.2,) + BEHIND()], Left=[(0,) + BEHIND(), (3.2,) + BEHIND()])
MOVES["spar_up"] = {**EMOTES["sit_ground_up"], "tilt": ((0, -20), *EMOTES["sit_ground_up"]["tilt"][1:]), "Right": [(0,) + BEHIND(), (.60,) + BEHIND(), *EMOTES["sit_ground_up"]["Right"][2:]], "Left": [(0,) + BEHIND(), (.38,) + BEHIND(), (.74,) + PUSH, (1.12,) + PUSH, *EMOTES["sit_ground_up"]["Left"][4:]], "Lx": ((0, .04), (1.0, .02), (1.75, 0)), "Lyaw": ((0, 4), (1.75, 0)), "Ryaw": ((0, -6), (1.75, 0))}

# Before and after: a bow with the arms at the sides, hands on the knees to catch a breath.
SIDE = lambda y=-.93: ("sh", (.05, y, .07), (.10, -1, 0), (-.1, 0, -1), dict(hand="flat", pole=(-1, 0, .3)))
MOVES["spar_bow"] = dict(length=2.0, sink=1, tilt=((0, 0), (.55, 22), (.95, 23), (1.6, 0), (2, 0)), bend=((0, 0), (.6, 15), (.95, 15), (1.65, 0), (2, 0)), nod=((0, 0), (.6, 9), (.95, 9), (1.7, -2), (2, 0)), px=((0, 0), (.55, -.14), (.95, -.145), (1.6, 0), (2, 0)), py=((0, 0), (.6, -.02), (1, -.02), (2, 0)),
      Right=[(0, "idle"), (.35,) + SIDE(), (1.45,) + SIDE(), (1.95, "idle")], Left=[(0, "idle"), (.35,) + SIDE(), (1.45,) + SIDE(), (1.95, "idle")])
KNEE = ("knee", (.045, .105, .0), (.62, -.76, -.10), (-.70, -.60, .05), dict(hand="soft", pole=(-.45, .15, 1)))
puff = lambda t, L=2.4: S(2 * PI * t * 3 / L)
MOVES["spar_puff"] = dict(length=2.4, loop=True, sink=1, Right=[(0,) + KNEE, (2.4,) + KNEE], Left=[(0,) + KNEE, (2.4,) + KNEE], px=-.20, py=lambda t: -.115 + .006 * puff(t), tilt=lambda t: 27 + 1.2 * puff(t), bend=lambda t: 27 - 3.5 * puff(t), nod=lambda t: -24 + 5 * puff(t - .1) + 4 * S(2 * PI * t / 2.4), look=lambda t: 6 * S(2 * PI * t / 2.4), shrug=lambda t: 6 + 4 * puff(t), knees=9)

# --- rock, paper, scissors: three shakes of the fist, then the hand is open for all to see
FISTED = lambda y: ("sh", (.50, y, -.10), (.93, .30, -.10), (.0, -.05, -1), dict(hand="fist", pole=(-.35, -1, .35)))
SHOWN = {"rock": dict(hand="fist"), "paper": dict(hand="flat"), "scissors": dict(hand="peace")}
for sign, shape in SHOWN.items():
    out = ("sh", (.74, -.28, -.08), (.99, .08, -.05), (0, -1, -.12) if sign != "scissors" else (0, -.95, -.35), dict(pole=(-.35, -1, .45), **shape))
    MOVES["rps_" + sign] = dict(length=2.9, sink=1, Right=[(0, "idle"), (.26,) + FISTED(-.30), (.45,) + FISTED(-.60), (.66,) + FISTED(-.26), (.90,) + FISTED(-.60), (1.11,) + FISTED(-.24), (1.36,) + out, (2.35,) + out, (2.85, "idle")],
        Left=[(0, "idle"), (.30, "chest", (.34, -.66, .10), (.62, .12, -.75), (-.1, .98, 0), dict(hand="cup", pole=(-.4, -1, .7))), (1.12, "chest", (.34, -.66, .10), (.62, .12, -.75), (-.1, .98, 0), dict(hand="cup", pole=(-.4, -1, .7))), (1.7, "idle")],
        bend=((0, 0), (.26, -1), (.45, 5), (.66, 1), (.90, 5), (1.11, 0), (1.36, 9), (2.3, 7), (2.9, 0)), nod=((0, 0), (.45, 4), (.66, 0), (.90, 4), (1.11, -1), (1.4, 7), (1.9, 0), (2.9, 0)), py=((0, 0), (.45, -.03), (.66, -.01), (.90, -.03), (1.11, 0), (1.36, -.05), (2.3, -.03), (2.9, 0)), twist=((0, 0), (1.1, -4), (1.36, 9), (2.3, 8), (2.9, 0)), px=((0, 0), (1.1, -.01), (1.36, .05), (2.3, .04), (2.9, 0)))

# --- fishing. The rod lies in the right hand and points where the thumb does.
def rod(t, x, y, z, up, turn=0.0, hand="grip"):
    """Right hand at a place, the rod raised by `up` degrees and turned to the left by `turn`."""
    a, b = np.radians(up), np.radians(turn); r = np.array([np.cos(a) * np.cos(b), np.sin(a), -np.cos(a) * np.sin(b)]); n = np.cross([0, 1, 0], r); n = -n / max(np.linalg.norm(n), 1e-6)
    n = n if n[2] < 0 else -n; f = np.cross(n, r); return (t, "chest", (x, y, z), tuple(f), tuple(n), dict(hand=hand, pole=(-.55, -1, .45)))
FORE = lambda t, x=.62, y=-.52, z=-.12: (t, "chest", (x, y, z), (.45, .10, -.88), (.30, .92, .25), dict(hand="cup", pole=(-.35, -1, .55)))
STAND = dict(Lx=.10, Rx=-.08, Lyaw=8, Ryaw=-16)
sway = lambda t, L, a=0.0: S(2 * PI * t / L + a)
MOVES["fish_wait"] = dict(length=6.0, loop=True, sink=1, **STAND, Right=[rod(0, .38, -.72, .24, 32), rod(3.0, .39, -.70, .24, 34), rod(6.0, .38, -.72, .24, 32)], Left=[FORE(0), FORE(3.0, .62, -.50), FORE(6.0)], py=-.03, pz=lambda t: .03 * sway(t, 6), hiproll=lambda t: 2 * sway(t, 6), bend=lambda t: 3 + .9 * sway(t, 3), look=lambda t: 9 * sway(t, 6, .6), nod=lambda t: 3 + 2 * sway(t, 3, 1), cock=lambda t: 3 * sway(t, 6, 2))
MOVES["fish_cast"] = dict(length=1.7, sink=1, **STAND, Right=[rod(0, .38, -.72, .24, 32), rod(.45, .18, -.10, .34, 118), rod(.62, .12, -.02, .34, 140), rod(.82, .62, -.18, .20, 40), rod(.95, .74, -.36, .20, 8), rod(1.25, .62, -.55, .22, 18), rod(1.7, .38, -.72, .24, 32)], Left=[FORE(0), FORE(.45, .42, .02, .02), FORE(.62, .36, .08, .02), FORE(.95, .80, -.34, -.10), FORE(1.7)],
      py=((0, -.03), (.55, -.06), (.9, -.04), (1.7, -.03)), px=((0, 0), (.6, -.09), (.95, .10), (1.3, .04), (1.7, 0)), twist=((0, 0), (.6, -20), (.95, 13), (1.7, 0)), bend=((0, 3), (.6, -7), (.95, 13), (1.7, 3)), look=((0, 0), (.6, 14), (.95, -9), (1.7, 0)), nod=((0, 3), (.6, -6), (1.1, -4), (1.7, 3)), Rheel=((0, 0), (.6, 0), (.95, 18), (1.7, 0)), Lheel=((0, 0), (.6, 12), (.9, 0), (1.7, 0)))
def crank(t, x=.47, y=-.60, r=.055): return [(k * .125, "chest", (x + r * np.cos(PI / 4 * k), y + r * np.sin(PI / 4 * k), .02), (.10, -.25, -.95), (-.15, -.95, .20), dict(hand="fist", pole=(-.45, -.8, .8))) for k in range(9)]
MOVES["fish_reel"] = dict(length=1.0, loop=True, sink=1, **STAND, Right=[rod(0, .36, -.60, .24, 48), rod(.5, .35, -.58, .24, 52), rod(1.0, .36, -.60, .24, 48)], Left=crank(0), px=-.05, py=lambda t: -.055 + .008 * sway(t, 1), bend=lambda t: -3 + 1.6 * sway(t, 1), nod=6, twist=lambda t: 3 * sway(t, 1), pz=lambda t: .012 * sway(t, 1, 1))
MOVES["fish_fight"] = dict(length=1.6, loop=True, sink=1, **STAND, Right=[rod(0, .32, -.52, .22, 62), rod(.8, .30, -.44, .22, 74), rod(1.6, .32, -.52, .22, 62)], Left=[FORE(0, .52, -.34), FORE(.8, .46, -.24), FORE(1.6, .52, -.34)], px=lambda t: -.11 - .02 * sway(t, 1.6), py=lambda t: -.10 + .012 * sway(t, .8), bend=lambda t: -9 - 3 * sway(t, 1.6), nod=lambda t: 10 + 2 * sway(t, 1.6), twist=lambda t: 6 * sway(t, 1.6, 1), side=lambda t: 5 * sway(t, 1.6), pz=lambda t: .03 * sway(t, 1.6), Rheel=0, Lheel=4)
HELD = lambda t, y=-.20, x=.62: (t, "chest", (x, y, -.02), (.55, .10, -.83), (-.05, 1, .05), dict(hand="cup", pole=(-.35, -1, .55)))
MOVES["fish_show"] = dict(length=3.4, sink=1, Right=[(0, "idle"), HELD(.45, -.62, .50), HELD(.95), HELD(1.3, -.17), HELD(2.5, -.19), (3.3, "idle")], Left=[(0, "idle"), HELD(.45, -.62, .50), HELD(.95), HELD(1.3, -.17), HELD(2.5, -.19), (3.3, "idle")],
      bend=((0, 0), (.45, 8), (1.0, -5), (2.5, -4), (3.4, 0)), nod=((0, 0), (.45, 12), (1.0, 2), (1.6, 6), (2.5, -3), (3.4, 0)), cock=((0, 0), (1.2, 7), (2.5, 6), (3.4, 0)), py=((0, 0), (.45, -.05), (1.0, 0), (2.4, 0), (3.4, 0)), pz=((0, 0), (1.2, .04), (2.5, .04), (3.4, 0)), hiproll=((0, 0), (1.2, 4), (2.5, 4), (3.4, 0)), shrug=((0, 0), (1.0, 6), (2.5, 4), (3.4, 0)))

# --- snowballs: gathering with both hands, throwing over the shoulder, ducking, being hit
GROUND = lambda t, x=.52, z=.12: (t, "world", (x, .11, z), (.70, -.55, -.35), (-.25, -.25, -.94), dict(hand="cup", pole=(-.4, .3, .9)))
PRESS = lambda t, y=-.42, g=.0: (t, "chest", (.52, y, .035 + g), (.72, .45, -.10), (0, .10, -1), dict(hand="cup", pole=(-.35, -1, .7)))
MOVES["snow_scoop"] = dict(length=1.45, sink=1, Right=[(0, "idle"), GROUND(.42), GROUND(.58, .46, .06), PRESS(.95), PRESS(1.08, -.40, .05), PRESS(1.20), (1.42, "sh", (.34, -.60, .10), (.7, .5, -.1), (0, .3, -1), dict(hand="cup"))], Left=[(0, "idle"), GROUND(.42), GROUND(.58, .46, .06), PRESS(.95), PRESS(1.08, -.40, .05), PRESS(1.20), (1.42, "idle")],
      px=((0, 0), (.45, -.20), (.60, -.20), (1.0, 0), (1.45, 0)), py=((0, 0), (.45, -.50), (.60, -.50), (1.0, -.04), (1.45, 0)), tilt=((0, 0), (.45, 30), (.6, 30), (1.0, 3), (1.45, 0)), bend=((0, 0), (.45, 36), (.6, 36), (1.0, 6), (1.45, 0)), nod=((0, 0), (.45, -18), (.6, -16), (1.05, 10), (1.45, 0)), Rheel=((0, 0), (.45, 26), (.62, 26), (1.0, 0)), Lheel=((0, 0), (.45, 18), (.62, 18), (1.0, 0)), knees=((0, 0), (.45, 14), (1.0, 0)))
MOVES["snow_throw"] = dict(length=1.05, sink=1, Right=[(0, "sh", (.34, -.60, .10), (.7, .5, -.1), (0, .3, -1), dict(hand="cup")), (.28, "sh", (-.30, .22, .45), (-.55, .82, .1), (.45, .55, -.7), dict(hand="cup", pole=(-.6, -.6, 1))), (.40, "sh", (-.18, .42, .36), (-.35, .92, 0), (.75, .4, -.4), dict(hand="cup", pole=(-.3, -.5, 1))), (.52, "sh", (.62, .40, .05), (.80, .55, -.1), (.55, -.80, -.1), dict(hand="open", pole=(-.1, -.7, 1))), (.70, "sh", (.62, -.42, -.20), (.60, -.75, -.25), (-.5, -.5, -.6), dict(hand="soft", pole=(-.2, -.8, 1))), (1.02, "idle")],
      Left=[(0, "idle"), (.28, "sh", (.72, .06, .10), (.95, .2, 0), (0, -1, -.2), dict(hand="open", pole=(-.2, -1, .6))), (.52, "sh", (.20, -.48, .25), (.5, .5, 0), (0, -.2, -1), dict(hand="soft")), (1.02, "idle")],
      twist=((0, 0), (.30, -30), (.42, -20), (.56, 30), (.72, 34), (1.05, 0)), hipyaw=((0, 0), (.30, -14), (.54, 14), (1.05, 0)), look=((0, 0), (.30, 34), (.56, -34), (.72, -34), (1.05, 0)), bend=((0, 0), (.30, -10), (.54, 14), (.72, 20), (1.05, 0)), side=((0, 0), (.32, 8), (.54, -8), (1.05, 0)), px=((0, 0), (.30, -.10), (.54, .12), (.74, .12), (1.05, 0)), py=((0, 0), (.30, -.05), (.54, -.02), (.74, -.04), (1.05, 0)), Lx=((0, 0), (.30, 0), (.46, .14), (.80, .14), (1.02, 0)), Ly=lambda t: .06 * np.clip(S(PI * (t - .26) / .20), 0, 1) * (t > .26) * (t < .46) + .03 * np.clip(S(PI * (t - .82) / .20), 0, 1) * (t > .82) * (t < 1.02), Rheel=((0, 0), (.3, 0), (.54, 30), (.8, 24), (1.05, 0)))
HIDE = lambda t, y=.06: (t, "sh", (.30, y, -.22), (-.10, .92, -.36), (.80, .1, -.4), dict(hand="open", pole=(.2, -1, .6)))
MOVES["snow_duck"] = dict(length=1.6, loop=True, sink=1, Right=[HIDE(0), HIDE(1.6)], Left=[HIDE(0), HIDE(1.6)], px=-.17, py=lambda t: -.46 + .008 * sway(t, .8), tilt=22, bend=lambda t: 34 + 1.5 * sway(t, .8), nod=lambda t: 4 + 2 * sway(t, 1.6), look=lambda t: 8 * sway(t, 1.6), shrug=10, Rheel=24, Lheel=12, knees=12)
MOVES["snow_splat"] = dict(length=1.1, sink=1, Right=[(0, "idle"), (.12,) + FLUNG(.40, -.05, .40), HIDE(.40, .02), HIDE(.62, .05), (1.08, "idle")], Left=[(0, "idle"), (.12,) + FLUNG(.40, -.15, .45), HIDE(.42, -.03), HIDE(.62, .0), (1.08, "idle")],
      bend=((0, 0), (.09, -15), (.40, 13), (.65, 10), (1.1, 0)), nod=((0, 0), (.09, -11), (.40, 13), (1.1, 0)), twist=((0, 0), (.09, -17), (.45, 7), (1.1, 0)), px=((0, 0), (.12, -.08), (.45, -.03), (1.1, 0)), py=((0, 0), (.14, -.03), (.42, -.07), (1.1, 0)), shrug=((0, 0), (.1, 10), (.5, 12), (1.1, 0)), cock=((0, 0), (.1, 6), (.45, -5), (1.1, 0)), Lheel=((0, 0), (.12, 0), (.5, 0), (1.1, 0)))

# --- a card held up by somebody who judges
CARD = lambda y: ("sh", (.52, y, .02), (.12, .97, -.10), (.99, -.10, 0), dict(hand="grip", pole=(-.3, -1, .4)))
MOVES["card_up"] = dict(length=2.8, sink=1, Right=[(0, "idle"), (.35, "sh", (.42, -.40, .05), (.6, .7, -.1), (.6, -.4, -.3), dict(hand="grip")), (.62,) + CARD(.34), (.78,) + CARD(.28), (2.2,) + CARD(.29), (2.75, "idle")], bend=((0, 0), (.35, 3), (.7, -3), (2.2, -2), (2.8, 0)), nod=((0, 0), (.7, -4), (1.2, 3), (2.2, 0), (2.8, 0)), cock=((0, 0), (.8, 5), (2.2, 5), (2.8, 0)), pz=((0, 0), (.8, .04), (2.2, .04), (2.8, 0)), shrugR=((0, 0), (.7, 8), (2.2, 8), (2.8, 0)), hiproll=((0, 0), (.8, 3), (2.2, 3), (2.8, 0)))
# --- crouched at the line of a race
MOVES["race_ready"] = dict(length=2.0, loop=True, sink=1, Lx=.24, Rx=-.30, Ryaw=-10, Rheel=34, px=.07, py=lambda t: -.17 + .008 * sway(t, 1), tilt=13, bend=lambda t: 23 + 1.2 * sway(t, 1), nod=-26, twist=11, hipyaw=6, look=-12, Right=[(0, "sh", (.52, -.48, .02), (.75, .60, -.1), (0, .1, -1), dict(hand="fist", pole=(-.7, -.9, .4))), (2.0, "sh", (.52, -.48, .02), (.75, .60, -.1), (0, .1, -1), dict(hand="fist", pole=(-.7, -.9, .4)))], Left=[(0, "sh", (-.34, -.62, .16), (.30, -.80, 0), (0, .2, -1), dict(hand="fist", pole=(-1, .3, .3))), (2.0, "sh", (-.34, -.62, .16), (.30, -.80, 0), (0, .2, -1), dict(hand="fist", pole=(-1, .3, .3)))])

for name in ("spar_guard", "spar_block", "spar_floor", "spar_up", "spar_bow", "spar_puff", "fish_wait", "fish_fight", "fish_show", "snow_duck", "card_up", "race_ready"): MOVES[name]["coarse"] = True   # slow ones need fewer keys

# The small movements of living people on top (natural_life.py), less where a blow has to land.
for name, e in MOVES.items(): e.setdefault("life", {"spar_guard": .35, "spar_block": .3, "spar_floor": .6, "spar_puff": .7}.get(name, .9 if e.get("loop") else 0 if name.startswith("spar") else .4))
