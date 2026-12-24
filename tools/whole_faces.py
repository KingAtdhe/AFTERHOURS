#!/usr/bin/env python3
"""Finds eyes, brows and mouth of the whole people and makes the moving picture of each face.

python tools/whole_faces.py draw [name ...]       front picture of every face -> build/front_<name>.png
uv run --no-project --python 3.12 --with mediapipe==0.10.21 python tools/whole_faces.py find [name ...]
                                                  -> tools/whole_faces.json, build/marked_whole_<name>.png
python tools/whole_faces.py lay [name ...]        -> build/face_<name>.bin for tools/pack_whole.gd

The people face +x and their right is +z. A face lies on a plane: across is -z, down is -y.
whole.gdshader looks lids, lips and brows up in the front picture, a little beside the
place they are at; the numbers it needs are all in units of that picture (0 to 1).
"""
import json, os, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent; ROOT = Path(os.environ.get("PEOPLE_SOURCE", "/home/claude/src3d/people")) / "build"; STORE = HERE / "whole_faces.json"
PICTURES = HERE.parent / "client/assets/people/whole"; SIZE, SIDE = 900, .17   # pixels and model units of the search picture
PATCH = 320                                                                     # pixels of the picture the game gets
EYES = dict(R=([33, 246, 161, 160, 159, 158, 157, 173, 133], [33, 7, 163, 144, 145, 153, 154, 155, 133]), L=([362, 398, 384, 385, 386, 387, 388, 466, 263], [362, 382, 381, 380, 374, 373, 390, 249, 263]))
BROWS = dict(R=[70, 63, 105, 66, 107, 55, 65, 52, 53, 46], L=[336, 296, 334, 293, 300, 276, 283, 282, 295, 285])
INNER = ([78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308], [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308])
OUTER = ([61, 185, 40, 39, 37, 0, 267, 269, 270, 409, 291], [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291])

def load(name):
    b = (ROOT / f"whole_{name}.bin").read_bytes(); n = struct.unpack("<I", b[:4])[0]; h = json.loads(b[4:4 + n]); o = 4 + n; out = {}
    for key, kind, wide in (("v", "f4", 3), ("n", "f4", 3), ("uv", "f4", 2), ("j", "i4", 4), ("w", "f4", 4), ("f", "i4", 3)):
        count = (h["faces"] if key == "f" else h["points"]) * wide; out[key] = np.frombuffer(b, "<" + kind, count, o).reshape(-1, wide); o += count * 4
    return h, out

def front(name, box, size, over=1):
    """The colours of the face seen straight from the front, and how far forward each pixel lies."""
    h, d = load(name); v, uv, f = d["v"].astype(float), d["uv"].astype(float), d["f"]; tex = np.asarray(Image.open(PICTURES / f"{name}.jpg").convert("RGB")).astype(np.float32)
    left, top, wide, high = box; n = size * over; px = np.column_stack([(left - v[:, 2]) / wide * n, (top - v[:, 1]) / high * n]); near = v[:, 0]
    t = px[f]; keep = (t[:, :, 0].max(1) > 0) & (t[:, :, 0].min(1) < n) & (t[:, :, 1].max(1) > 0) & (t[:, :, 1].min(1) < n) & (near[f].mean(1) > h["joints"]["Head"][0]); f, t = f[keep], t[keep]
    depth = np.full((n, n), -9.); at = np.zeros((n, n, 2)); hit = np.zeros((n, n), int) - 1
    for i, (tri, p) in enumerate(zip(f, t)):
        x0, y0 = np.floor(p.min(0)).astype(int).clip(0, n - 1); x1, y1 = np.ceil(p.max(0)).astype(int).clip(0, n - 1); X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); a, b, c = p
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        w1 = ((X - a[0]) * (c[1] - a[1]) - (Y - a[1]) * (c[0] - a[0])) / area; w2 = ((b[0] - a[0]) * (Y - a[1]) - (b[1] - a[1]) * (X - a[0])) / area; w0 = 1 - w1 - w2; z = w0 * near[tri[0]] + w1 * near[tri[1]] + w2 * near[tri[2]]
        on = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4); view = depth[y0:y1 + 1, x0:x1 + 1]; on &= z > view; view[on] = z[on]; hit[y0:y1 + 1, x0:x1 + 1][on] = i
        at[y0:y1 + 1, x0:x1 + 1][on] = (w0[..., None] * uv[tri[0]] + w1[..., None] * uv[tri[1]] + w2[..., None] * uv[tri[2]])[on]
    q = at * [tex.shape[1], tex.shape[0]] - .5; i = np.floor(q).astype(int); r = (q - i)[..., None]; g = lambda a, b: tex[(i[..., 1] + b) % tex.shape[0], (i[..., 0] + a) % tex.shape[1]]
    c = (g(0, 0) * (1 - r[..., 0, :]) + g(1, 0) * r[..., 0, :]) * (1 - r[..., 1, :]) + (g(0, 1) * (1 - r[..., 0, :]) + g(1, 1) * r[..., 0, :]) * r[..., 1, :]
    c[hit < 0] = 128
    if over > 1: c = c.reshape(size, over, size, over, 3).mean((1, 3)); depth = depth.reshape(size, over, size, over).max((1, 3))
    return np.clip(c + .5, 0, 255).astype(np.uint8), depth, h, d

