"""Кейв-Дипси Титан (2_6_4) - premium Supreme Legend builder.

    blender --background --factory-startup --python tools/blender/legends/build_cave_dipsy.py -- <out.glb> [--renders <dir>]

Canon: assets/art/cave_dipsy.jpg. A broad heavy TITAN in a wide crouched battle stance:
  - green plush fur with crisp brown spots (conformal fur2 decals snapped via BVH) and dark brown
    gloves/boots on forearms, paws, shins and feet (Col.R -> fur2)
  - lush wild wavy green hair with bold crimson-red streak strands (whole strands Col.R = 1 -> hair2)
    curling around the face, billowing past the shoulders and sweeping between the splayed legs
  - jaunty tilted cow-print top hat (bandage white crown/brim + dark conformal cow patches), thick
    curved ridged bull horns hugging the crown, and a glowing green trefoil cross antenna (ant_1/ant_2)
  - bat-like torn glowing wings: wide razor upper tip + scalloped jagged lobes + torn holes, with a
    seam-free pitch-black flame-burst inner panel (wing slot) inside the glowing neon-green membrane
  - wide flaring fan-shaped purple tattered cape (fully visible in front view with ripped holes &
    ragged hem), sweeping gold trim along front edges and high flared collar, gold clasps & double chain
  - thick glowing crimson claws on hands and feet, red heart palm pads, metal belly-screen bezel
    re-skinned to match the torso bones so the screen never clips when bending
  - heavy titan clips: wide crouched stance across all clips, slow weighty idle, dramatic two-handed
    overhead slam attack, heavy stomp intro, twin-fist quake ult_release.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import legend_base as lb  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

SLUG = "cave_dipsy"
# Preview colours calibrated to scripts/legend_3d.gd PALETTES["cave_dipsy"] (Godot recolours by slot).
COLORS = {
    "fur": "#469e40", "fur2": "#593820", "hair": "#42bd47", "hair2": "#cc2d35", "skin": "#c2a296",
    "face": "#c2a296", "pad": "#ff2454", "eye": "#cc3bff", "screen": "#b81d33", "dark": "#1f1824",
    "gold": "#e8ba3c", "accent": "#38ff7a", "glow": "#5eff96", "cape": "#5e3099", "cape2": "#381a63",
    "wing": "#0d0c12", "wing2": "#33ff77", "membrane": "#26e86c", "bandage": "#ebe8e0", "metal": "#7c7088",
    "crystal": "#33ff7a", "pumpkin": "#ff6624", "claw": "#ff2452", "halo": "#5eff96",
}

# Broad, heavy pear-shaped titan proportions
P = lb.params(
    stance="titan", motion=0.88,
    head_z=1.01, head_r=(0.276, 0.25, 0.246),
    torso_z=0.505, torso_r=(0.288, 0.246, 0.315), belly=0.35,
    hip_z=0.345, leg_x=0.208, leg_r=0.118, foot_r=(0.134, 0.176, 0.078),
    shoulder=(0.268, -0.01, 0.725), elbow=(0.458, -0.055, 0.58), wrist=(0.562, -0.115, 0.44),
    arm_r=0.095, hand_r=0.118,
    ear_base=(0.205, 0.02, 1.055), ear_tip=(0.465, 0.048, 1.29), ear_w=0.122,
    tail=[(0.0, 0.21, 0.33), (0.0, 0.31, 0.29), (0.0, 0.37, 0.22), (0.0, 0.4, 0.14)], tail_r=0.052,
    face_rx=0.208, face_rz=0.164, face_dz=-0.03,
    screen_w=0.276, screen_h=0.192, screen_z=0.505,
)
HC = Vector((0.0, 0.0, P["head_z"]))
CROWN = P["head_z"] + P["head_r"][2]
HAT_BASE = Vector((-0.016, 0.012, CROWN - 0.014))
HAT_TILT = Matrix.Rotation(math.radians(-10.0), 3, "Y")
HAT_H = 0.28

# Wing frame: sweeps wide & diagonally up-outward (bat/dragon silhouette matching canon art)
WROOT = Vector((0.14, 0.22, 0.865))
W_OUT = Vector((math.cos(math.radians(14.0)), math.sin(math.radians(14.0)), 0.0))
W_A0, W_A1 = -28.0, 64.0
rng = random.Random(264)


def mirror(p):
    return (-p[0], p[1], p[2])


def hat_pt(x, y, z):
    return HAT_BASE + HAT_TILT @ Vector((x, y, z))


def hat_dir(x, y, z):
    return (HAT_TILT @ Vector((x, y, z))).normalized()


def wing_pt(sign, r, a_deg):
    a = math.radians(a_deg)
    out = Vector((W_OUT.x * sign, W_OUT.y, 0.0))
    root = Vector((WROOT.x * sign, WROOT.y, WROOT.z))
    return root + out * (r * math.cos(a)) + Vector((0.0, 0.0, r * math.sin(a))) + Vector((0.0, 0.09 * r * r, 0.0))


def catmull(points, n):
    pts = [Vector(p) for p in points]
    out = []
    segs = len(pts) - 1
    for i in range(n):
        u = i / (n - 1) * segs
        k = min(int(u), segs - 1)
        t = u - k
        p0, p1, p2, p3 = pts[max(0, k - 1)], pts[k], pts[k + 1], pts[min(segs, k + 2)]
        t2, t3 = t * t, t * t * t
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return out


def rig_extra():
    """Refit contract chains (wings, cape, side hair, antenna) to the broad titan silhouette."""
    extra = {}
    chain = [wing_pt(1.0, r, 35.0) for r in (0.04, 0.38, 0.74, 1.1)]
    cz = P["shoulder"][2] + 0.06
    hz, hx = P["head_z"], P["head_r"][0] * 0.98
    for s, f in (("l", lambda p: tuple(p)), ("r", mirror)):
        for k in range(3):
            extra["wing_%s_%d" % (s, k + 1)] = (f(chain[k]), f(chain[k + 1]), "chest" if k == 0 else "wing_%s_%d" % (s, k), True)
        cp = [(0.26, 0.16, cz), (0.46, 0.18, cz - 0.24), (0.66, 0.16, cz - 0.48), (0.85, 0.12, cz - 0.72)]
        hp = [(hx, -0.02, hz + 0.02), (hx + 0.1, 0.0, hz - 0.2), (hx + 0.18, 0.03, hz - 0.4), (hx + 0.24, 0.05, hz - 0.56)]
        for k in range(3):
            extra["cape_%s_%d" % (s, k + 1)] = (f(cp[k]), f(cp[k + 1]), "chest" if k == 0 else "cape_%s_%d" % (s, k), True)
            extra["hair_%s_%d" % (s, k + 1)] = (f(hp[k]), f(hp[k + 1]), "head" if k == 0 else "hair_%s_%d" % (s, k), True)
    cc = [(0.0, 0.28, cz + 0.01), (0.0, 0.36, cz - 0.24), (0.0, 0.44, cz - 0.48), (0.0, 0.50, cz - 0.72)]
    for k in range(3):
        extra["cape_c_%d" % (k + 1)] = (cc[k], cc[k + 1], "chest" if k == 0 else "cape_c_%d" % k, True)
    a0 = hat_pt(0.0, 0.0, HAT_H + 0.015)
    a1 = a0 + Vector((0.0, 0.0, 0.09))
    a2 = a1 + Vector((0.0, 0.0, 0.13))
    extra["ant_1"] = (tuple(a0), tuple(a1), "head", True)
    extra["ant_2"] = (tuple(a1), tuple(a2), "ant_1", True)
    return extra


# ---------------------------------------------------------------------------------------------
# Generic geometry & skinning helpers
# ---------------------------------------------------------------------------------------------
def grid_slab(mb, nu, nv, pos, nrm, thick, keep, slot_of, bones, mask=None, power=3.0):
    """Closed slab over a nu x nv grid; kept cells get front/back faces, exposed edges get walls."""
    bm = mb.bm
    cache = {}

    def vert(i, j, side):
        key = (i, j, side)
        if key not in cache:
            cache[key] = bm.verts.new(pos(i, j) + nrm(i, j) * (thick * 0.5 * side))
        return cache[key]

    kept = {(i, j) for j in range(nv - 1) for i in range(nu - 1) if keep(i, j)}
    v0 = mb.begin()
    for i, j in sorted(kept, key=lambda c: (c[1], c[0])):
        quad = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        bm.faces.new([vert(a, b, 1) for a, b in quad]).material_index = mb.slot(slot_of(i, j, True))
        bm.faces.new([vert(a, b, -1) for a, b in reversed(quad)]).material_index = mb.slot(slot_of(i, j, False))
        for (di, dj), (a, b) in (((0, -1), (quad[0], quad[1])), ((1, 0), (quad[1], quad[2])),
                                 ((0, 1), (quad[2], quad[3])), ((-1, 0), (quad[3], quad[0]))):
            if (i + di, j + dj) in kept:
                continue
            bm.faces.new((vert(b[0], b[1], 1), vert(a[0], a[1], 1), vert(a[0], a[1], -1), vert(b[0], b[1], -1))).material_index = \
                mb.slot(slot_of(i, j, True))
    mb.end(v0, bones, mask=mask, power=power)


def shell(mb, center, radii, slot, keep, segs=22, rings=13):
    """Partial ellipsoid keeping only faces passing keep(center)."""
    bm = mb.bm
    mi = mb.slot(slot)
    cx, cy, cz = center
    cache = {}

    def co(r, s):
        if r == 0:
            return Vector((cx, cy, cz + radii[2]))
        if r == rings:
            return Vector((cx, cy, cz - radii[2]))
        phi = math.pi * r / rings
        th = 2.0 * math.pi * (s % segs) / segs
        return Vector((cx + math.cos(th) * math.sin(phi) * radii[0], cy + math.sin(th) * math.sin(phi) * radii[1],
                       cz + math.cos(phi) * radii[2]))

    def vert(r, s):
        key = (r, 0 if r in (0, rings) else s % segs)
        if key not in cache:
            cache[key] = bm.verts.new(co(r, s))
        return cache[key]

    for r in range(rings):
        for s in range(segs):
            if r == 0:
                ids = [(0, 0), (1, s + 1), (1, s)]
            elif r == rings - 1:
                ids = [(r, s), (r, s + 1), (rings, 0)]
            else:
                ids = [(r, s), (r, s + 1), (r + 1, s + 1), (r + 1, s)]
            c = sum((co(a, b) for a, b in ids), Vector()) / len(ids)
            if keep(c):
                bm.faces.new([vert(a, b) for a, b in ids]).material_index = mi


def body_tree(mb):
    bm = mb.bm.copy()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def decal(mb, tree, near, radius, slot, seed, lift=0.0046, thick=0.0085, n=8, wobble=0.24):
    """Crisp organic spot snapped cleanly above the body facets via BVH (zero facet poke-through)."""
    loc, nrm, _i, _d = tree.find_nearest(Vector(near))
    if loc is None:
        return
    t1 = nrm.orthogonal().normalized()
    t2 = nrm.cross(t1).normalized()
    r = random.Random(seed)
    ph = [r.uniform(0.0, math.tau) for _ in range(3)]
    bm = mb.bm
    mi = mb.slot(slot)
    rings_top, rings_bot = [], []
    for f, ef in ((0.55, 0.92), (1.0, 0.72)):
        top, bot = [], []
        for k in range(n):
            a = math.tau * k / n
            w = 1.0 + wobble * math.sin(2 * a + ph[0]) + wobble * 0.55 * math.sin(3 * a + ph[1]) + wobble * 0.25 * math.sin(5 * a + ph[2])
            p = loc + (t1 * math.cos(a) + t2 * math.sin(a)) * radius * f * w
            q, qn, _qi, _qd = tree.find_nearest(p)
            if q is None:
                q, qn = p, nrm
            top.append(bm.verts.new(q + qn * (lift * ef)))
            bot.append(bm.verts.new(q - qn * (thick - lift)))
        rings_top.append(top)
        rings_bot.append(bot)
    ct = bm.verts.new(loc + nrm * (lift + 0.0008))
    cb = bm.verts.new(loc - nrm * (thick - lift))
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((ct, rings_top[0][k], rings_top[0][kn])).material_index = mi
        bm.faces.new((rings_top[0][k], rings_top[1][k], rings_top[1][kn], rings_top[0][kn])).material_index = mi
        bm.faces.new((rings_top[1][kn], rings_top[1][k], rings_bot[1][k], rings_bot[1][kn])).material_index = mi
        bm.faces.new((cb, rings_bot[1][kn], rings_bot[1][k])).material_index = mi


def strand(mb, ctrl, r0, slot, bones, n=8, flat=0.46, tip=0.006, power=4.0, segs=6, wave=0.0, phase=0.0,
           red=False, taper=1.75):
    """Lush plush wavy hair lock; higher taper keeps mid-body thick & curly until the pointed tip."""
    pts = catmull(ctrl, n)
    if wave:
        axis = (pts[-1] - pts[0]).normalized()
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * 2.5) * (0.22 + 0.78 * t))
    radii = [max(tip, r0 * (1.0 - (i / (n - 1)) ** taper)) for i in range(n)]
    up = (pts[0] - HC).normalized()

    def mask(co, i, total):
        t = min(n - 1, i // max(1, segs)) / max(1, n - 1)
        return (1.0 if red else 0.0, 0.0, 0.25 * (1.0 - t))

    v0 = mb.begin()
    lb.sweep(mb, pts, radii, slot, segs=segs, flat=flat, caps=(False, True), up=up)
    mb.end(v0, bones, mask=mask, power=power)


def claw(mb, base, direction, curl, length, r0, n=5):
    """Thick curved glowing talon (base buried in paw: caps=(False, True) saves tris)."""
    d = direction.normalized()
    c = curl.normalized()
    pts = [base + d * (length * t) + c * (length * 0.42 * t * t) for t in [k / (n - 1) for k in range(n)]]
    radii = [max(0.003, r0 * (1.0 - k / (n - 1)) ** 0.8) for k in range(n)]
    lb.sweep(mb, pts, radii, "claw", segs=5, flat=0.78, caps=(False, True))


def reskin_to_bones(obj, rig, bone_names, power=3.0):
    """Re-weight an object with exact distance weighting (syncs belly screen with torso bones)."""
    defs = rig["bone_defs"]
    segs = [(n, Vector(defs[n][0]), Vector(defs[n][1])) for n in bone_names]
    obj.vertex_groups.clear()
    groups = {n: obj.vertex_groups.new(name=n) for n in bone_names}
    for v in obj.data.vertices:
        p = v.co
        ws = []
        for name, a, b in segs:
            ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
            dist = (p - (a + ab * t)).length
            ws.append((1.0 / (max(dist, 0.004) ** power), name))
        ws.sort(reverse=True)
        ws = ws[:3]
        total = sum(w for w, _n in ws)
        for w, name in ws:
            if w / total > 0.02:
                groups[name].add([v.index], w / total, "REPLACE")


# ---------------------------------------------------------------------------------------------
# Body: broad green titan with bold brown spots, muddy paws/boots, heart pads, fierce red claws
# ---------------------------------------------------------------------------------------------
def _arm_t(co):
    sg = 1.0 if co.x >= 0 else -1.0
    a = Vector((P["shoulder"][0] * sg, P["shoulder"][1], P["shoulder"][2]))
    b = Vector((P["wrist"][0] * sg, P["wrist"][1], P["wrist"][2]))
    ab = b - a
    t = (co - a).dot(ab) / ab.length_squared
    return t, (co - (a + ab * max(0.0, min(1.0, t)))).length


def fur_mask(co, i, n):
    t, dist = _arm_t(co)
    glove = lb.smoothstep(0.54, 0.68, t) * (1.0 if dist < P["arm_r"] * 2.45 else 0.0)
    boot = lb.smoothstep(0.24, 0.165, co.z) * (1.0 if abs(co.x) > 0.07 else 0.0)
    crev = lb.smoothstep(0.3, 0.19, co.z) * 0.22
    return (max(glove, boot), 0.0, crev)


# Bold asymmetric cave spots matching assets/art/cave_dipsy.jpg (positioned cleanly away from limb seams)
SPOTS_TORSO = [  # (x, z, front(+1)/back(-1), radius)
    (-0.25, 0.37, 1, 0.095), (-0.17, 0.26, 1, 0.044),  # Big viewer-right belly flank patch + dot
    (0.25, 0.41, 1, 0.082), (0.18, 0.28, 1, 0.042),    # Viewer-left belly flank patch + dot
    (0.28, 0.56, 1, 0.046), (-0.27, 0.57, 1, 0.044),   # Side rib spots
    (0.14, 0.52, -1, 0.082), (-0.17, 0.39, -1, 0.082), (0.0, 0.68, -1, 0.055),  # Back spots
]
SPOTS_LIMB = [  # (part, t, angle from front toward outside deg, radius)
    ("arm", 0.32, 32.0, 0.044), ("arm", 0.54, -18.0, 0.032),
    ("thigh", 0.32, 26.0, 0.062), ("thigh", 0.58, -28.0, 0.040), ("thigh", 0.40, 102.0, 0.044),
]


def build_body(mats, col, rig):
    mb = lb.MeshBuilder("body", mats)
    lb.build_base_body(mb, P, fur_mask=fur_mask)
    tree = body_tree(mb)
    v0 = mb.begin()
    for k, (x, z, fb, r) in enumerate(SPOTS_TORSO):
        p = lb.torso_surface(P, x, z, out=0.01)
        decal(mb, tree, (p.x, p.y * fb, p.z), r, "fur2", 100 + k)
    mb.end(v0, ["hips", "spine", "chest"], power=3.0)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        sh = Vector((P["shoulder"][0] * sign, P["shoulder"][1], P["shoulder"][2]))
        el = Vector((P["elbow"][0] * sign, P["elbow"][1], P["elbow"][2]))
        hip = Vector((P["leg_x"] * sign, 0.0, P["hip_z"] + 0.01))
        knee = Vector((P["leg_x"] * sign * 1.05, 0.0, P["hip_z"] * 0.35))
        for k, (part, t, ang, r) in enumerate(SPOTS_LIMB):
            a, b, rad = (sh, el, P["arm_r"]) if part == "arm" else (hip, knee, P["leg_r"])
            ax = a.lerp(b, t)
            d = Vector((math.sin(math.radians(ang)) * sign, -math.cos(math.radians(ang)), 0.0))
            v0 = mb.begin()
            decal(mb, tree, ax + d * (rad + 0.012), r, "fur2", 300 + k * 2 + (sign > 0))
            bones = ["chest", "shoulder_" + s, "arm_" + s, "forearm_" + s] if part == "arm" else ["hips", "thigh_" + s, "shin_" + s]
            mb.end(v0, bones, power=4.0)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        wr = Vector((P["wrist"][0] * sign, P["wrist"][1], P["wrist"][2]))
        hc = wr + Vector((0.032 * sign, -0.008, -0.05))
        hr = P["hand_r"]
        # 4 thick glowing crimson finger talons + opposable thumb talon
        v0 = mb.begin()
        for k in range(4):
            u = -0.78 + 0.52 * k
            bdir = Vector((u * 0.52 * sign + 0.22 * sign, -0.58, -0.82)).normalized()
            base = hc + Vector((bdir.x * hr * 0.88, bdir.y * hr * 0.82, bdir.z * hr * 0.94))
            claw(mb, base, Vector((bdir.x * 0.58, -0.44, -1.0)), Vector((0.0, -1.0, 0.22)), 0.098 - 0.012 * abs(u), 0.028)
        tb = hc + Vector((-0.072 * sign, -0.068, -0.012))
        claw(mb, tb, Vector((-0.62 * sign, -0.72, -0.28)), Vector((0.28 * sign, -0.22, -1.0)), 0.078, 0.025)
        mb.end(v0, "hand_" + s)
        # Glowing heart-shaped palm pad (canon art detail!)
        pad_n = Vector((0.15 * sign, -1.0, -0.35)).normalized()
        palm = hc + pad_n * hr * 0.84
        side = Vector((0.0, 0.0, 1.0)).cross(pad_n).normalized()
        v0 = mb.begin()
        for dx, dz, rr in ((0.017, 0.014, 0.022), (-0.017, 0.014, 0.022), (0.0, -0.01, 0.023)):
            lb.disc(mb, palm + side * dx + Vector((0.0, 0.0, dz)), pad_n, rr, rr * (1.15 if dz < 0 else 1.0), "pad", segs=8, depth=0.005)
        mb.end(v0, "hand_" + s)
        # 4 big thick crimson toe claws curving forward & down
        fr = P["foot_r"]
        fc = Vector((P["leg_x"] * sign * 1.07, -0.028, fr[2] * 0.95))
        v0 = mb.begin()
        for k in range(4):
            u = -0.74 + 0.49 * k
            base = fc + Vector((u * fr[0] * 0.94, -fr[1] * 0.82 * math.cos(u * 0.72), -0.01))
            claw(mb, base, Vector((u * 0.38, -1.0, 0.24)), Vector((0.0, -0.2, -1.0)), 0.095, 0.030)
        mb.end(v0, "foot_" + s)
        # Subtle elbow fur tuft
        v0 = mb.begin()
        el = Vector((P["elbow"][0] * sign, P["elbow"][1], P["elbow"][2]))
        p0 = el + Vector((0.03 * sign, 0.05, 0.0))
        lb.sweep(mb, [p0, p0 + Vector((0.055 * sign, 0.04, -0.025)), p0 + Vector((0.09 * sign, 0.05, -0.065))],
                 [0.034, 0.022, 0.004], "fur", segs=5, flat=0.5, caps=(False, True))
        mb.end(v0, ["arm_" + s, "forearm_" + s], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Hair: plush, curly, voluminous wavy green mane with bold crimson streaks (anime curves!)
# ---------------------------------------------------------------------------------------------
def build_hair(mats, col, rig):
    mb = lb.MeshBuilder("hair", mats)
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]

    def keep(c):
        if c.y < -ry * 0.3 and c.z < hz + rz * 0.56 and abs(c.x) < rx * 0.94:
            return False
        return not (c.z < hz - rz * 0.48 and c.y < ry * 0.35)

    v0 = mb.begin()
    shell(mb, (0.0, 0.02, hz + 0.018), (rx * 1.12, ry * 1.12, rz * 1.1), "hair", keep, segs=22, rings=13)
    mb.end(v0, "head")
    front = ["head", "hair_f_1", "hair_f_2"]
    # Soft asymmetric anime bangs under the hat brim (natural green center, curved crimson streaks!)
    for u, low, sw, rad, red in (
        (-0.96, -0.02, -0.045, 0.076, False),
        (-0.62, 0.042, -0.068, 0.084, True),   # Curved crimson streak framing outer right brow
        (-0.28, 0.045, -0.052, 0.080, False),  # Plush green brow sweep
        (0.02, -0.008, -0.028, 0.064, False),  # Iconic green center tuft dipping gently between brows
        (0.28, 0.052, 0.056, 0.076, True),     # Asymmetric crimson accent streak
        (0.62, 0.040, 0.068, 0.084, False),
        (0.96, -0.02, 0.050, 0.076, False),
    ):
        ang = u * 1.02
        root = Vector((math.sin(ang) * rx * 0.88, -math.cos(ang) * ry * 0.9, hz + rz * 0.84 - abs(u) * 0.045))
        ctrl = [
            root,
            root + Vector((sw * 0.4, -0.078, (hz + low - root.z) * 0.42)),
            Vector((root.x + sw, -ry * 1.13 + abs(u) * 0.055, hz + low)),
        ]
        strand(mb, ctrl, rad, "hair", front, n=7, flat=0.36, segs=6, red=red, taper=1.6)

    for sign, s in ((1.0, "l"), (-1.0, "r")):
        chain = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]
        # Lush curly cheek-framing locks hugging jaw & curling outward over the purple collar!
        for rxm, rym, drop, rad, wv, ph, red in (
            (0.84, -0.44, 0.38, 0.088, 0.065, 0.4, False),
            (0.92, -0.24, 0.45, 0.095, 0.082, 2.0, True),
            (0.98, -0.04, 0.48, 0.098, 0.085, 3.4, False),
        ):
            root = Vector((sign * rx * rxm, ry * rym, hz + 0.04))
            ctrl = [
                root,
                root + Vector((sign * 0.06, -0.06, -drop * 0.28)),
                root + Vector((sign * 0.04, -0.05, -drop * 0.60)),  # Hugs softly inward around the cheek!
                root + Vector((sign * 0.13, -0.02, -drop * 0.86)),
                root + Vector((sign * 0.20, 0.01, -drop)),          # Curls outward at the tip!
            ]
            strand(mb, ctrl, rad, "hair", chain, n=8, flat=0.5, wave=wv, phase=ph, red=red, taper=1.85)
        # Big fluffy curly billows fanning out behind the ears & cascading over the shoulders!
        for rxm, rym, dz, drop, fx, rad, wv, ph, red in (
            (0.96, 0.12, 0.04, 0.42, 0.28, 0.114, 0.085, 0.3, False),
            (0.96, 0.28, 0.02, 0.50, 0.38, 0.118, 0.098, 1.8, True),
            (0.94, 0.44, 0.00, 0.56, 0.42, 0.116, 0.095, 3.2, False),
            (0.90, 0.58, -0.02, 0.60, 0.36, 0.110, 0.088, 4.6, True),
            (0.84, 0.72, -0.04, 0.64, 0.28, 0.104, 0.080, 5.8, False),
        ):
            root = Vector((sign * rx * rxm, ry * rym, hz + dz))
            ctrl = [
                root,
                root + Vector((sign * fx * 0.44, 0.03, -drop * 0.24)),
                root + Vector((sign * fx * 0.88, 0.05, -drop * 0.54)),
                root + Vector((sign * fx * 0.98, 0.04, -drop * 0.82)),
                root + Vector((sign * (fx * 1.06), 0.01, -drop * 0.90)),
            ]
            strand(mb, ctrl, rad, "hair", chain + ["hair_b_2"], n=8, flat=0.52, wave=wv, phase=ph, red=red, taper=1.9)

    # Full wavy back mane
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    for k in range(7):
        u = -1.0 + 2.0 * k / 6.0
        ang = math.pi + u * 1.02
        root = Vector((math.sin(ang) * rx * 0.96, -math.cos(ang) * ry * 0.96, hz + 0.08 + 0.04 * math.cos(u * 1.4)))
        spread = u * 0.38
        length = 0.80 - abs(u) * 0.14 + rng.uniform(-0.02, 0.02)
        ctrl = [
            root,
            root + Vector((spread * 0.24, 0.14, -length * 0.24)),
            root + Vector((spread * 0.58, 0.20, -length * 0.54)),
            root + Vector((spread * 0.86, 0.19, -length * 0.84)),
            root + Vector((spread * 1.02, 0.14, -length)),
        ]
        strand(mb, ctrl, 0.122 - abs(u) * 0.014, "hair", back, n=8, flat=0.52, wave=0.07, phase=k * 1.2,
               red=(k % 2 == 1), taper=1.85)

    # Lush wavy green/red hair-tail plume sweeping between the splayed titan legs (matches art!)
    tail = ["hips", "tail_1", "tail_2", "tail_3"]
    for k, (sx, sy, ln, rad, red) in enumerate((
        (-0.055, 0.07, 0.38, 0.082, False),
        (0.015, 0.09, 0.40, 0.084, True),
        (-0.020, 0.12, 0.36, 0.080, False),
        (0.065, 0.11, 0.33, 0.072, True),
    )):
        root = Vector((sx, sy, 0.35))
        ctrl = [
            root,
            root + Vector((sx * 0.9 - 0.03, 0.03, -ln * 0.32)),
            root + Vector((sx * 1.3 - 0.06, 0.01, -ln * 0.68)),
            root + Vector((sx * 1.5 - 0.02, -0.02, -ln)),
        ]
        strand(mb, ctrl, rad, "hair", tail, n=7, flat=0.5, wave=0.048, phase=k * 1.7, red=red, taper=1.85)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Cow-print top hat, thick ridged bull horns, glowing green trefoil cross antenna
# ---------------------------------------------------------------------------------------------
def blob_uv(u0, v0, ru, rv, n=9, seed=0, wobble=0.24):
    r = random.Random(seed)
    p = [r.uniform(0.0, math.tau) for _ in range(3)]
    out = []
    for i in range(n):
        a = math.tau * i / n
        w = 1.0 + wobble * math.sin(2 * a + p[0]) + wobble * 0.55 * math.sin(3 * a + p[1]) + wobble * 0.25 * math.sin(4 * a + p[2])
        out.append((u0 + math.cos(a) * ru * w, v0 + math.sin(a) * rv * w))
    return out


def uv_patch(mb, ring, ev_pt, ev_nrm, slot, lift=0.0038, thick=0.0055):
    bm = mb.bm
    mi = mb.slot(slot)
    k = len(ring)
    cu = sum(p[0] for p in ring) / k
    cv = sum(p[1] for p in ring) / k
    ct = bm.verts.new(ev_pt(cu, cv) + ev_nrm(cu, cv) * (lift + 0.001))
    cb = bm.verts.new(ev_pt(cu, cv) + ev_nrm(cu, cv) * (lift - thick))
    top = [bm.verts.new(ev_pt(u, v) + ev_nrm(u, v) * lift) for u, v in ring]
    bot = [bm.verts.new(ev_pt(u, v) + ev_nrm(u, v) * (lift - thick)) for u, v in ring]
    for i in range(k):
        j = (i + 1) % k
        bm.faces.new((ct, top[i], top[j])).material_index = mi
        bm.faces.new((cb, bot[j], bot[i])).material_index = mi
        bm.faces.new((top[j], top[i], bot[i], bot[j])).material_index = mi


def build_hat(mats, col, rig):
    mb = lb.MeshBuilder("hat", mats)
    bm = mb.bm
    mi_w = mb.slot("bandage")
    mi_d = mb.slot("dark")
    nu, nv = 20, 5

    def crown_r(v):
        return 0.136 - 0.014 * math.sin(v * math.pi * 0.85) + 0.033 * (v ** 1.5)

    def crown_pt(u, v):
        r = crown_r(v)
        return hat_pt(math.cos(u) * r * 1.04, math.sin(u) * r * 0.96, 0.015 + v * HAT_H)

    def crown_n(u, v):
        return hat_dir(math.cos(u) / 1.04, math.sin(u) / 0.96, 0.0)

    def brim_z(u, v):
        return 0.018 + 0.056 * math.cos(u) ** 2 * v ** 1.35 - 0.022 * max(0.0, -math.sin(u)) * v + 0.022 * max(0.0, math.sin(u)) * v

    def brim_pt(u, v, dz=0.0):
        r = 0.128 + v * 0.120
        return hat_pt(math.cos(u) * r * 1.08, math.sin(u) * r * 0.98, brim_z(u, v) + dz)

    def brim_n(u, v):
        return hat_dir(-0.22 * math.cos(u) * v, 0.08 * math.sin(u) * v, 1.0)

    v0 = mb.begin()
    rings = [[bm.verts.new(crown_pt(math.tau * i / nu, j / (nv - 1))) for i in range(nu)] for j in range(nv)]
    for j in range(nv - 1):
        for i in range(nu):
            k = (i + 1) % nu
            bm.faces.new((rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i])).material_index = mi_w
    lid = [bm.verts.new(hat_pt(math.cos(math.tau * i / nu) * 0.145, math.sin(math.tau * i / nu) * 0.134, 0.015 + HAT_H + 0.01)) for i in range(nu)]
    top = bm.verts.new(hat_pt(0.0, 0.0, 0.015 + HAT_H + 0.016))
    bot = bm.verts.new(hat_pt(0.0, 0.0, 0.01))
    for i in range(nu):
        k = (i + 1) % nu
        bm.faces.new((rings[-1][i], rings[-1][k], lid[k], lid[i])).material_index = mi_d
        bm.faces.new((lid[i], lid[k], top)).material_index = mi_d
        bm.faces.new((bot, rings[0][k], rings[0][i])).material_index = mi_w
    nr = 3
    bt, bb = [], []
    for j in range(nr):
        v = j / (nr - 1)
        th = 0.015 * (1.0 - 0.25 * v)
        bt.append([bm.verts.new(brim_pt(math.tau * i / nu, v, th * 0.5)) for i in range(nu)])
        bb.append([bm.verts.new(brim_pt(math.tau * i / nu, v, -th * 0.5)) for i in range(nu)])
    for j in range(nr - 1):
        for i in range(nu):
            k = (i + 1) % nu
            bm.faces.new((bt[j][i], bt[j][k], bt[j + 1][k], bt[j + 1][i])).material_index = mi_w
            bm.faces.new((bb[j][i], bb[j + 1][i], bb[j + 1][k], bb[j][k])).material_index = mi_w
    for i in range(nu):
        k = (i + 1) % nu
        bm.faces.new((bt[-1][i], bt[-1][k], bb[-1][k], bb[-1][i])).material_index = mi_w
        bm.faces.new((bb[0][i], bb[0][k], bt[0][k], bt[0][i])).material_index = mi_w
    band = [crown_pt(math.tau * i / 20, 0.05) + crown_n(math.tau * i / 20, 0.05) * 0.004 for i in range(21)]
    lb.sweep(mb, band, 0.01, "dark", segs=4, flat=0.5, caps=(False, False), up=hat_dir(0.0, 0.0, 1.0))

    # Bold cow-print spots on crown (front = -pi/2) and brim (clamped cleanly inside brim edge)
    for k, (u0, sv, ru, rv) in enumerate((
        (-1.86, 0.74, 0.48, 0.22), (-1.18, 0.44, 0.46, 0.22), (-1.78, 0.25, 0.34, 0.14),
        (-1.05, 0.86, 0.32, 0.13), (-0.42, 0.62, 0.46, 0.22), (-2.52, 0.52, 0.44, 0.24),
        (0.28, 0.32, 0.44, 0.19), (1.18, 0.64, 0.52, 0.24), (2.05, 0.36, 0.48, 0.22),
    )):
        ring = [(u, max(0.12, min(0.95, v))) for u, v in blob_uv(u0, sv, ru, rv, n=9, seed=101 + k)]
        uv_patch(mb, ring, crown_pt, crown_n, "dark")
    for k, (u0, sv, ru, rv) in enumerate((
        (-1.92, 0.52, 0.35, 0.22), (-1.18, 0.50, 0.34, 0.22), (-0.32, 0.52, 0.34, 0.22), (1.55, 0.52, 0.44, 0.24),
    )):
        ring = [(u, max(0.18, min(0.82, v))) for u, v in blob_uv(u0, sv, ru, rv, n=8, seed=201 + k)]
        uv_patch(mb, ring, lambda u, v: brim_pt(u, v, 0.0075), brim_n, "dark")
    mb.end(v0, "head")

    # THICK, CHUNKY, RIDGED BULL HORNS emerging right above the brim and hugging the crown!
    for sign in (1.0, -1.0):
        ctrl = [
            hat_pt(sign * 0.135, 0.0, 0.042),
            hat_pt(sign * 0.215, -0.012, 0.088),
            hat_pt(sign * 0.238, -0.022, 0.180),
            hat_pt(sign * 0.212, -0.028, 0.275),
            hat_pt(sign * 0.162, -0.032, 0.350),
        ]
        pts = catmull(ctrl, 12)
        radii = [max(0.005, 0.068 * (1.0 - i / 11.0) ** 0.72 * (1.0 + 0.11 * math.sin(i * 3.1) * math.sin(math.pi * i / 11.0)))
                 for i in range(12)]

        def horn_mask(co, i, n):
            ring = i // 7
            return (0.55 + 0.45 * (ring % 2), 0.0, 0.0)

        v0 = mb.begin()
        lb.sweep(mb, pts, radii, "dark", segs=7, flat=0.92, caps=(False, True))
        mb.end(v0, "head", mask=horn_mask)

    # Glowing green ornate TREFOIL CROSS antenna rising from top of the hat (ant_1/ant_2)
    base = hat_pt(0.0, 0.0, HAT_H + 0.015)
    up = Vector((0.0, 0.0, 1.0))
    side = Vector((1.0, 0.0, 0.0))
    mid = base + up * 0.125
    top_p = base + up * 0.212
    v0 = mb.begin()
    lb.sweep(mb, [base - up * 0.01, base + up * 0.025], 0.015, "dark", segs=6, caps=(False, True))
    lb.sweep(mb, [base + up * 0.015, base + up * 0.07, mid, top_p],
             [0.016, 0.014, 0.015, 0.014], "glow", segs=6, flat=0.68, caps=(True, True), up=(0.0, -1.0, 0.0))
    lb.sweep(mb, [mid - side * 0.084, mid, mid + side * 0.084],
             [0.014, 0.015, 0.014], "glow", segs=6, flat=0.68, caps=(True, True), up=(0.0, -1.0, 0.0))
    for c_bud, r_bud in (
        (top_p + up * 0.018, (0.016, 0.011, 0.016)),
        (top_p + side * 0.015 + up * 0.005, (0.013, 0.010, 0.013)),
        (top_p - side * 0.015 + up * 0.005, (0.013, 0.010, 0.013)),
    ):
        lb.ellipsoid(mb, c_bud, r_bud, "glow", segs=6, rings=4)
    for sgn in (1.0, -1.0):
        tip = mid + side * (sgn * 0.084)
        for c_bud, r_bud in (
            (tip + side * (sgn * 0.018), (0.016, 0.011, 0.016)),
            (tip + side * (sgn * 0.005) + up * 0.015, (0.013, 0.010, 0.013)),
            (tip + side * (sgn * 0.005) - up * 0.015, (0.013, 0.010, 0.013)),
        ):
            lb.ellipsoid(mb, c_bud, r_bud, "glow", segs=6, rings=4)
    mb.end(v0, ["ant_1", "ant_2"], mask=lambda co, i, n: (0.0, 0.75, 0.0), power=3.5)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Bat-like torn glowing wings: seamless contour-aligned black flame inner panel + neon-green lobes
# ---------------------------------------------------------------------------------------------
# (angle_deg, outer_radius, black_flame_fraction) — calibrated directly to assets/art/cave_dipsy.jpg!
W_PROFILE = [
    (-28.0, 0.44, 0.36),  # Lower tattered trailing corner
    (-20.0, 0.62, 0.58),  # Lower jagged lobe tooth
    (-12.0, 0.52, 0.42),  # Lower scalloped bay
    (-2.0,  0.78, 0.68),  # Lower-mid bat lobe tip (bold black flame tongue!)
    (8.0,   0.62, 0.46),  # Concave scalloped bay
    (17.0,  0.88, 0.70),  # Upper-mid bat lobe tip (bold black flame tongue!)
    (26.0,  0.72, 0.48),  # Upper scalloped notch
    (34.0,  1.10, 0.74),  # Approach to razor primary tip
    (38.0,  1.26, 0.76),  # GIANT RAZOR UPPER WINGTIP!
    (45.0,  0.84, 0.68),  # Leading edge drop
    (52.0,  0.44, 0.58),  # Deep inner crest notch beside ear/hat
    (60.0,  0.64, 0.78),  # Inner upper crest spur (bold black flame with crisp green rim!)
    (64.0,  0.38, 0.68),  # Inner root taper
]


def _wing_sample(a_deg):
    for (a0, r0, b0), (a1, r1, b1) in zip(W_PROFILE, W_PROFILE[1:]):
        if a_deg <= a1:
            t = (a_deg - a0) / max(1e-6, a1 - a0)
            return r0 + (r1 - r0) * t, b0 + (b1 - b0) * t
    return W_PROFILE[-1][1], W_PROFILE[-1][2]


def build_wings(mats, col, rig):
    mb = lb.MeshBuilder("wings", mats)
    na, nr, j_split = 27, 9, 4  # Row j == j_split IS the exact jagged black/green flame contour (ZERO stair-steps!)
    # Small ripped holes tucked cleanly inside the green outer lobes (j >= j_split + 1)
    holes = {(6, 6), (11, 6), (17, 6), (14, 7)}
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]

        def ang(i):
            return W_A0 + (W_A1 - W_A0) * i / (na - 1)

        def pos(i, j, sign=sign):
            a = ang(i)
            rmax, bfrac = _wing_sample(a)
            if j <= j_split:
                t = j / j_split
                r = 0.04 + (rmax * bfrac - 0.04) * (t ** 0.92)
            else:
                t = (j - j_split) / (nr - 1 - j_split)
                tooth = 1.0 + (0.045 if i % 2 == 0 else -0.045) * (t ** 2.5) if 0 < i < na - 1 else 1.0
                r = rmax * bfrac + rmax * (1.0 - bfrac) * t * tooth
            return wing_pt(sign, r, a)

        def nrm(i, j, sign=sign):
            a = math.radians(ang(i))
            out = Vector((W_OUT.x * sign, W_OUT.y, 0.0))
            tan_r = out * math.cos(a) + Vector((0.0, 0.0, math.sin(a)))
            tan_a = out * -math.sin(a) + Vector((0.0, 0.0, math.cos(a)))
            return tan_r.cross(tan_a).normalized()

        def slot_of(i, j):
            return "wing" if j < j_split else "membrane"

        def mask(co, i, n):
            # Subtle bright mint highlight on the outer green wingtips (Col.R = 0 keeps black "wing" pure black!)
            d = (co - Vector((WROOT.x * sign, WROOT.y, WROOT.z))).length
            r_glow = lb.smoothstep(0.68, 1.15, d) * 0.55 if d > 0.68 else 0.0
            return (r_glow, 0.0, 0.0)

        grid_slab(mb, na, nr, pos, nrm, 0.015, lambda i, j: (i, j) not in holes,
                  lambda i, j, outer: slot_of(i, j), bones, mask=mask, power=3.0)
        # Sleek dark leading-edge bone strut running along the main upper wingtip ray (+38 deg)
        spine_idx = min(range(na), key=lambda i: abs(ang(i) - 38.0))
        edge = [pos(spine_idx, j) for j in range(nr)]
        v0 = mb.begin()
        lb.sweep(mb, edge, [0.028 - 0.023 * j / (nr - 1) for j in range(nr)], "wing", segs=5, flat=0.75, caps=(False, True))
        lb.ellipsoid(mb, wing_pt(sign, 0.04, 24.0), (0.048, 0.04, 0.048), "wing", segs=6, rings=5)
        mb.end(v0, bones, power=3.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Wide fan-flaring purple tattered cape (fully visible in front view!), high collar, clasps & chain
# ---------------------------------------------------------------------------------------------
def build_cape(mats, col, rig):
    mb = lb.MeshBuilder("cape", mats)
    nu, nv = 21, 10
    z_top = 0.81
    cr = random.Random(31)
    hem = []
    for i in range(nu):
        u = i / (nu - 1)
        e = min(u, 1.0 - u)
        if e < 0.12:
            # Long sweeping pointed outer tips reaching near the ground beside the splayed feet!
            hem.append(-0.02 + e * 0.25)
        else:
            tooth = (0.0, 0.085, 0.145, 0.05)[i % 4]
            hem.append(0.04 + tooth + 0.036 * math.sin(u * 15.0) + cr.uniform(-0.012, 0.012))
    # Torn holes inside the wide visible purple cape wings beside the legs!
    holes = {(2, 7), (4, 8), (6, 7), (13, 8), (15, 7), (17, 8)}

    def pos(i, j):
        u = (i / (nu - 1)) * 2.0 - 1.0  # -1 (right) .. +1 (left)
        v = j / (nv - 1)                # 0 (shoulder) .. 1 (hem)
        # Convex billowing royal cloak arch (v^0.58) so the rich purple fabric fills the front view
        # cleanly outside the arms and wide splayed thighs all the way to the hooked gold tips!
        half_w = 0.26 + 0.64 * (v ** 0.58)
        x = u * half_w
        # Shallow curve from center-back (+0.24..+0.36) to outer edge (+0.15..+0.19) so the entire
        # purple cape faces the front camera instead of turning edge-on!
        y_center = 0.24 + 0.13 * v
        y_edge = 0.15 + 0.03 * v
        fold = 0.032 * math.sin(u * math.pi * 3.5) * (v ** 1.1) * (1.0 - 0.5 * u * u)
        y = y_center + (y_edge - y_center) * (abs(u) ** 2.6) + fold
        z = z_top + (hem[i] - z_top) * v
        return Vector((x, y, z))

    def nrm(i, j):
        i0, i1 = max(0, i - 1), min(nu - 1, i + 1)
        j0, j1 = max(0, j - 1), min(nv - 1, j + 1)
        du = pos(i1, j) - pos(i0, j)
        dv = pos(i, j1) - pos(i, j0)
        return dv.cross(du).normalized()

    bones = ["chest", "cape_l_1", "cape_l_2", "cape_l_3", "cape_c_1", "cape_c_2", "cape_c_3", "cape_r_1", "cape_r_2", "cape_r_3"]

    def cape_mask(co, i, n):
        # Vibrant royal purple across the wide visible sides; deeper shadow behind the torso/legs
        d = lb.smoothstep(0.42, 0.10, abs(co.x)) * lb.smoothstep(0.20, 0.36, co.y)
        return (d * 0.55, 0.0, d * 0.28)

    grid_slab(mb, nu, nv, pos, nrm, 0.015, lambda i, j: (i, j) not in holes,
              lambda i, j, outer: "cape", bones, mask=cape_mask, power=4.0)

    # Bold sweeping GOLD TRIM down both flared front edges and wrapping cleanly around the hooked bottom tips!
    v0 = mb.begin()
    for i in (0, nu - 1):
        edge = [pos(i, j) + Vector((0.0, -0.008, 0.0)) for j in range(nv)]
        lb.sweep(mb, edge, 0.017, "gold", segs=5, flat=0.58)
        corner = [pos(k, nv - 1) + Vector((0.0, -0.006, 0.01)) for k in (range(0, 3) if i == 0 else range(nu - 3, nu))]
        lb.sweep(mb, corner, 0.015, "gold", segs=5, flat=0.58, up=(0.0, 0.0, 1.0))
    mb.end(v0, bones, power=4.0)

    # High flared dramatic purple villain collar peeking out below the ears with crisp gold rim!
    v0 = mb.begin()
    pts, ws = [], []
    for i in range(15):
        u = -1.0 + 2.0 * i / 14
        th = math.radians(u * 124.0)
        flare = 0.095 + 0.120 * math.exp(-((abs(u) - 0.62) / 0.24) ** 2) + 0.025 * math.cos(th) ** 2
        rc = 0.285 + 0.07 * math.exp(-((abs(u) - 0.62) / 0.3) ** 2)
        pts.append(Vector((math.sin(th) * rc, 0.015 + math.cos(th) * rc * 0.80, 0.845 + flare * 0.52)))
        ws.append(flare)
    lb.card(mb, pts, ws, "cape", thick=0.014, side=(0.0, 0.0, 1.0), across=3, bend=-0.22)
    lb.sweep(mb, [p + Vector((0.0, 0.0, w * 0.52)) for p, w in zip(pts, ws)], 0.013, "gold", segs=5)

    # Shoulder mantle drape connecting collar to front gold clasps
    for sign in (1.0, -1.0):
        sp = [
            Vector((sign * 0.155, -0.175, 0.795)),
            Vector((sign * 0.265, -0.08, 0.818)),
            Vector((sign * 0.34, 0.05, 0.80)),
            Vector((sign * 0.29, 0.18, 0.79)),
        ]
        lb.card(mb, sp, [0.06, 0.11, 0.12, 0.10], "cape", thick=0.014, side=(0.0, 0.0, 1.0), across=3, bend=0.1)
        lb.sweep(mb, [p + Vector((0.0, 0.0, -0.054)) for p in sp[:3]], 0.011, "gold", segs=5)

    # Gold medallion ring clasps + double draped gold chain necklace
    for sign in (1.0, -1.0):
        c = lb.torso_surface(P, 0.148 * sign, 0.77, out=0.024)
        n = Vector((sign * 0.3, -1.0, 0.25)).normalized()
        ring = [c + (Vector((1.0, 0.0, 0.0)) * math.cos(a) + Vector((0.0, 0.0, 1.0)) * math.sin(a)) * 0.034
                for a in [math.tau * k / 12 for k in range(13)]]
        lb.sweep(mb, ring, 0.0085, "gold", segs=5, caps=(False, False), up=n)
        lb.disc(mb, c, n, 0.019, 0.019, "gold", segs=8, depth=0.006)
    for sag, lift in ((0.068, 0.016), (0.112, 0.02)):
        cpts = []
        for k in range(19):
            t = k / 18
            u = t * 2.0 - 1.0
            cpts.append(lb.torso_surface(P, -0.148 + 0.296 * t, 0.77 - sag * (1.0 - u * u), out=lift))
        radii = [0.009 if k % 2 == 0 else 0.006 for k in range(19)]
        lb.sweep(mb, cpts, radii, "gold", segs=5, twist=math.pi * 5.0)
    mb.end(v0, ["chest", "neck"], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Heavy Titan Animations: wide crouched stance across ALL clips + heavy idle, dramatic two-handed
# overhead slam attack, stomp intro and quake ult_release
# ---------------------------------------------------------------------------------------------
STANCE_DELTA = {
    "thigh_l": (6.0, -15.0, 14.0), "shin_l": (-11.0, 0.0, -11.0), "foot_l": (5.0, 0.0, -3.0),
    "thigh_r": (6.0, 15.0, -14.0), "shin_r": (-11.0, 0.0, 11.0), "foot_r": (5.0, 0.0, 3.0),
    "arm_l": (6.0, -6.0, 6.0), "forearm_l": (12.0, 0.0, 0.0),
    "arm_r": (6.0, 6.0, -6.0), "forearm_r": (12.0, 0.0, 0.0),
    "root_loc": (0.0, -0.022, 0.0),
}
STANCE_LEGS_ONLY = {k: v for k, v in STANCE_DELTA.items() if k.startswith(("thigh", "shin", "foot"))}


def _add(base, delta):
    out = dict(base)
    for k, v in delta.items():
        b = base.get(k, (0.0, 0.0, 0.0))
        out[k] = (b[0] + v[0], b[1] + v[1], b[2] + v[2])
    return out


def titan_rest():
    return _add(lb.rest_pose(P), STANCE_DELTA)


def _clip(keys):
    R = titan_rest()
    return [(f, _add(R, d)) for f, d in keys]


def _rebase_default(P_, default_keys, legs_only=False):
    delta = STANCE_LEGS_ONLY if legs_only else STANCE_DELTA
    return [(f, _add(pose, delta)) for f, pose in default_keys]


def clip_idle(P_, _default):
    """Slow heavy menacing titan breathing crouch (72 f, exact loop)."""
    lean = {"spine": (-2.5, 0, 1.2), "chest": (-3.5, 0, 1.5), "head": (2.5, 3.0, -1.5),
            "arm_l": (3.0, 0, 4.5), "forearm_l": (4.0, 0, 0), "arm_r": (3.0, 0, -4.5), "forearm_r": (4.0, 0, 0),
            "thigh_l": (2.0, 0, 0), "shin_l": (-4.0, 0, 0), "thigh_r": (2.0, 0, 0), "shin_r": (-4.0, 0, 0),
            "root_loc": (0.0, 0.012, 0.0)}
    mirror_lean = dict(lean, spine=(-2.5, 0, -1.2), chest=(-3.5, 0, -1.5), head=(2.5, -3.0, 1.5))
    sink = {"spine": (3.0, 0, 0), "chest": (2.0, 0, 0), "head": (-3.0, 0, 0),
            "arm_l": (-2.0, 0, -2.5), "forearm_l": (-3.0, 0, 0), "arm_r": (-2.0, 0, 2.5), "forearm_r": (-3.0, 0, 0),
            "thigh_l": (-3.0, 0, 0), "shin_l": (-5.0, 0, 0), "thigh_r": (-3.0, 0, 0), "shin_r": (-5.0, 0, 0),
            "root_loc": (0.0, -0.014, 0.008)}
    return _clip([(0, {}), (18, lean), (36, sink), (54, mirror_lean), (72, {})])


def clip_attack(P_, _default):
    """Massive two-handed overhead ground slam (27 f: high overhead wind-up -> apex -> smash -> hold -> recover)."""
    return _clip([
        (0, {}),
        # Big readable overhead wind-up: BOTH clawed arms raised wide and high above the head!
        (7, {"spine": (-18, 0, 0), "chest": (-16, 0, 0), "head": (-18, 0, 0),
             "arm_l": (-22, 0, 118), "forearm_l": (-18, 0, 0), "arm_r": (-22, 0, -118), "forearm_r": (-18, 0, 0),
             "thigh_l": (12, 0, 4), "shin_l": (-22, 0, 0), "thigh_r": (12, 0, -4), "shin_r": (-22, 0, 0),
             "root_loc": (0.0, -0.025, -0.04)}),
        (10, {"spine": (-10, 0, 0), "chest": (-8, 0, 0), "head": (-10, 0, 0),
              "arm_l": (16, 0, 128), "forearm_l": (-12, 0, 0), "arm_r": (16, 0, -128), "forearm_r": (-12, 0, 0),
              "thigh_l": (6, 0, 2), "shin_l": (-12, 0, 0), "thigh_r": (6, 0, -2), "shin_r": (-12, 0, 0),
              "root_loc": (0.0, 0.055, 0.02)}),
        # IMPACT: both giant clawed fists smash down hard in front!
        (13, {"spine": (26, 0, 0), "chest": (16, 0, 0), "head": (-16, 0, 0),
              "arm_l": (76, 0, -22), "forearm_l": (-6, 0, 0), "arm_r": (76, 0, 22), "forearm_r": (-6, 0, 0),
              "thigh_l": (22, 0, 6), "shin_l": (-38, 0, 0), "thigh_r": (22, 0, -6), "shin_r": (-38, 0, 0),
              "root_loc": (0.0, -0.075, 0.11)}),
        (18, {"spine": (22, 0, 0), "chest": (14, 0, 0), "head": (-14, 0, 0),
              "arm_l": (70, 0, -18), "forearm_l": (-2, 0, 0), "arm_r": (70, 0, 18), "forearm_r": (-2, 0, 0),
              "thigh_l": (18, 0, 4), "shin_l": (-32, 0, 0), "thigh_r": (18, 0, -4), "shin_r": (-32, 0, 0),
              "root_loc": (0.0, -0.06, 0.095)}),
        (27, {}),
    ])


def clip_intro(P_, _default):
    """Heavy titan drop-stomp and intimidating clawed roar entrance (36 f)."""
    return _clip([
        (0, {"spine": (20, 0, 0), "chest": (12, 0, 0), "head": (12, 0, 0),
             "arm_l": (24, 0, -18), "forearm_l": (36, 0, 0), "arm_r": (24, 0, 18), "forearm_r": (36, 0, 0),
             "thigh_l": (28, 0, 6), "shin_l": (-46, 0, 0), "thigh_r": (28, 0, -6), "shin_r": (-46, 0, 0),
             "root_loc": (0.0, -0.09, 0.0)}),
        (11, {"spine": (-14, 0, 0), "chest": (-12, 0, 0), "head": (-18, 0, 0),
              "arm_l": (-12, 0, 68), "forearm_l": (16, 0, 0), "arm_r": (-12, 0, -68), "forearm_r": (16, 0, 0),
              "thigh_l": (4, 0, 3), "shin_l": (-10, 0, 0), "thigh_r": (4, 0, -3), "shin_r": (-10, 0, 0),
              "root_loc": (0.0, 0.04, 0.0)}),
        (19, {"spine": (-6, 0, 0), "chest": (-6, 0, 0), "head": (-8, 0, 0),
              "arm_l": (4, 0, 46), "forearm_l": (22, 0, 0), "arm_r": (4, 0, -46), "forearm_r": (22, 0, 0),
              "root_loc": (0.0, 0.0, 0.02)}),
        (36, {}),
    ])


def clip_ult_release(P_, _default):
    """Earth-shattering twin-fist quake slam, held (36 f)."""
    return _clip([
        (0, {"spine": (-16, 0, 0), "chest": (-14, 0, 0), "head": (-22, 0, 0),
             "arm_l": (-16, 0, 102), "arm_r": (-16, 0, -102), "root_loc": (0.0, 0.08, 0.0)}),
        (8, {"spine": (-22, 0, 0), "chest": (-18, 0, 0), "head": (-18, 0, 0),
             "arm_l": (-12, 0, 130), "forearm_l": (-10, 0, 0), "arm_r": (-12, 0, -130), "forearm_r": (-10, 0, 0),
             "root_loc": (0.0, 0.14, -0.04)}),
        (13, {"spine": (30, 0, 0), "chest": (18, 0, 0), "head": (-14, 0, 0),
              "arm_l": (82, 0, -20), "forearm_l": (-8, 0, 0), "arm_r": (82, 0, 20), "forearm_r": (-8, 0, 0),
              "thigh_l": (26, 0, 8), "shin_l": (-44, 0, 0), "thigh_r": (26, 0, -8), "shin_r": (-44, 0, 0),
              "root_loc": (0.0, -0.09, 0.14)}),
        (22, {"spine": (22, 0, 0), "chest": (14, 0, 0), "head": (-12, 0, 0),
              "arm_l": (76, 0, -16), "forearm_l": (-4, 0, 0), "arm_r": (76, 0, 16), "forearm_r": (-4, 0, 0),
              "thigh_l": (20, 0, 6), "shin_l": (-36, 0, 0), "thigh_r": (20, 0, -6), "shin_r": (-36, 0, 0),
              "root_loc": (0.0, -0.075, 0.12)}),
        (36, {"spine": (16, 0, 0), "chest": (11, 0, 0), "head": (-10, 0, 0),
              "arm_l": (70, 0, -12), "arm_r": (70, 0, 12),
              "thigh_l": (16, 0, 5), "shin_l": (-30, 0, 0), "thigh_r": (16, 0, -5), "shin_r": (-30, 0, 0),
              "root_loc": (0.0, -0.055, 0.09)}),
    ])


OVERRIDES = {
    "idle": clip_idle,
    "attack": clip_attack,
    "intro": clip_intro,
    "ult_release": clip_ult_release,
    "cast": lambda P_, d: _rebase_default(P_, d),
    "hit": lambda P_, d: _rebase_default(P_, d),
    "victory": lambda P_, d: _rebase_default(P_, d),
    "ult_charge": lambda P_, d: _rebase_default(P_, d),
    "ko": lambda P_, d: _rebase_default(P_, d, legs_only=True),
    "dash": lambda P_, d: _rebase_default(P_, d, legs_only=True),
}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    here = os.path.dirname(os.path.abspath(__file__))
    out = argv[0] if argv else os.path.join(here, "..", "..", "..", "assets", "models", "legends", SLUG + ".glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None
    col = lb.new_scene()
    rig = lb.build_rig(P, col, extra_bones=rig_extra())
    mats = lb.make_materials(COLORS)
    build_body(mats, col, rig)
    build_hair(mats, col, rig)
    build_hat(mats, col, rig)
    build_wings(mats, col, rig)
    build_cape(mats, col, rig)
    lb.build_face(P, mats, col, rig)
    frame, glass = lb.build_screen(P, mats, col, rig)
    # Match the canon art's chunky grey metal belly screen bezel instead of gold
    for i, m in enumerate(frame.data.materials):
        if m == mats["gold"]:
            frame.data.materials[i] = mats["metal"]
    # Sync belly screen weights with torso (hips+spine+chest) so fur never pokes through when bending!
    reskin_to_bones(frame, rig, ["hips", "spine", "chest"], power=3.0)
    reskin_to_bones(glass, rig, ["hips", "spine", "chest"], power=3.0)
    lb.author_clips(rig, P, overrides=OVERRIDES)
    for obj in col.objects:
        if obj.type == "MESH":
            print("PART %-14s %6d" % (obj.name, sum(len(p.vertices) - 2 for p in obj.data.polygons)))
    print("LEGEND %s tris: %d bones: %d" % (SLUG, lb.tri_count(col), len(rig.data.bones)))
    if renders:
        # Isolate legend_base.render_previews temp tiles (_tile_*.png / _front768.png) from parallel builds.
        tmp_dir = os.path.join(renders, "_tmp_" + SLUG)
        os.makedirs(tmp_dir, exist_ok=True)
        lb.render_previews("legend_" + SLUG, tmp_dir, col, rig, P,
                           art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"))
        for fn in os.listdir(tmp_dir):
            if fn.startswith("legend_" + SLUG):
                os.replace(os.path.join(tmp_dir, fn), os.path.join(renders, fn))
        try:
            os.rmdir(tmp_dir)
        except OSError:
            pass
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
