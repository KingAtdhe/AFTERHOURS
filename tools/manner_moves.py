"""How people stand, talk and listen: loops on the same planted shoes as the idle, so
that one can fade into another without a step (see emote_moves.py for the channels).

python tools/natural_moves.py <folder>       (packs these together with the recorded ones)
godot --headless --path client -s ../tools/build_emotes.gd -- <folder> manners
Hands stay clear of the body: the whole people (actor/whole.gd) have many figures.
"""
import numpy as np
from emote_moves import S, PI, ramp
MOVES = {}
def move(name, **e): MOVES[name] = {**e, "loop": True}
def round_(L, *keys):
    """A channel through these keys that ends as it began."""
    return tuple((*((a, v) for a, v in keys), (L, keys[0][1])))
def wave(L, *parts):
    """Slow drift: (size, whole cycles, phase) ..."""
    return lambda t: sum(a * (S(2 * PI * n * t / L + p) - S(p)) for a, n, p in parts)

# The slow waves below are the plan; what makes it live comes from people (natural_life.py).
# --- standing: the weight on one leg, the other knee soft; then over to the other side
L = 13.0
over = lambda t: ramp(t, 5.4, 6.7) - ramp(t, 11.6, 12.9)              # 0 on the right leg, 1 on the left
move("idle_b", length=L, life=.75, pz=lambda t: .075 - .145 * over(t), py=lambda t: -.004 - .010 * np.sin(PI * over(t)), hiproll=lambda t: 5.5 - 10.5 * over(t), side=lambda t: -5.5 + 10.5 * over(t - .08), hipyaw=lambda t: -4 + 8 * over(t), twist=lambda t: 5 - 9 * over(t - .1),
     bend=-1.5, cock=lambda t: 3 - 6 * over(t - .15), nod=2, Lheel=lambda t: 9 * (1 - over(t)), Rheel=lambda t: 8 * over(t), knees=2)

# --- standing: hands together low in front, then one goes to the hip for a while
L = 14.0
TOP = ("chest", (.38, -.80, .055), (.12, -.45, -.88), (-1, -.10, .0), dict(hand="cup", pole=(-.55, -.25, 1)))
UNDER = ("chest", (.31, -.83, .055), (.12, -.45, -.88), (-1, -.05, .0), dict(hand="cup", pole=(-.55, -.25, 1)))
LOW = ("sh", (.12, -.96, .05), (.15, -1, .0), (-.1, 0, -1), dict(hand="relax", pole=(-1, 0, .25)))
move("idle_c", length=L, life=.7, **{"from": "talk"}, Right=[(0,) + TOP, (7.6,) + TOP, (8.6,) + LOW, (12.4,) + LOW, (13.4,) + TOP, (L,) + TOP], Left=[(0,) + UNDER, (7.4,) + UNDER, (8.5,) + LOW, (12.2,) + LOW, (13.3,) + UNDER, (L,) + UNDER], pz=round_(L, (0, .05), (6.8, .055), (8.2, -.05), (12.0, -.055), (13.6, .045)), hiproll=round_(L, (0, 3.5), (6.8, 4), (8.2, -4), (12, -4)), side=round_(L, (0, -4), (6.8, -4), (8.3, 4), (12, 4)), bend=1,
     look=round_(L, (0, 4), (2.2, 5), (3.0, -16), (5.2, -14), (6.2, 4), (8.2, 9), (9.0, 24), (11.4, 20), (12.6, 3)), nod=round_(L, (0, 2), (5.5, 3), (7.4, 7), (8.6, 0)), Lheel=round_(L, (0, 7), (6.6, 7), (8.0, 0), (12.2, 0), (13.6, 7)), Rheel=round_(L, (0, 0), (7, 0), (8.4, 7), (11.8, 7), (13.2, 0)))

# --- listening: the head a little to one side, now and then a nod
nods = lambda t, *at_: sum(a * np.exp(-((t - c) / .17) ** 2) for a, c in at_)
L = 10.0
move("listen", length=L, life=.9, **{"from": "talk"}, Right=[(0,) + TOP, (L,) + TOP], Left=[(0,) + UNDER, (L,) + UNDER], pz=round_(L, (0, .05), (4.2, .055), (5.4, -.03), (9.0, -.03)), hiproll=round_(L, (0, 4), (4.2, 4), (5.4, -3), (9.0, -3)), side=round_(L, (0, -4), (4.2, -4), (5.5, 3), (9, 3)), bend=2.5, nod=lambda t: 1 + nods(t, (8, 2.0), (6, 2.45), (7, 6.6), (5, 7.0)), cock=round_(L, (0, 6), (3.8, 7), (5.2, -5), (8.6, -5)), Lheel=round_(L, (0, 7), (4.0, 7), (5.2, 0), (9.2, 0)), knees=2)
# the same with one hand at the chin, the other arm across
L = 11.0
CHIN = ("chin", (.08, -.25, .14), (-.34, .86, -.36), (-.80, -.10, -.55), dict(hand="chin", touch="wrist", pole=(.55, -1, .10)))
ACROSS = ("elbow", (.17, -.05, .06), (.22, .10, -1), (-.15, 1, .05), dict(hand="cup", pole=(.6, -.35, .9)))
move("listen_b", length=L, life=.8, **{"from": "talk"}, Right=[(0,) + LOW, (2.6,) + LOW, (3.7,) + CHIN, (8.0,) + CHIN, (9.2,) + LOW, (L,) + LOW], Left=[(0,) + LOW, (2.4,) + LOW, (3.6,) + ACROSS, (8.1,) + ACROSS, (9.3,) + LOW, (L,) + LOW], pz=round_(L, (0, -.05), (2.4, -.05), (3.8, .06), (8.0, .06), (9.6, -.045)), hiproll=round_(L, (0, -4), (2.4, -4), (3.8, 5), (8, 5), (9.6, -4)), side=round_(L, (0, 4), (2.4, 4), (3.9, -5), (8, -5), (9.7, 4)),
     nod=lambda t: 2 + nods(t, (7, 1.2), (6, 5.4), (5, 5.85), (6, 10.0)), cock=round_(L, (0, -4), (2.6, -4), (4.0, 6), (8, 5)), Rheel=round_(L, (0, 7), (2.4, 7), (3.6, 0), (8.6, 0), (10.0, 7)), order=("Right", "Left"))

