"""How each garment for people of one's own is placed; see fit_person.py."""
import os
from pathlib import Path
import numpy as np
SOURCES = Path(os.environ.get("CLOTHES_SOURCE", "/home/claude/src3d/clothes"))
y_, z_ = (lambda v: v[:, 1]), (lambda v: np.abs(v[:, 2]))
RECIPES = {}
# ymap pairs garment heights with body heights: hem, armpit, middle of the sleeve,
# shoulder, collar. reach: (garment armpit, body armpit, garment cuff, body cuff).
# hide: body that is always left out; bare: nothing below this height is hidden.
trunk = lambda low, high=.775, wide=.17: (lambda v: (y_(v) > low) & (y_(v) < high) & (z_(v) < wide))
sleeved = lambda low, cuff=.366: (lambda v: (y_(v) > low) & (y_(v) < .775) & (z_(v) < .17) | (z_(v) > .112) & (z_(v) < cuff) & (y_(v) > .70))
RECIPES |= {
    "sequin_dress": dict(slot="top", set="party", **{"for": ("female",)}, ymap=((0, .335), (.59, .655), (.86, .765), (1, .816)), s=.46, sx=.46, x=-.012, sy=1, y0=0,
                         skirt=.545, cut=.655, sit=.575, rough=.48, metal=.25, relief=.5, fine=1, sleeveless=True, bare=.385, hide=trunk(.52, .70)),
    "velvet_jacket": dict(slot="top", set="party", ymap=((0, .515), (.5, .742), (.593, .777), (.70, .818), (.83, .848)), s=.44, sx=.46, x=-.012, sy=1, y0=0,
                          reach=(.27, .112, .499, .376), sleeves=.75, gap=.008, over=True, shirt=dict(tone=(34, 33, 36), neck=.800, low=.555), rough=.8, bare=.55, hide=sleeved(.60)),
    "satin_shirt": dict(slot="top", set="party", ymap=((0, .505), (.37, .742), (.44, .779), (.505, .815), (.553, .838)), s=.68, sx=.66, x=-.012, sy=1, y0=0,
                        reach=(.20, .112, .499, .376), sleeves=.80, gap=.006, over=True, rough=.45, bare=.56, hide=sleeved(.60)),
    "brocade_top": dict(slot="top", set="party", **{"for": ("female",)}, ymap=((0, .530), (.34, .640), (.64, .735), (1, .826)), s=.29, sx=.29, x=-.010, sy=1, y0=0,
                        over=True, sleeveless=True, gap=.006, rough=.5, metal=.25, bare=.57, hide=trunk(.60, .72)),
    "satin_skirt": dict(slot="bottom", set="party", **{"for": ("female",)}, ymap=((0, .165), (.88, .592), (1, .632)), s=.325, sx=.30, x=-.006, sy=1, y0=0, gap=.004,
                        skirt=.545, sit=.575, flatten=.45, rough=.38, fine=1, bare=.19, hide=trunk(.52, .615)),
    "evening_gown": dict(slot="top", set="party", **{"for": ("female",)}, ymap=((0, .012), (.70, .650), (.86, .765), (1, .818)), s=.72, sx=.66, x=-.018, sy=1, y0=0,
                         skirt=.545, cut=.648, sit=.575, rough=.75, fine=1, sleeveless=True, bare=.12, hide=trunk(.52, .70)),
    "tuxedo_trousers": dict(slot="bottom", set="party", ymap=((0, .045), (.71, .458), (1, .628)), s=.48, sx=.44, x=-.008, sy=1, y0=0, gap=.004, legs=.455, sit=.52, rough=.75, unseen=.04, hide=trunk(.068, .600)),
    "waistcoat_shirt": dict(slot="top", set="party", ymap=((0, .500), (.53, .742), (.655, .779), (.775, .817), (.889, .846)), s=.42, sx=.40, x=-.012, sy=1, y0=0,
                            reach=(.27, .112, .499, .376), sleeves=.80, over=True, neck=2, rough=.75, bare=.55, hide=sleeved(.60)),
}
