#!/usr/bin/env python3
"""Second bodies (0.7.2): the generated proportions stay, the skeleton follows them.

python tools/people_body2.py   (folders: PEOPLE_SOURCE, see people_fit.py)
The first bodies were bent to the measures of the Studio skeletons and lost their
proportions. Here the shared body surface is laid on the new masters; joints are
the ones measured on them (NEW), only the directions of the limbs in the modelled
pose are those of the Studio skeleton, so every clip still fits.
build/body2_<who>.npz: v new places of the shared points, j joints, head: s, offset.
"""
import sys
from pathlib import Path
import numpy as np, trimesh
sys.path.insert(0, str(Path(__file__).parent))
from fit_garment import load, nearest, AVATARS
from people_fit import SOURCE, wrap, weld
from people_paint import ease
import people_build as PB

SIZE = {"female": .957, "male": .9555}  # heights in model units: 1.74 m and 1.83 m
# Joints of the right side and the middle, measured on the masters at that height.
NEW = {
    "female": dict(Hips=(-.014, .520, 0), Spine=(-.012, .562, 0), Spine1=(-.004, .625, 0), Spine2=(-.004, .685, 0), Neck=(-.024, .800, 0), Head=(-.012, .846, 0), HeadTop_End=(.010, .957, 0),
        RightShoulder=(-.024, .776, .018), RightArm=(-.030, .776, .086), RightForeArm=(-.034, .771, .229), RightHand=(-.036, .773, .350), RightUpLeg=(-.014, .492, .045), RightLeg=(-.012, .282, .039), RightFoot=(-.028, .062, .030), RightToeBase=(.032, .018, .036)),
    "male": dict(Hips=(-.010, .512, 0), Spine=(-.004, .562, 0), Spine1=(-.002, .625, 0), Spine2=(-.010, .690, 0), Neck=(-.026, .795, 0), Head=(-.010, .842, 0), HeadTop_End=(.012, .9555, 0),
        RightShoulder=(-.026, .772, .030), RightArm=(-.032, .770, .100), RightForeArm=(-.034, .765, .240), RightHand=(-.026, .766, .362), RightUpLeg=(-.008, .484, .046), RightLeg=(-.002, .272, .057), RightFoot=(-.032, .064, .064), RightToeBase=(.036, .018, .080))}