def draw(name):
    h, _ = load(name); head = h["joints"]["Head"]; box = [head[2] + SIDE / 2, head[1] + .115, SIDE, SIDE]
    c, _, _, _ = front(name, box, SIZE); Image.fromarray(c).save(ROOT / f"front_{name}.png"); (ROOT / f"front_{name}.json").write_text(json.dumps(box)); print(name)

def find(names):
    import mediapipe as mp
    from PIL import ImageDraw
    store = json.loads(STORE.read_text()) if STORE.exists() else {}
    with mp.solutions.face_mesh.FaceMesh(static_image_mode=True, max_num_faces=1, refine_landmarks=True, min_detection_confidence=.1) as net:
        for name in names:
            im = Image.open(ROOT / f"front_{name}.png"); r = net.process(np.asarray(im))
            if not r.multi_face_landmarks: print("no face found in", name); store.pop(name, None); continue
            left, top, wide, high = json.loads((ROOT / f"front_{name}.json").read_text()); P = np.array([[p.x, p.y] for p in r.multi_face_landmarks[0].landmark])
            store[name] = np.column_stack([left - P[:, 0] * wide, top - P[:, 1] * high]).round(5).tolist(); d = ImageDraw.Draw(im); P = P * SIZE
            for line in [*EYES["R"], *EYES["L"], *INNER, *OUTER]: d.line([tuple(P[i]) for i in line], fill=(0, 255, 80), width=1)
            for i in (*range(468, 478), *BROWS["R"], *BROWS["L"], 152, 2): d.ellipse([P[i][0] - 2, P[i][1] - 2, P[i][0] + 2, P[i][1] + 2], outline=(255, 40, 40))
            im.save(ROOT / f"marked_whole_{name}.png"); print(name, end=" ")
    STORE.write_text(json.dumps(store, separators=(",", ":")).replace(']],"', ']],\n"') + "\n"); print()

def curve(x, y, mid, half, at=3):
    """y as a polynomial of the way across, -1 to 1, with the ends weighing more."""
    t = (np.asarray(x) - mid) / half; return np.polynomial.polynomial.polyfit(t, y, at, w=1 + 2 * (np.abs(t) > .85))

