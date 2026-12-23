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
    "flannel_shirt": dict(slot="top", set="everyday", ymap=((0, .498), (.47, .742), (.605, .779), (.71, .817), (.791, .843)), s=.46, sx=.44, x=-.012, sy=1, y0=0,
                          reach=(.26, .112, .499, .376), sleeves=.85, over=True, rough=.9, bare=.55, hide=sleeved(.60),
                          check=(((.0, .42, (44, 42, 46), .42), (.5, .17, (232, 222, 203), .80), (.72, .035, (232, 222, 203), .6)), (168, 46, 42), .058)),
    "chunky_cardigan": dict(slot="top", set="everyday", ymap=((0, .500), (.43, .740), (.555, .778), (.67, .817), (.717, .835)), s=.50, sx=.48, x=-.012, sy=1, y0=0,
                            reach=(.25, .112, .499, .376), sleeves=.80, over=True, gap=.008, relief=.7, rough=.92, shirt=dict(tone=(236, 232, 224), neck=.785, low=.555, paint=True), bare=.55, hide=sleeved(.60)),
    "flared_jeans": dict(slot="bottom", set="everyday", ymap=((0, .030), (.75, .458), (1, .632)), s=.60, sx=.60, x=-.012, sy=1, y0=0, gap=.004, legs=.455, sit=.52, rough=.82, hide=trunk(.09, .605)),
    "corduroy_skirt": dict(slot="bottom", set="everyday", **{"for": ("female",)}, ymap=((0, .300), (1, .630)), s=.30, sx=.33, x=-.010, sy=1, y0=0, gap=.004, skirt=.545, sit=.575, rough=.9, fine=1, bare=.335, hide=trunk(.52, .615)),
    "shirt_dress": dict(slot="top", set="everyday", **{"for": ("female",)}, ymap=((0, .315), (.46, .655), (.60, .742), (.70, .779), (.735, .815), (.771, .838)), s=.64, sx=.60, x=-.016, sy=1, y0=0,
                        reach=(.16, .112, .499, .376), sleeves=.85, collar=1.55, even=True, cut=.650, skirt=.545, sit=.575, rough=.85, fine=1, bare=.355, hide=lambda v: trunk(.52, .775)(v) | sleeved(.60)(v)),
    "polo_shirt": dict(slot="top", set="everyday", ymap=((0, .510), (.50, .742), (.625, .779), (.77, .817), (.822, .843)), s=.46, sx=.44, x=-.012, sy=1, y0=0,
                       reach=(.235, .112, .499, .222), sleeves=.62, over=True, rough=.92, bare=.56, hide=lambda v: trunk(.60)(v) | sleeved(.60, .185)(v)),
    "denim_skirt": dict(slot="bottom", set="everyday", **{"for": ("female",)}, ymap=((0, .330), (.80, .590), (1, .630)), s=.30, sx=.30, x=-.010, sy=1, y0=0, gap=.004, skirt=.545, sit=.575, rough=.85, fine=1, bare=.365, dye=((62, 93, 128), (.55, .95), .7), hide=trunk(.52, .615)),
    "dungarees": dict(slot="top", set="everyday", ymap=((0, .045), (.41, .452), (.65, .635), (.82, .742), (.875, .779), (.935, .817), (.963, .838)), s=.64, sx=.60, x=-.012, sy=1, y0=0,
                      reach=(.155, .112, .499, .376), sleeves=.90, legs=.455, sit=.52, level=False, metal=.4, rough=.85, most=4600, bare=.07, hide=lambda v: trunk(.068)(v) | sleeved(.60)(v)),
    "parka": dict(slot="top", set="winter", ymap=((0, .440), (.33, .615), (.51, .735), (.58, .779), (.65, .818), (.70, .842), (.764, .872)), s=.62, sx=.56, x=-.014, sy=1, y0=0,
                  reach=(.20, .120, .499, .376), sleeves=.85, gap=.009, over=True, sit=.54, hood=.838, rough=.9, most=4400, bare=.50, hide=sleeved(.54)),
    "aviator_jacket": dict(slot="top", set="winter", ymap=((0, .515), (.275, .740), (.335, .779), (.40, .817), (.486, .852)), s=.60, sx=.62, x=-.012, sy=1, y0=0,
                           reach=(.195, .114, .499, .376), sleeves=.90, over=True, gap=.009, rough=.88, scraps=60, hood=.835, shirt=dict(tone=(50, 66, 98), neck=.795, low=.555, paint=True), bare=.565, hide=sleeved(.60)),
    "ski_suit": dict(slot="top", set="winter", ymap=((0, .045), (.40, .452), (.645, .635), (.79, .742), (.868, .779), (.918, .817), (.967, .846)), s=.66, sx=.62, x=-.012, sy=1, y0=0, drop=lambda c: np.abs(c[:, 2]) > .408,
                     reach=(.155, .112, .408, .376), sleeves=.90, legs=.455, sit=.52, level=False, rough=.75, most=4600, bare=.07, dye=((190, 62, 52), (.5, .9), .8, (214, 24, 30)), hide=lambda v: trunk(.068)(v) | sleeved(.60)(v)),
    "fur_coat": dict(slot="top", set="winter", ymap=((0, .455), (.50, .735), (.59, .779), (.70, .822), (.771, .850)), s=.47, sx=.43, x=-.014, sy=1, y0=0,
                     reach=(.27, .122, .497, .372), sleeves=.60, over=True, gap=.011, sit=.54, him=dict(collar=1.4), dye=((158, 112, 72), (5, 6), .85), rough=.95, most=4300, shirt=dict(tone=(60, 42, 30), neck=.795, low=.545, paint=True), bare=.545, hide=sleeved(.60)),
    "knit_dress": dict(slot="top", set="winter", **{"for": ("female",)}, drop=lambda c: np.abs(c[:, 2]) > .452, ymap=((0, .285), (.34, .500), (.50, .645), (.625, .742), (.705, .779), (.75, .817), (.807, .850)), s=.82, sx=.76, x=-.014, sy=1, y0=0,
                       reach=(.145, .112, .452, .376), sleeves=.90, neck=2, cut=.655, skirt=.545, sit=.575, rough=.95, fine=1, bare=.320, hide=lambda v: trunk(.52, .775)(v) | sleeved(.60)(v)),
    "quilted_vest": dict(slot="top", set="winter", drop=lambda c: (c[:, 1] < .062) & (np.abs(c[:, 2]) < .30), ymap=((.055, .500), (.50, .735), (.67, .779), (.80, .818), (.873, .850)), s=.43, sx=.38, x=-.012, sy=1, y0=0,
                         reach=(.278, .114, .499, .376), sleeves=.55, over=True, gap=.008, rough=.8, dye=((184, 130, 44), (.6, .95), .8), bare=.55, hide=sleeved(.60)),
    "corduroy_trousers": dict(slot="bottom", set="winter", ymap=((0, .045), (.66, .455), (1, .630)), s=.56, sx=.52, x=-.010, sy=1, y0=0, gap=.004, legs=.455, sit=.52, rough=.92, hide=trunk(.068, .600)),
    "camp_shirt": dict(slot="top", set="summer", arms=((.235, .690), (.225, .575), (.25, .81), (.425, .575)), ymap=((0, .505), (.575, .735), (.690, .779), (.81, .818), (.908, .846)), s=.47, sx=.43, x=-.012, sy=1, y0=0,
                       reach=(.225, .114, .465, .228), sleeves=.62, over=True, rough=.85, bare=.555, hide=lambda v: trunk(.60)(v) | sleeved(.60, .185)(v)),
    "sun_dress": dict(slot="top", set="summer", **{"for": ("female",)}, ymap=((0, .100), (.715, .648), (.865, .760), (.998, .828)), s=.56, sx=.54, x=-.016, sy=1, y0=0,
                      skirt=.545, cut=.655, sit=.575, rough=.9, fine=1, sleeveless=True, bare=.17, hide=trunk(.52, .70)),
    "swim_shorts": dict(slot="bottom", set="summer", ymap=((0, .345), (.14, .412), (.756, .618)), s=.265, sx=.38, x=-.008, sy=1, y0=0, gap=.008, sit=.54, cuff=.34, rough=.75, unseen=.02, bare=.364, hide=trunk(.366, .600)),
    "swimsuit": dict(slot="top", set="summer", **{"for": ("female",)}, ymap=((0, .455), (.20, .545), (.46, .650), (.68, .725), (.80, .765), (.998, .828)), s=.38, sx=.36, x=-.012, sy=1, y0=0, drop=lambda c: c[:, 1] < .05,
                     sleeveless=True, level=False, gap=.0035, rough=.6, bare=.56, hide=trunk(.585, .70)),
    "linen_trousers": dict(slot="bottom", set="summer", ymap=((0, .062), (.52, .418), (1, .628)), s=.52, sx=.52, x=-.010, sy=1, y0=0, gap=.004, unseen=.02, legs=.455, sit=.52, rough=.95, bare=.085, hide=trunk(.09, .600)),
    "linen_vest": dict(slot="top", set="summer", ymap=((0, .505), (.14, .548), (.42, .648), (.58, .738), (.90, .812), (.998, .834)), s=.30, sx=.28, x=-.010, sy=1, y0=0, over=True, sleeveless=True, gap=.006, level=False, rough=.92, bare=.57, hide=trunk(.60, .70)),
}
