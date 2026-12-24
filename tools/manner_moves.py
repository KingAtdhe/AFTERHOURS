"""How people stand, talk and listen: loops on the same planted shoes as the idle, so
that one can fade into another without a step (see emote_moves.py for the channels).

python tools/make_emotes.py client/assets/avatars/<who>-avatar-mobile.glb <who> <folder>/<who>.bin manners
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

# --- standing: the weight on one leg, the other knee soft; then over to the other side
L = 13.0
over = lambda t: ramp(t, 5.4, 6.7) - ramp(t, 11.6, 12.9)              # 0 on the right leg, 1 on the left
move("idle_b", length=L, pz=lambda t: .075 - .145 * over(t) + .004 * S(2 * PI * 5 * t / L), py=lambda t: -.004 - .010 * np.sin(PI * over(t)), hiproll=lambda t: 5.5 - 10.5 * over(t), side=lambda t: -5.5 + 10.5 * over(t - .08), hipyaw=lambda t: -4 + 8 * over(t), twist=lambda t: 5 - 9 * over(t - .1),
     bend=lambda t: -1.5 + .8 * S(2 * PI * 4 * t / L), cock=lambda t: 3 - 6 * over(t - .15), look=round_(L, (0, 0), (1.6, 0), (2.4, 17), (4.2, 15), (5.3, -3), (7.6, -5), (8.3, -20), (10.0, -18), (11.0, 0)), nod=round_(L, (0, 0), (2.4, 1), (3.4, -3), (5.6, 4), (6.4, 3), (8.3, -1), (10.2, 0), (11.8, 4)),
     shrug=lambda t: .8 * S(2 * PI * 4 * t / L), Lheel=lambda t: 9 * (1 - over(t)), Rheel=lambda t: 8 * over(t), knees=2)

# --- standing: hands together low in front, a look around, a small stretch of the back
L = 12.0
TOP = ("chest", (.38, -.80, .055), (.12, -.45, -.88), (-1, -.10, .0), dict(hand="cup", pole=(-.55, -.25, 1)))
UNDER = ("chest", (.31, -.83, .055), (.12, -.45, -.88), (-1, -.05, .0), dict(hand="cup", pole=(-.55, -.25, 1)))
move("idle_c", length=L, Right=[(0,) + TOP, (L,) + TOP], Left=[(0,) + UNDER, (L,) + UNDER], pz=wave(L, (.045, 1, .3)), hiproll=wave(L, (3.2, 1, .3)), side=wave(L, (-3.6, 1, .2)), twist=wave(L, (3, 1, 1.4)), bend=lambda t: 1 + 1.0 * S(2 * PI * 4 * t / L), shrug=lambda t: 1.2 * S(2 * PI * 4 * t / L + .4),
     look=round_(L, (0, 4), (2.2, 5), (3.0, -14), (5.2, -12), (6.2, 6), (8.2, 9), (9.0, 22), (10.6, 18)), nod=round_(L, (0, 3), (2.8, 1), (5.5, 5), (7.2, 9), (8.3, 2), (10.5, 0)), cock=round_(L, (0, -2), (4, 5), (7, 4), (9.5, -5)), Lheel=lambda t: 5 * np.maximum(0, S(2 * PI * t / L + .3)), Rheel=lambda t: 5 * np.maximum(0, -S(2 * PI * t / L + .3)))

# --- talking: the hands speak in front of the belly, never at the same time on the same word
def at(t, x, y, z, up=.15, palm=.8, out=.25, hand="soft"):
    """A forearm raised in front: palm 1 looks up, 0 inwards, below 0 down."""
    x, y, z, palm = x + .04, y + .09, z - .06, palm * .72
    return (t, "sh", (x, y, z), (.85, up + .12, -out), (-.12, palm, -(1 - abs(palm)) - .2), dict(hand=hand, pole=(-.55, -1, .55)))
def down(t, x=.10, y=-.93, z=.13): return (t, "sh", (x, y, z), (.20, -1, .02), (-.1, 0, -1), dict(hand="relax", pole=(-1, 0, .25)))
L = 8.4
move("talk_a", length=L, Right=[at(0, .40, -.64, .04), at(.45, .50, -.52, .14, .30, .75), at(.80, .52, -.60, .16, .05, .8, 0), at(1.35, .44, -.62, .04), at(1.75, .52, -.50, .10, .35, .6), at(2.05, .54, -.58, .14, .10, .8, .05, "open"), at(2.9, .44, -.66, .05), at(3.6, .38, -.70, .02, .1, .5), at(4.4, .36, -.71, .02, .1, .4), at(5.0, .50, -.48, .22, .35, .7, 0, "open"), at(5.35, .53, -.58, .28, .05, .85, -.15, "open"), at(6.2, .50, -.60, .22, .1, .8, 0), at(6.7, .46, -.54, .05, .4, .3), at(7.0, .50, -.61, .06, .1, .5), at(7.7, .42, -.65, .04), at(L, .40, -.64, .04)],
     Left=[down(0), down(2.4), at(3.1, .36, -.68, .08, .1, .5), at(3.6, .50, -.52, .12, .35, .7), at(3.95, .52, -.60, .16, .05, .8, 0), at(4.6, .44, -.62, .10), at(5.0, .50, -.48, .22, .35, .7, 0, "open"), at(5.35, .53, -.58, .28, .05, .85, -.15, "open"), at(6.2, .44, -.64, .18, .1, .7), down(7.2), down(L)],
     pz=wave(L, (.045, 1, 0), (.012, 3, 1)), hiproll=wave(L, (3, 1, 0)), side=wave(L, (-3.5, 1, .2)), twist=round_(L, (0, -3), (.8, -7), (2.0, -5), (3.9, 7), (5.3, 0), (7.0, -5)), bend=round_(L, (0, 1), (.8, 4), (1.3, 1), (2.05, 4), (3.2, 0), (3.95, 3), (4.7, 0), (5.35, 5), (6.4, 1), (7.0, 3)),
     nod=round_(L, (0, 0), (.45, -4), (.8, 4), (1.35, -1), (1.75, -4), (2.05, 4), (3.1, 0), (3.6, -4), (3.95, 4), (4.9, -5), (5.35, 5), (6.3, 0), (6.7, -3), (7.0, 4)), cock=round_(L, (0, 0), (.8, 5), (2.05, 3), (3.9, -5), (5.3, 4), (7.0, -3)), look=round_(L, (0, 0), (2.4, 2), (3.0, 9), (3.6, 2), (6.2, -3), (6.6, -9), (7.2, 0)), shrug=round_(L, (0, 0), (4.6, 0), (5.1, 7), (6.0, 1)), Lheel=lambda t: 4 * np.maximum(0, S(2 * PI * t / L)))

L = 7.2
move("talk_b", length=L, Left=[at(0, .40, -.62, .06), at(.5, .52, -.50, .16, .35, .7), at(.85, .54, -.59, .20, .05, .85, -.05, "open"), at(1.6, .46, -.62, .10), at(2.4, .42, -.60, .02, .5, -.1, .3), at(2.75, .46, -.54, .02, .6, -.1, .3), at(3.05, .44, -.62, .02, .35, .0, .3), at(3.35, .46, -.54, .02, .6, -.1, .3), at(3.65, .44, -.62, .02, .35, .0, .3), at(4.5, .40, -.68, .06, .1, .5), at(5.3, .54, -.46, .18, .45, .6), at(5.65, .56, -.56, .24, .10, .85, -.1, "open"), at(6.5, .44, -.63, .08), at(L, .40, -.62, .06)],
     Right=[at(0, .34, -.70, .06, .05, .3), at(1.4, .34, -.70, .06, .05, .3), at(2.2, .42, -.62, .04, .3, .5), at(3.0, .44, -.64, .06, .2, .6), at(4.2, .36, -.69, .08, .05, .4), at(5.3, .40, -.66, .10, .1, .5), at(6.3, .34, -.70, .06, .05, .3), at(L, .34, -.70, .06, .05, .3)],
     pz=wave(L, (-.05, 1, 0)), hiproll=wave(L, (-3.4, 1, 0)), side=wave(L, (4, 1, .2)), twist=round_(L, (0, 4), (.85, 8), (2.4, 2), (3.6, -2), (5.6, 8)), bend=round_(L, (0, 1), (.85, 4), (1.8, -1), (2.75, 2), (3.65, 4), (4.6, 0), (5.65, 5)),
     nod=round_(L, (0, 0), (.5, -4), (.85, 5), (1.7, -2), (2.75, -3), (3.05, 3), (3.35, -3), (3.65, 4), (4.6, 0), (5.3, -5), (5.65, 5)), cock=round_(L, (0, -3), (.85, -6), (2.4, 4), (3.6, 5), (5.6, -5)), look=round_(L, (0, 0), (1.5, -2), (2.1, -11), (2.7, -2), (4.4, 6), (5.2, 0)), Rheel=lambda t: 4 * np.maximum(0, S(2 * PI * t / L)))

# --- listening: the head a little to one side, hands low together, now and then a nod
L = 9.0
nods = lambda t: sum(a * np.exp(-((t - c) / .16) ** 2) for a, c in ((8, 2.0), (6, 2.45), (7, 6.6)))
move("listen", length=L, Right=[(0,) + TOP, (L,) + TOP], Left=[(0,) + UNDER, (L,) + UNDER], pz=lambda t: .05 + .012 * S(2 * PI * t / L), hiproll=lambda t: 3.5 + S(2 * PI * t / L), side=lambda t: -4 - S(2 * PI * t / L), bend=lambda t: 2.5 + .9 * S(2 * PI * 3 * t / L), nod=lambda t: 1 + nods(t), cock=round_(L, (0, 6), (3.6, 7), (4.8, -4), (8.0, -5)), look=wave(L, (3, 1, .5)), shrug=lambda t: .9 * S(2 * PI * 3 * t / L), Lheel=7, knees=2)