CHAIN = {"Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Hips": "Spine", "Neck": "Head", "RightShoulder": "RightArm", "RightArm": "RightForeArm", "RightForeArm": "RightHand", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot", "RightFoot": "RightToeBase"}
SLIM = {"female": dict(UpLeg=.86, Leg=.72, Foot=.80, Arm=.88, ForeArm=.86, Hand=.90, Spine2=.92, Spine1=.95, Hips=1.0), "male": dict(UpLeg=.92, Leg=.82, Foot=.90, Arm=1.0, ForeArm=.92, Hand=1.0, Spine2=1.0, Spine1=1.0, Hips=1.0)}

# A little flattery: (along the bone, across it). Shoulders carry the arms closer to the trunk.
STYLE = {"female": dict(UpLeg=(1.19, .95), Leg=(1.21, .93), Foot=(.94, .90), Hips=(1.0, 1.0), Spine=(.93, .83), Spine1=(.93, .84), Spine2=(.95, .98), Shoulder=(.95, .95), Arm=(.98, .80), ForeArm=(.98, .85), Hand=(.92, .90), head=.950),
         "male": dict(UpLeg=(1.15, .96), Leg=(1.16, .93), Foot=(.96, .93), Hips=(1.0, .88), Spine=(.94, .84), Spine1=(.94, .90), Spine2=(.96, .97), Shoulder=(.94, .92), Arm=(.98, .88), ForeArm=(.98, .92), Hand=(.95, .93), head=.930)}
DROP = {"female": .007, "male": .013}  # relaxed shoulders

def turn(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v, c = np.cross(a, b), a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)

def joints(who):
    s = load(AVATARS / f"{who}-avatar-mobile.glb"); g = s["g"]; names = [g.j["nodes"][i]["name"].split(":")[-1] for i in g.j["skins"][0]["joints"]]; J = np.linalg.inv(g.acc(g.j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]; return names, J.astype(float), g

def main():
    work = SOURCE / "build"; b = dict(np.load(work / "body_uv.npz")); h = dict(np.load(work / "heads_uv.npz")); nb = len(b["female"]); weld_ = np.arange(len(h["v_asi"])) + nb; ring_b = b["neck"][h["neck"]]; ring_h = h["r_neck"]; weld_[ring_h] = ring_b; f_all = np.vstack([b["f"], weld_[h["f"]]])
    for who, head, file in (("female", "asi", "woman2"), ("male", "base", "man2")):
        names, J, g = joints(who); id = {n: i for i, n in enumerate(names)}; old, H = b[who].astype(float), h["v_" + head].astype(float); sj, sw, _, _ = PB.skin(who, np.vstack([old, H]), f_all, ring_b); W = np.zeros((nb, len(names))); np.add.at(W, (np.arange(nb)[:, None], sj[:nb]), sw[:nb])
        m = load(SOURCE / "raw" / f"dec_{file}.glb"); v, f, _ = weld(m["v"], m["f"]); v = v * SIZE[who] / np.ptp(v[:, 1]); v[:, 1] -= v[:, 1].min(); solid = trimesh.Trimesh(v, f, process=False)
        new = {k: np.array(p, float) for k, p in NEW[who].items()}; new |= {k.replace("Right", "Left"): p * [1, 1, -1] for k, p in new.items() if k.startswith("Right")}; chain = CHAIN | {a.replace("Right", "Left"): c.replace("Right", "Left") for a, c in CHAIN.items()}
        # 1. a first guess: every old segment goes onto its new one
        R, T, Jn = np.tile(np.eye(3), (len(names), 1, 1)), np.zeros((len(names), 3)), J.copy()
        parent = {c: i for i, n in enumerate(g.j["skins"][0]["joints"]) for c in [names.index(g.j["nodes"][k]["name"].split(":")[-1]) for k in g.j["nodes"][n].get("children", []) if g.j["nodes"][k]["name"].split(":")[-1] in id]}
        order = []
        while len(order) < len(names): order += [i for i in range(len(names)) if i not in order and (i not in parent or parent[i] in order)]
        for i in order:
            n = names[i]; part = n.replace("Right", "").replace("Left", ""); slim = SLIM[who].get("Hand" if part.startswith("Hand") else "Foot" if part.startswith("Toe") else part, 1.0)
            if n in chain:
                a, c = J[id[n]], J[id[chain[n]]]; d, e = c - a, new[chain[n]] - new[n]; u = d / np.linalg.norm(d); A = turn(d, e) @ (slim * (np.eye(3) - np.outer(u, u)) + np.linalg.norm(e) / np.linalg.norm(d) * np.outer(u, u)); Jn[i] = new[n]
            elif n in new and part in ("Hand", "Head"): A = np.eye(3) * slim; Jn[i] = new[n]
            else: A = R[parent[i]] if i in parent else np.eye(3); A = A if part.startswith("Hand") else np.eye(3) * slim; Jn[i] = new[n] if n in new else J[i] if i not in parent else Jn[parent[i]] + (R[parent[i]] @ (J[i] - J[parent[i]]))
            R[i] = A; T[i] = Jn[i] - A @ J[i]
        x = np.einsum("vb,bij,vj->vi", W, R, old) + W @ T
        # the head keeps its shape: one size and one place
        ring = H[ring_h]; s = (SIZE[who] - .818 * (SIZE[who] / .957)) / (H[:, 1].max() - ring[:, 1].mean()); y = SIZE[who] - s * (H[:, 1].max() - ring[:, 1].mean()); near = v[(np.abs(v[:, 1] - y + .004) < .003) & (np.abs(v[:, 2]) < .012)]; cx = (np.percentile(near[:, 0], 2) + np.percentile(near[:, 0], 98)) / 2; off = np.array([cx, y, 0]) - s * ring.mean(0) * [1, 1, 0]; put = lambda p: p * s + off
        print(who, "head size %.3f, neck at %.3f, middle %.3f" % (s, y, cx), "neck width old %.3f new %.3f" % (np.ptp(ring[:, 2]) * s, np.ptp(v[np.abs(v[:, 1] - y) < .003][:, 2])))
        # 2. onto the surface; the hands follow their neighbours, the neck ring sits on the head
        hand = np.abs(old[:, 2]) > np.abs(J[id["RightHand"]][2]) + .010; z = wrap(x, b["f"], solid, fixed=(ring_b, put(H[ring_h])), skip=hand); p, dist, _ = nearest(solid, z[~hand]); print("  distance to the master: mean %.4f, worst %.4f" % (dist.mean(), dist.max()))
        # The master wears a crumpled shirt and shorts: the trunk below them is smooth.
        import scipy.sparse as sp; from people_fit import laplacian
        L = laplacian(nb, b["f"]); near_ = ease((z[:, 1] - .33) / .03) * ease((SIZE[who] * .83 - z[:, 1]) / .03) * ease((.125 - np.abs(z[:, 2])) / .02); near_[ring_b] = 0
        for k in range(24): z = z - (.5 if k % 2 == 0 else -.52) * near_[:, None] * (L @ z)
        # 3. limbs back into the directions of the skeleton's modelled pose
        G, Jp = np.tile(np.eye(3), (len(names), 1, 1)), Jn.copy()
        for i in order:
            n = names[i]; q = parent.get(i); Jp[i] = Jn[i] if q is None else Jp[q] + G[q] @ (Jn[i] - Jn[q]); limb = n in chain and ("Right" in n or "Left" in n); G[i] = turn(Jn[id[chain[n]]] - Jn[i], J[id[chain[n]]] - J[i]) if limb else (G[q] if q is not None and names[i].replace("Right", "").replace("Left", "").startswith(("Hand", "Toe")) and False else np.eye(3))
        w = np.einsum("vb,bij,vbj->vi", W, G, z[:, None] - Jn[None]) + W @ Jp; low = w[:, 1].min(); print("  soles at %.4f" % low); w[:, 1] -= low; Jp[:, 1] -= low; off[1] -= low
        # 4. the flattery, bone by bone
        B, Js, q_ = np.tile(np.eye(3), (len(names), 1, 1)), Jp.copy(), STYLE[who]
        for i in order:
            n = names[i]; part = n.replace("Right", "").replace("Left", ""); q = parent.get(i)
            if q is not None: Js[i] = Js[q] + B[q] @ (Jp[i] - Jp[q]) - (np.array([0, DROP[who], 0]) if part == "Arm" else 0)
            if part.startswith("Hand"): B[i] = np.eye(3) * q_["Hand"][0]
            elif part.startswith("Toe"): B[i] = B[q]
            elif part in q_ and n in chain: u = Jp[id[chain[n]]] - Jp[i]; u = u * [1, 1, 0 if part.startswith(("Spine", "Hips")) else 1]; u /= np.linalg.norm(u); u = np.array([0, 1., 0]) if part.startswith(("Spine", "Hips")) else u; a, c = q_[part]; B[i] = c * (np.eye(3) - np.outer(u, u)) + a * np.outer(u, u)
            if part == "Foot": B[i] = np.diag([q_["Foot"][0], 1, q_["Foot"][1]])
        w = np.einsum("vb,bij,vbj->vi", W, B, w[:, None] - Jp[None]) + W @ Js; low = w[:, 1].min(); w[:, 1] -= low; Js[:, 1] -= low; Jp = Js; ring_at = w[ring_b].mean(0); s *= q_["head"]; off = np.array([ring_at[0], ring_at[1], 0]) - s * ring.mean(0) * [1, 1, 0]
        gap = H[ring_h] * s + off - w[ring_b]; tree_ = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree(w[ring_b]); r_, k_ = tree_.query(w); w = w + gap[k_] * ease(1 - r_ / .035)[:, None]; Jp[id["Head"]] = J[id["Head"]] * s + off; Jp[id["HeadTop_End"]] = J[id["HeadTop_End"]] * s + off
        top = (H * s + off)[:, 1].max(); k = SIZE[who] / top; w *= k; Jp = Jp * k; s *= k; off = off * k; print("  crotch and size: hip joint %.3f of %.3f" % (Jp[id["RightUpLeg"]][1], SIZE[who]))
        keep = ease((w[:, 1] - w[ring_b][:, 1].mean() + .02) / .02) * (np.abs(w[:, 2]) < .07); w[ring_b] = H[ring_h] * s + off
        np.savez(work / f"body2_{who}.npz", old=old, v=w, f=b["f"], j_old=J, j=Jp, names=names, head=np.r_[s, off], w=W, flat=z); trimesh.Trimesh(np.vstack([w, H * s + off]), f_all, process=False).export(f"/tmp/bodies/view_new_{who}.glb"); print("  joints", {n: Jp[id[n]].round(3).tolist() for n in ("Hips", "RightUpLeg", "RightLeg", "RightFoot", "RightArm", "RightHand", "Head")})

def drape(d, p, full=False):
    """Long hair: goes with the head, then lies on shoulders and arms as they hang."""
    from scipy.spatial import cKDTree
    names = d["names"].tolist(); s, off = d["head"][0], d["head"][1:]; q = p * s + off; body = d["v"].copy()
    for side, sign in (("Left", -1), ("Right", 1)):
        w = d["w"][:, [i for i, n in enumerate(names) if n.startswith(side) and ("Arm" in n or "Hand" in n)]].sum(1)[:, None]; c = d["j"][names.index(side + "Arm")]; a = np.radians(74) * w[:, 0] * sign; r = body - c
        body = np.column_stack([r[:, 0], r[:, 1] * np.cos(a) - r[:, 2] * np.sin(a), r[:, 1] * np.sin(a) + r[:, 2] * np.cos(a)]) + c
    low = ease((d["j"][names.index("Neck")][1] + .012 - q[:, 1]) / .03); skin = trimesh.Trimesh(body, d["f"], process=False); tree = cKDTree(q); r, near = tree.query(q, 90 if full else 24); w = np.exp(-(r / (.024 if full else .009)) ** 2); w /= w.sum(1, keepdims=True); start = q.copy()
    wide = np.abs(q[:, 2]); limit = d["j"][names.index("RightArm")][2] - .028; q[:, 2] = np.sign(q[:, 2]) * np.where(wide > limit, limit + (wide - limit) * (1 - (.25 if full else .65) * low), wide)
    normals = trimesh.Trimesh(body, d["f"], process=False).vertex_normals
    for step in range(14):
        on, far, tri = nearest(skin, q, 12); m = skin.face_normals[tri]; side = np.einsum("ij,ij->i", q - on, m); need = np.clip(.012 - side, 0, None) * (far < .06) * low
        push = m * need[:, None]; soft = (push[near] * w[..., None]).sum(1); q = q + (.5 * push + .5 * soft if step > 8 and not full else soft * (1.6 if full else 1))
    print("   hair: moved at most %.3f, still inside %d of %d" % (np.linalg.norm(q - start, axis=1).max(), ((np.einsum("ij,ij->i", q - on, m) < .002) & (low > .5)).sum(), len(q))); return q - p

def clothes():
    """Every point of the clothes goes the way the skin beneath it goes."""
    import json
    from scipy.spatial import cKDTree
    work = SOURCE / "build"
    for who in ("female", "male"):
        d = np.load(work / f"body2_{who}.npz"); old, new = d["old"], d["v"]; way = new - old; meta = json.loads((work / f"points_{who}.json").read_text()); P = np.fromfile(work / f"points_{who}.bin", np.float32).reshape(-1, 3).astype(float); tree = cKDTree(old); out, at = [], 0; skin_ = trimesh.Trimesh(old, d["f"], process=False); names_ = d["names"].tolist()
        for name, n in zip(meta["names"], meta["sizes"]):
            p = P[at:at + n]; at += n
            if name.startswith("hair:"): out.append(drape(d, p, name == "hair:glam").astype(np.float16)); continue
            if name == "body": q = way[tree.query(p)[1]]
            else: r, k = tree.query(p, 40); w = 1 / (r + .004) ** 2 * ease((r[:, -1:] * 1.05 - r) / (r[:, -1:] * .5)); q = (way[k] * w[..., None]).sum(1) / w.sum(1, keepdims=True)
            if name in meta["tops"]:
                # The clothes were cut for the stocky body: loose cloth comes in to a bit over half of its room,
                # and the last centimetres above the trousers go a hair outwards, so nothing shows through.
                near, far, t = nearest(skin_, p, 24); room = p - near; hip = d["j_old"][names_.index("RightUpLeg")][1]; much = np.clip(far - .007, 0, None); floor = .007 + .008 * ease((hip + .065 - p[:, 1]) / .05); much = np.clip(far - floor, 0, None); new_far = floor + much * (.50 if name in meta["shut"] else .78); k = np.where(far > floor, new_far / np.maximum(far, 1e-6), 1.0); fade = ease((.075 - far) / .02); q = q + room * ((k - 1) * fade)[:, None]
                low = ease((hip + .075 - p[:, 1]) / .03) * (np.abs(p[:, 2]) < .16); away = (p + q - [-.012, 0, 0]) * [1, 0, 1]; q = q + away / np.maximum(np.linalg.norm(away, axis=1, keepdims=True), 1e-6) * (.0040 * low)[:, None]
            out.append(q.astype(np.float16))
        np.vstack(out).tofile(work / f"shape_{who}.bin"); (work / f"shape_{who}.json").write_text(json.dumps(dict(names=meta["names"], sizes=meta["sizes"], head=d["head"].tolist(), joints={n: d["j"][i].tolist() for i, n in enumerate(d["names"].tolist())}))); print(who, len(out), "meshes, widest way %.3f" % np.abs(np.vstack(out)).max())

if __name__ == "__main__": (clothes if "clothes" in sys.argv else main)()