def mirror(Q, big, side):
    """One half of the face was painted badly: eye, nose and cheek of the good half take its place."""
    import cv2
    axis = np.array([Q[i] for i in (168, 6, 197, 195, 4, 2, 13, 17, 152)]); m = np.polyfit(axis[:, 1], axis[:, 0], 1); y, x = (np.mgrid[0:PATCH, 0:PATCH] + .5) / PATCH; mid = m[0] * y + m[1]; bad = (x - mid) * (1 if side else -1)
    sx = (2 * mid - x) * PATCH - .5; sy = (y - 2 * (x - mid) * m[0]) * PATCH - .5; flip = cv2.remap(big, sx.astype(np.float32), sy.astype(np.float32), cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    half = np.abs(Q[33, 0] - np.polyval(m, Q[33, 1])); mask = np.clip((bad + .004) / .02, 0, 1) * np.clip((half + .035 - bad) / .03, 0, 1) * np.clip((y - Q[BROWS["L"], 1].min() + .05) / .04, 0, 1) * np.clip((Q[13, 1] - .035 - y) / .03, 0, 1)
    out = big * (1 - mask[..., None]) + flip * mask[..., None]; new = Q.copy()
    for a, b in ((EYES["R"], EYES["L"]),):
        for r, l in zip(a, b):
            src, dst = (l[::-1], r) if side == 0 else (r[::-1], l)
            p = Q[src]; far = p[:, 0] - np.polyval(m, p[:, 1]); new[dst] = np.column_stack([p[:, 0] - 2 * far, p[:, 1] - 2 * far * m[0]])
    r, l = ((BROWS["R"], BROWS["L"]) if side == 0 else (BROWS["L"], BROWS["R"])); new[r, 1] = Q[l, 1]
    both = np.clip((half + .035 - np.abs(bad)) / .03, 0, 1) * np.clip((y - Q[BROWS["L"], 1].min() + .05) / .04, 0, 1) * np.clip((Q[13, 1] - .035 - y) / .03, 0, 1)
    return new, np.clip(out, 0, 255).astype(np.uint8), both

def lay(name):
    P = np.array(json.loads(STORE.read_text())[name]); eyes = np.array(EYES["R"] + EYES["L"]).ravel(); brow = P[BROWS["R"] + BROWS["L"]]; chin = P[152]
    lo = np.array([P[eyes, 0].min() - .010, chin[1] - .004]); hi = np.array([P[eyes, 0].max() + .010, brow[:, 1].max() + .010]); side = (hi - lo).max(); mid = (lo[0] + hi[0]) / 2; box = [mid + side / 2, hi[1], side, side]
    into = lambda q: np.column_stack([(box[0] - np.asarray(q)[..., 0]) / side, (box[1] - np.asarray(q)[..., 1]) / side]); Q = into(P)
    big, depth, h, d = front(name, box, PATCH, 2); own = OWN.get(name, {}); shape = []; mended = np.zeros((PATCH, PATCH))
    if "mirror" in own: Q, big, mended = mirror(Q, big, own["mirror"])
    for k in "RL":
        up, low = (Q[i] for i in EYES[k]); a, b = up[0], up[-1]; m, half = (a[0] + b[0]) / 2, (b[0] - a[0]) / 2; b_y = Q[BROWS[k], 1]; open_ = (low[:, 1] - up[:, 1]).max()
        room = up[4, 1] - np.sort(b_y)[5]; shape += [[m, half, max(room * own.get("lid", .60), open_ * .35) * (-1 if "below" in own else 1), open_ * .9], curve(up[:, 0], up[:, 1], m, half), curve(low[:, 0], low[:, 1], m, half)]
        browY = float(np.median(b_y)); shape += [[m, browY, max(room, .02), open_]]
    up, low = Q[INNER[0]], Q[INNER[1]].copy(); m, half = (up[0, 0] + up[-1, 0]) / 2, (up[-1, 0] - up[0, 0]) / 2; gap = (low[:, 1] - up[:, 1]).max(); shut = gap < .022 or "shut" in own
    if shut:  # the line between closed lips is the darkest one near the marks
        grey = big.astype(float).mean(2); line = (up[:, 1] + low[:, 1]) / 2; found = []
        for x, y in zip(up[:, 0], line):
            c = int(np.clip(x * PATCH, 1, PATCH - 2)); r = np.arange(int((y - .02) * PATCH), int((y + .02) * PATCH) + 1); g = grey[r][:, c - 1:c + 2].mean(1) + 900 * ((r + .5) / PATCH - y) ** 2 * 60; found.append((r[g.argmin()] + .5) / PATCH)
        up[:, 1] = low[:, 1] = found
    lips = Q[OUTER[1]][5, 1]; nose = Q[2, 1]; shape += [[m, half, Q[152, 1], nose], curve(up[:, 0], up[:, 1], m, half), curve(low[:, 0], low[:, 1], m, half), [float(shut), lips, gap, own.get("mouth", 1.0)]]
    v, n = d["v"], d["n"]; q = into(np.column_stack([v[:, 2], v[:, 1]])); inside = (np.abs(q - .5) < .5).all(1); px = (np.clip(q, 0, .999) * PATCH).astype(int)
    seen = np.zeros(len(v)); near = v[:, 0]; best = np.max([depth[np.clip(px[:, 1] + i, 0, PATCH - 1), np.clip(px[:, 0] + j, 0, PATCH - 1)] for i in (-1, 0, 1) for j in (-1, 0, 1)], 0); worst = np.sort([depth[np.clip(px[:, 1] + i, 0, PATCH - 1), np.clip(px[:, 0] + j, 0, PATCH - 1)] for i in (-1, 0, 1) for j in (-1, 0, 1)], 0)[4]
    seen[inside & (n[:, 0] > -.2) & (near > worst - .012)] = 1   # a strand of hair in front may move with the lid
    head = h["joints"]["Head"]; tip = near[(np.abs(q[:, 0] - Q[152, 0]) < .05) & (np.abs(q[:, 1] - Q[152, 1]) < .05)].max(); lipY = np.polynomial.polynomial.polyval(np.clip((q[:, 0] - m) / half, -1, 1), shape[-2])
    s = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    jaw = s(lipY + .01, Q[152, 1] - .06, q[:, 1]) * (1 - s(Q[152, 1] + .06, Q[152, 1] + .30, q[:, 1])) * s(head[0], tip, near) * (1 - s(half * 2.2, half * 3.2, np.abs(q[:, 0] - m)))
    ids = h["names"].index("Head"); jaw *= np.where(d["j"] == ids, d["w"], 0).sum(1); jaw /= jaw.max()
    fix = np.where(inside & (near > worst - .02), mended[px[:, 1], px[:, 0]], 0)
    q[(np.abs(q - .5) > 2).any(1)] = 0; import io; picture = io.BytesIO(); Image.fromarray(big).save(picture, "WEBP", quality=88, method=6); picture = picture.getvalue()
    look = lambda i: [float(depth[int(np.clip(Q[i, 1], .01, .99) * PATCH), int(np.clip(Q[i, 0], .01, .99) * PATCH)]), float(P[i, 1]), float(P[i, 0])]; marks = [look(152), look(13), look(4), look(168), look(9)]   # chin, mouth, nose, between the eyes, brow: a hand on the face goes there
    marks[2][0] = marks[1][0]  # not the tip of the nose
    head = json.dumps(dict(marks=marks, shape=np.array(shape, float).round(5).tolist(), picture=len(picture), points=len(v), across=float(side))).encode()
    (ROOT / f"face_{name}.bin").write_bytes(struct.pack("<I", len(head)) + head + q.astype("<f4").tobytes() + np.column_stack([seen, jaw, fix]).astype("<f4").tobytes() + picture)
    print(f"{name:8s} side {side:.4f}, mouth {'shut' if shut else 'open %.3f' % gap}, lid room {shape[0][2]:.3f} {shape[4][2]:.3f}, eye {shape[3][3]:.3f}, {int(seen.sum())} points seen, picture {len(picture) // 1024} KB")

# lid: how much of the skin between lashes and brow comes down in a blink (less where glasses begin); mouth: how far it opens
# shut: the lips in the picture are closed, whatever the marks say; below: the lid takes its colour from below the eye; mirror: this half of the picture (0 the person's right) is taken from the other
OWN = {"nadia": {"below": 1, "shut": 1}, "dario": {"below": 1}, "lena": {"mirror": 0, "shut": 1}}

def everyone(): return sorted(p.stem[6:] for p in ROOT.glob("whole_*.bin"))

if __name__ == "__main__":
    names = sys.argv[2:] or everyone()
    if sys.argv[1] == "find": find(names)
    else: [globals()[sys.argv[1]](n) for n in names]
