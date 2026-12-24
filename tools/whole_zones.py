"""Where the clothes of each whole person begin and end, read off their pictures.
Heights in units of the mesh (feet 0, hair about .96). w: the top ends, l: trousers or
dress end, s: shoes begin, a: the sleeve ends (0 shoulder, 1 wrist), n and b: lowest bare
skin in front and behind, h: lowest hair. boxes: [region, side, y0, y1, z0, z1, how];
z counts from the middle, negative z0 means her left is meant; how: "maybe", "not" or
nothing (certainly). For side "arm" y is the way along the arm."""
ZONES = dict(
    bella=dict(loose=1, w=.635, l=.135, s=.137, a=1.0, a0=.35, n=.735, b=.66, h=.655),
    amara=dict(dress=1, l=.33, s=.115, a=0, n=.70, b=.68, h=.66, sandal=1),
    yuna=dict(w=.635, l=.05, s=.05, a=1.0, n=.745, b=.84, h=.66, midriff=1, under=1, boxes=[["under", "front", .65, .73, 0, .03], ["hair", "back", .70, .95, 0, .06], ["hair", "all", 0, .715, 0, .3, "not"]]),
    nadia=dict(glasses=1, w=(.385, .54), l=.115, s=.115, a=1.0, n=.80, h=.76, under=1, boxes=[["under", "front", .56, .73, 0, .035], ["under", "all", .745, .83, 0, .055, "maybe"], ["skin", "all", .74, .825, 0, .1, "not"]]),
    scarlet=dict(loose=1, w=(.60, .64), l=.135, s=.14, a=1.0, n=.765, h=.67, under=1, boxes=[["under", "front", .66, .755, 0, .035]]),
    selene=dict(loose=1, dress=1, l=.445, s=.335, a=1.0, n=.71, h=.58, tights="other", boxes=[["other", "all", .62, .66, 0, .08, "maybe"], ["other", "all", .942, .98, .033, .1], ["other", "all", .92, .942, .045, .1]]),
    mara=dict(w=.625, l=.035, s=.045, a=.25, n=.735, h=.70, under=1, boxes=[["under", "all", .47, .61, 0, .2], ["top", "all", .455, .62, 0, .2, "not"], ["bottom", "all", .47, .62, 0, .2, "not"]]),
    ines=dict(w=(.495, .53), l=.11, s=.11, a=1.0, n=.9, h=.86, high="under", under=1, boxes=[["under", "front", .72, .80, 0, .02], ["top", "front", .80, .86, 0, .02, "not"]]),
    lena=dict(w=.565, l=.065, s=.075, a=.95, n=.775, h=.825),
    noor=dict(w=.64, l=.115, s=.115, a=1.0, n=.70, h=.67),
    yuki=dict(w=.545, l=.335, s=.0, a=1.0, n=.775, h=.82, boxes=[["other", "front", .78, .82, 0, .04, "maybe"]]),
    bea=dict(w=.60, l=.03, s=.04, a=.6, n=.69, h=.83, sandal=1, boxes=[["other", "all", .582, .612, 0, .1, "maybe"]]),
    salome=dict(w=(.545, .60), l=.095, s=.085, a=0, n=.75, b=.75, h=.70, boxes=[["top", "front", .57, .72, 0, .04], ["hair", "all", .60, .81, .082, .3, "not"]]),
    juno=dict(w=(.60, .82), l=.055, s=.06, a=1.0, n=.76, h=.68, boxes=[["bottom", "front", .58, .72, 0, .045], ["bottom", "back", .60, .72, 0, .045], ["bottom", "all", .58, .64, 0, .2]]),
    priya=dict(loose=1, glasses=1, dress=1, l=.325, s=.13, a=1.0, n=.77, h=.61, tights="other"),
    celeste=dict(dress=1, l=.325, s=.09, a=1.0, n=.795, h=.83, tights="other", boxes=[["other", "front", .05, .1, 0, .3]]),
    dante=dict(w=(.52, .55), l=.105, s=.11, a=.35, sleeves="under", n=.79, h=.86, under=1, boxes=[["under", "front", .58, .76, 0, .025], ["top", "front", .755, .82, 0, .028, "not"]]),
    malik=dict(tall="under", beard=1, w=(.49, .53), l=.06, s=.075, a=1.0, n=.78, h=.88, under=1, boxes=[["under", "front", .56, .75, 0, .03], ["under", "all", .77, .88, 0, .13, "maybe"], ["skin", "all", .77, .87, .047, .2, "not"], ["hair", "all", .77, .845, 0, .2, "not"], ["hair", "back", .77, .872, 0, .2, "not"], ["hair", "all", .77, .875, .044, .2, "not"], ["hair", "front", .836, .846, 0, .010], ["under", "front", .822, .842, 0, .032, "not"], ["hair", "front", .826, .836, 0, .02]]),
    kai=dict(tall=1, w=(.53, .55), l=.14, s=.15, a=1.0, n=.9, h=.86, high="under", under=1, boxes=[["under", "front", .60, .79, 0, .012], ["top", "front", .785, .86, 0, .022, "not"], ["skin", "front", .76, .815, 0, .05, "not"]]),
    leon=dict(w=(.475, .50), l=.045, s=.05, a=.97, n=.735, h=.87, high="under", under=1, boxes=[["under", "front", .665, .73, 0, .010], ["skin", "front", .765, .82, 0, .008]]),
    rio=dict(beard=1, w=.53, l=.31, s=.05, a=0, n=.742, b=.74, h=.86),
    finn=dict(hood=1, dress=1, l=.08, s=.08, a=1.0, n=.9, h=.88, boxes=[["top", "all", .80, .97, 0, .2, "maybe"], ["hair", "all", .80, .97, .036, .2, "not"], ["hair", "back", .80, .97, 0, .2, "not"], ["skin", "all", .80, .97, .045, .2, "not"], ["under", "all", .84, .97, .052, .2, "maybe"], ["under", "all", .86, .95, .075, .2], ["other", "front", .38, .77, 0, .065, "maybe"], ["other", "front", .5, .7, 0, .02], ["under", "all", .40, .54, .09, .2, "maybe"]]),
    theo=dict(beard=1, w=(.44, .47), l=.08, s=.085, a=.5, n=.77, h=.87, boxes=[["under", "all", .76, .87, 0, .06, "maybe"], ["top", "front", .785, .87, .018, .055, "not"]]),
    kofi=dict(w=(.495, .52), l=.06, s=.065, a=1.0, n=.78, h=.87, under=1, boxes=[["under", "front", .55, .76, 0, .022], ["top", "front", .75, .82, 0, .02, "not"]]),
    rafael=dict(tall=1, beard=1, glasses=1, w=.475, l=.045, s=.05, a=1.0, n=.80, h=.86, high="under", under=1, boxes=[["under", "front", .71, .79, 0, .010], ["top", "front", .72, .83, 0, .008, "not"], ["hair", "front", .826, .842, 0, .016]]),
    tomas=dict(beard=1, w=.49, l=.045, s=.05, a=.7, n=.81, h=.86, boxes=[["other", "all", .905, .97, 0, .1], ["hair", "front", .824, .842, 0, .02]]),
    andre=dict(beard=1, w=.475, l=.04, s=.045, a=.5, n=.72, h=.9, bald=1, boxes=[["hair", "front", .80, .872, 0, .05, "maybe"], ["hair", "front", .824, .838, 0, .016], ["top", "all", .795, .9, 0, .034, "not"]]),
    elio=dict(beard=1, w=(.445, .52), l=.11, s=.0, a=.6, n=.76, h=.81, under=1, boxes=[["under", "front", .53, .72, 0, .014]]),
    marcus=dict(beard=1, w=(.525, .57), l=.055, s=.06, a=.6, sleeves="under", n=.9, h=.87, high="under", under=1, boxes=[["other", "front", .715, .815, 0, .014, "maybe"]]),
    dario=dict(beard=1, glasses=1, w=(.46, .49), l=.055, s=.06, a=1.0, n=.9, h=.87, high="under", under=1, boxes=[["under", "front", .68, .80, 0, .012], ["top", "front", .78, .86, 0, .02, "not"]]),
    owen=dict(w=.585, l=.045, s=.055, a=.6, n=.80, h=.87, under=1, boxes=[["under", "all", .39, .57, 0, .2], ["top", "all", .37, .58, 0, .2, "not"], ["bottom", "all", .39, .58, 0, .2, "not"]]),
    ada=dict(dress=1, l=.33, s=.10, a=1.0, n=.772, b=.80, h=.87, sandal=1),
    ravi=dict(beard=1, w=.375, l=.045, s=.05, a=1.0, n=.81, b=.82, h=.87),
    freya=dict(w=.525, l=.14, s=.14, a=1.0, n=.745, b=.85, h=.86, under=1, tall="under", boxes=[["under", "all", .775, .85, 0, .1, "maybe"], ["under", "front", .69, .73, 0, .012]]),
    lars=dict(beard=1, w=(.495, .525), l=.085, s=.115, a=1.0, sleeves="under", n=.795, b=.84, h=.87, high="under", under=1, boxes=[["under", "front", .53, .78, 0, .035], ["under", "all", .77, .83, 0, .07, "maybe"], ["under", "arm", .32, 1.0, 0, 1]]),
    mei=dict(w=(.50, .555), l=.05, s=.06, a=.95, n=.755, b=.82, h=.83, boxes=[["other", "all", .640, .662, 0, .12], ["other", "front", .46, .645, -.035, .005, "maybe"], ["skin", "front", .70, .79, .03, .3, "not"]]),
)