# --- on a chair or a sofa. Hands on the thighs, in the lap, one arm on the knee; the feet get restless.
def seat(name, L, **e): MOVES[name] = {**dict(length=L, loop=True, clip="sit", free=True, seat=True, life=1.0, slump=-4), **e}
THIGH = lambda x=-.13, z=-.02: ("knee", (x, .095, z), (.90, -.22, -.30), (-.2, -.95, 0), dict(hand="soft", pole=(-.7, -.8, .35)))
LAP_R = ("knee", (-.26, .118, -.16), (.55, -.20, -.80), (-.20, -.95, 0), dict(hand="cup", pole=(-.6, -.35, .9)))
LAP_L = ("knee", (-.30, .088, -.12), (.55, -.20, -.80), (-.20, -.95, 0), dict(hand="cup", pole=(-.6, -.35, .9)))
FORE = lambda dy=0: ("knee", (-.02, .13 + dy, -.10), (.70, -.55, -.45), (-.35, -.9, 0), dict(hand="cup", pole=(-.6, -.5, .7)))
tap = lambda t, a, b: 9 * np.clip((t - a) / .15, 0, 1) * np.clip((b - t) / .15, 0, 1) * (.5 - .5 * np.cos(2 * PI * 2.2 * (t - a)))
seat("sit", 14.0, Right=[(0,) + THIGH(), (5.0,) + THIGH(), (5.8,) + LAP_R, (12.0,) + LAP_R, (12.9,) + THIGH(), (14.0,) + THIGH()], Left=[(0,) + THIGH(), (5.0,) + THIGH(), (5.7,) + LAP_L, (12.1,) + LAP_L, (12.9,) + THIGH(), (14.0,) + THIGH()], bend=round_(14.0, (0, 2), (4.6, 3), (5.8, 9), (7.0, 5), (11.6, 5), (12.6, 9)), look=round_(14.0, (0, 0), (2.0, 14), (4.0, 12), (6.0, 0), (8.5, -18), (10.6, -14)), nod=2, side=round_(14.0, (0, 2), (5, 2), (7, -2), (12, -2)), cock=round_(14.0, (0, 0), (3, -4), (8, 5), (11, 4)),
     Lx=round_(14.0, (0, 0), (4.8, 0), (5.5, .09), (12.2, .09), (12.9, 0)), Ly=lambda t: .05 * (np.exp(-((t - 5.15) / .16) ** 2) + np.exp(-((t - 12.55) / .16) ** 2)))
seat("sit_forward", 12.0, slump=6, Right=[(0,) + FORE(.02), (12,) + FORE(.02)], Left=[(0,) + FORE(), (12,) + FORE()], bend=round_(12.0, (0, 24), (5, 25), (6.2, 17), (9, 18)), nod=round_(12.0, (0, -14), (5, -15), (6.4, -8), (9, -9)), look=round_(12.0, (0, 5), (3, -8), (6.5, 14), (9.5, 10)), Rheel=lambda t: tap(t, 2.0, 4.3) + tap(t, 8.0, 9.8))
FOLD_R = ("elbow", (-.02, .13, .02), (-.35, .25, -.90), (-.90, .1, .20), dict(hand="cup", pole=(-.2, -.7, 1)))
seat("sit_back", 13.0, slump=-10, Right=[(0,) + THIGH(-.20), (13,) + THIGH(-.20)], Left=[(0,) + THIGH(-.10, .02), (13,) + THIGH(-.10, .02)], bend=round_(13.0, (0, -5), (6, -6), (7.2, -2), (12, -4)), nod=round_(13.0, (0, 7), (6, 8), (7.4, 3)), look=round_(13.0, (0, 0), (2.4, 20), (5, 16), (8, -16), (10.5, -12)), cock=round_(13.0, (0, 3), (5, 5), (9, -5)), side=3, Lx=.14, Rx=.05, knees=9, Lheel=lambda t: -tap(t, 3.0, 5.2))
seat("sit_listen", 10.0, **{"from": "talk"}, Right=[(0,) + LAP_R, (10,) + LAP_R], Left=[(0,) + LAP_L, (10,) + LAP_L], bend=round_(10.0, (0, 8), (4.5, 9), (6, 4), (9, 5)), nod=lambda t: 1 + nods(t, (8, 1.6), (6, 2.05), (7, 6.2), (5, 8.4)), cock=round_(10.0, (0, 6), (4, 6), (5.6, -5), (9, -4)))
from emote_moves import MOVES as _E
seat("sit_crossed", 12.0, slump=-8, Left=[(0,) + _E["sit_crossed"]["Left"][0][1:], (12,) + _E["sit_crossed"]["Left"][0][1:]], Right=[(0,) + _E["sit_crossed"]["Right"][0][1:], (12,) + _E["sit_crossed"]["Right"][0][1:]], bend=-2, look=round_(12.0, (0, 0), (2.5, 16), (5, 14), (7, -12), (10, -10)), cock=round_(12.0, (0, 4), (6, 6), (9, -3)), nod=2, Lx=.12, Rx=.02, Lheel=lambda t: -tap(t, 6.0, 8.6))
