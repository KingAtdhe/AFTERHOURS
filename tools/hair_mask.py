#!/usr/bin/env python3
"""Paint which part of a Studio character's texture is hair, for tinting in game.

python tools/hair_mask.py   (needs the packages of fit_garment.py)
Hair is found on the head by darkness, brows, lashes, eyes and beard are left out
by where they sit on the model, and the edge follows the texture's own strands.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import AVATARS, load

SIZE = 1024
# lowest: hair ends above this height. face: x beyond which skin features begin,
# as (height, x) pairs; brows and eyes are in front of it. wide: half width of
# that area at (height, width) pairs. lock: hair over the forehead stands out
# further than (height, x). skin: share of red that is skin, not hair. fade: heights
# between which sideburns blend into the beard. dark: brightness range
# over which the mask fades from hair to skin.
WHO = {"female": dict(lowest=.655, face=((.80, -.03), (.846, -.03), (.852, -.012), (1, -.012)), wide=((.80, .026), (.838, .028), (.846, .036), (.854, .034), (.88, .039), (.919, .039), (.924, 0)), lock=(1, 1), skin=9, fade=None, dark=(62, 100)),
       "male": dict(lowest=.800, face=((.80, -.012), (.862, -.012), (.868, .030), (.893, .040), (.905, .2)), wide=((0, .043), (.89, .043), (.91, .06)), lock=(.884, .0475), skin=.415, fade=(.846, .872), dark=(66, 104))}

def position_map(b):
    """Model position of every texel: rasterise each triangle into the atlas."""
    P = np.full((SIZE, SIZE, 3), np.nan, np.float32); uv = b["uv"] % 1 * SIZE
    for f in b["f"]:
        t = uv[f]; lo = np.floor(t.min(0)).astype(int).clip(0, SIZE - 1); hi = np.ceil(t.max(0)).astype(int).clip(0, SIZE - 1)
        if (hi - lo).max() > SIZE / 3: continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); d = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
        if abs(d) < 1e-9: continue
        a = ((t[1, 1] - t[2, 1]) * (X + .5 - t[2, 0]) + (t[2, 0] - t[1, 0]) * (Y + .5 - t[2, 1])) / d; c = ((t[2, 1] - t[0, 1]) * (X + .5 - t[2, 0]) + (t[0, 0] - t[2, 0]) * (Y + .5 - t[2, 1])) / d
        on = (a > -.02) & (c > -.02) & (a + c < 1.02); w = np.stack([a, c, 1 - a - c], -1)[on]; P[Y[on], X[on]] = w @ b["v"][f]
    return P

def main(who):
    r = WHO[who]; b = load(AVATARS / f"{who}-avatar-mobile.glb"); P = position_map(b); known = ~np.isnan(P[..., 0])
    rgb = np.asarray(b["base"].resize((SIZE, SIZE), Image.LANCZOS)).astype(float); light = np.asarray(Image.fromarray(rgb.mean(2).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(float)
    x, y, z = np.nan_to_num(P[..., 0], nan=9), np.nan_to_num(P[..., 1]), np.abs(np.nan_to_num(P[..., 2], nan=9))
    lo, hi = r["dark"]; m = 1 - np.clip((light - lo) / (hi - lo), 0, 1)
    m[(y < r["lowest"]) | (z > .13)] = 0
    m[(x > np.interp(y, *zip(*r["face"]))) & (z < np.interp(y, *zip(*r["wide"]))) & ~((y > r["lock"][0]) & (x > r["lock"][1]))] = 0
    red = rgb[..., 0] / np.maximum(rgb.sum(2), 1); m *= 1 - np.clip((red - r["skin"]) / .02, 0, 1)  # ears are dark but skin
    if r["fade"]:  # sideburns run into the beard, which keeps its colour; the nape behind the ears is hair all the way
        a, b_ = r["fade"]; m *= np.where(x < -.022, 1, np.clip((y - a) / (b_ - a), 0, 1))
    # Highlights inside the hair are bright but belong to it: close small gaps.
    im = Image.fromarray((m * 255).astype(np.uint8)); im = im.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7)); m = np.asarray(im)
    i = distance_transform_edt(~known, return_distances=False, return_indices=True); m = m[i[0], i[1]]  # past the islands' edges
    out = Image.fromarray(m); out.save(AVATARS / f"{who}-hair.png"); on = m > 128
    print(who, "hair texels", int(on.sum()), "median colour", np.median(rgb[on & known], 0)); return P, rgb, m

if __name__ == "__main__":
    for who in WHO: main(who)
