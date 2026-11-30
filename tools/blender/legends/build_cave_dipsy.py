"""Кейв-Дипси Титан (2_6_4) - premium Supreme Legend builder.

    blender --background --factory-startup --python tools/blender/legends/build_cave_dipsy.py -- <out.glb> [--renders <dir>]

Canon: assets/art/cave_dipsy.jpg. A broad heavy TITAN in a wide crouched stance:
  - green plush fur with crisp brown spots (conformal fur2 decals snapped to the body) and brown
    "gloves" / "boots" on forearms, paws and shins (Col.R -> fur2)
  - long wild wavy green hair, whole crimson streak strands (Col.R = 1 -> hair2)
  - cow-print top hat (bandage crown/brim + dark conformal cow spots), curved ridged horns, glowing
    green cross antenna on the ant_1/ant_2 chain
  - torn glowing wings: one slab per wing over a polar grid (jagged spikes, ripped holes), black inner
    "flame" panel (wing slot, Col.R = 0) inside the glowing green membrane
  - purple tattered cape (slab grid with torn hem + holes, cape2 inside), gold trim, high collar,
    gold ring clasps and a double gold chain necklace
  - glowing red claws on every paw, heart palm pads, metal belly-screen bezel (Godot draws the cracked
    red glitch screen, violet eyes and the fanged grin)
  - heavy clips: slow weighty idle, two-handed overhead slam attack, stomp intro, quake ult_release.
Helpers here (generic, not in legend_base): lazy grid_slab (closed slab with holes, no vertex deletion),
shell (partial ellipsoid without deletion), decal (conformal patch snapped with a BVH).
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
# Preview colours = scripts/legend_3d.gd PALETTES["cave_dipsy"] (Godot recolours by slot name).
COLORS = {
    "fur": "#469e40", "fur2": "#593820", "hair": "#42bd47", "hair2": "#cc2d35", "skin": "#c2a296",
    "face": "#c2a296", "pad": "#ff2454", "eye": "#cc3bff", "screen": "#b81d33", "dark": "#1f1824",
    "gold": "#e8ba3c", "accent": "#38ff7a", "glow": "#5eff96", "cape": "#5e3099", "cape2": "#381a63",
    "wing": "#15141c", "wing2": "#33ff77", "membrane": "#26e86c", "bandage": "#ebe8e0", "metal": "#7c7088",
    "crystal": "#33ff7a", "pumpkin": "#ff6624", "claw": "#ff2452", "halo": "#5eff96",
}
P = lb.params(
    stance="titan", motion=0.9,
    head_z=1.0, head_r=(0.272, 0.248, 0.246),
    torso_z=0.5, torso_r=(0.272, 0.238, 0.31), belly=0.3,
    hip_z=0.34, leg_x=0.185, leg_r=0.108, foot_r=(0.12, 0.162, 0.074),
    shoulder=(0.25, -0.01, 0.72), elbow=(0.43, -0.05, 0.575), wrist=(0.53, -0.1, 0.43),
    arm_r=0.088, hand_r=0.11,
    ear_base=(0.205, 0.02, 1.06), ear_tip=(0.43, 0.055, 1.27), ear_w=0.108,
    tail=[(0.0, 0.2, 0.33), (0.0, 0.3, 0.29), (0.0, 0.36, 0.22), (0.0, 0.39, 0.15)], tail_r=0.05,
    face_rx=0.205, face_rz=0.162, face_dz=-0.032,
    screen_w=0.27, screen_h=0.19, screen_z=0.5,
)
HC = Vector((0.0, 0.0, P["head_z"]))
CROWN = P["head_z"] + P["head_r"][2]
HAT_BASE = Vector((-0.012, 0.012, CROWN - 0.012))
HAT_TILT = Matrix.Rotation(math.radians(-8.0), 3, "Y")
HAT_H = 0.255
WROOT = Vector((0.11, 0.2, 0.87))
W_OUT = Vector((math.cos(math.radians(14.0)), math.sin(math.radians(14.0)), 0.0))
W_A0, W_A1 = -32.0, 80.0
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
    return root + out * (r * math.cos(a)) + Vector((0.0, 0.0, r * math.sin(a))) + Vector((0.0, 0.12 * r * r, 0.0))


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
    """Chains re-fitted to the broad titan: wings, cape, side hair, antenna above the top hat."""
    extra = {}
    chain = [wing_pt(1.0, r, 38.0) for r in (0.04, 0.32, 0.6, 0.88)]
    cz = P["shoulder"][2] + 0.06
    hz, hx = P["head_z"], P["head_r"][0] * 0.96
    for s, f, sg in (("l", lambda p: tuple(p), 1.0), ("r", mirror, -1.0)):
        for k in range(3):
            extra["wing_%s_%d" % (s, k + 1)] = (f(chain[k]), f(chain[k + 1]), "chest" if k == 0 else "wing_%s_%d" % (s, k), True)
        cp = [(0.24, 0.12, cz), (0.36, 0.2, cz - 0.22), (0.47, 0.24, cz - 0.45), (0.56, 0.24, cz - 0.68)]
        hp = [(hx, -0.02, hz + 0.02), (hx + 0.08, 0.0, hz - 0.2), (hx + 0.15, 0.03, hz - 0.42), (hx + 0.2, 0.06, hz - 0.62)]
        for k in range(3):
            extra["cape_%s_%d" % (s, k + 1)] = (f(cp[k]), f(cp[k + 1]), "chest" if k == 0 else "cape_%s_%d" % (s, k), True)
            extra["hair_%s_%d" % (s, k + 1)] = (f(hp[k]), f(hp[k + 1]), "head" if k == 0 else "hair_%s_%d" % (s, k), True)
    cc = [(0.0, 0.3, cz + 0.01), (0.0, 0.36, cz - 0.22), (0.0, 0.42, cz - 0.45), (0.0, 0.46, cz - 0.68)]
    for k in range(3):
        extra["cape_c_%d" % (k + 1)] = (cc[k], cc[k + 1], "chest" if k == 0 else "cape_c_%d" % k, True)
    a0 = hat_pt(0.0, 0.0, HAT_H + 0.02)
    a1 = a0 + Vector((0.0, 0.0, 0.08))
    a2 = a1 + Vector((0.0, 0.0, 0.12))
    extra["ant_1"] = (tuple(a0), tuple(a1), "head", True)
    extra["ant_2"] = (tuple(a1), tuple(a2), "ant_1", True)
    return extra


# ---------------------------------------------------------------------------------------------
# Generic helpers
# ---------------------------------------------------------------------------------------------
def grid_slab(mb, nu, nv, pos, nrm, thick, keep, slot_of, bones, mask=None, power=3.0):
    """Closed slab over a nu x nv vertex grid. Kept cells get both sides, exposed cell borders get walls
    (jagged edges, torn holes). Vertices are created lazily: no bmesh deletion, so later parts keep their
    vertex ranges. slot_of(i, j, outer) -> slot name."""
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


def shell(mb, center, radii, slot, keep, segs=26, rings=15):
    """Ellipsoid surface keeping only faces whose centre passes keep(c) (lazy vertices, open edges)."""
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
    """BVH of the body built so far (normals recalculated on a copy) for snapping decals."""
    bm = mb.bm.copy()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def decal(mb, tree, near, radius, slot, seed, lift=0.0032, thick=0.007, n=11, wobble=0.24):
    """Organic spot hugging the surface nearest to `near`: centre + mid ring + rim, thin closed slab."""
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
    for f in (0.55, 1.0):
        top, bot = [], []
        for k in range(n):
            a = math.tau * k / n
            w = 1.0 + wobble * math.sin(2 * a + ph[0]) + wobble * 0.6 * math.sin(3 * a + ph[1]) + wobble * 0.3 * math.sin(5 * a + ph[2])
            p = loc + (t1 * math.cos(a) + t2 * math.sin(a)) * radius * f * w
            q, qn, _qi, _qd = tree.find_nearest(p)
            if q is None:
                q, qn = p, nrm
            edge = 0.45 if f == 1.0 else 1.0
            top.append(bm.verts.new(q + qn * lift * edge))
            bot.append(bm.verts.new(q - qn * (thick - lift)))
        rings_top.append(top)
        rings_bot.append(bot)
    ct = bm.verts.new(loc + nrm * (lift + 0.0006))
    cb = bm.verts.new(loc - nrm * (thick - lift))
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((ct, rings_top[0][k], rings_top[0][kn])).material_index = mi
        bm.faces.new((rings_top[0][k], rings_top[1][k], rings_top[1][kn], rings_top[0][kn])).material_index = mi
        bm.faces.new((rings_top[1][kn], rings_top[1][k], rings_bot[1][k], rings_bot[1][kn])).material_index = mi
        bm.faces.new((cb, rings_bot[1][kn], rings_bot[1][k])).material_index = mi


def strand(mb, ctrl, r0, slot, bones, n=8, flat=0.45, tip=0.005, power=4.0, segs=6, wave=0.0, phase=0.0, red=False):
    """Tapered wavy lock; red=True sets Col.R = 1 on the whole strand (hair2 crimson streak)."""
    pts = catmull(ctrl, n)
    if wave:
        axis = (pts[-1] - pts[0]).normalized()
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * 2.3) * (0.25 + 0.75 * t))
    radii = [max(tip, r0 * (1.0 - (i / (n - 1)) ** 1.4)) for i in range(n)]
    up = (pts[0] - HC).normalized()

    def mask(co, i, total):
        t = min(n - 1, i // max(1, segs)) / max(1, n - 1)
        return (1.0 if red else 0.0, 0.0, 0.3 * (1.0 - t))

    v0 = mb.begin()
    lb.sweep(mb, pts, radii, slot, segs=segs, flat=flat, caps=(True, True), up=up)
    mb.end(v0, bones, mask=mask, power=power)


def claw(mb, base, direction, curl, length, r0, n=5):
    """Curved glowing claw: cone along `direction`, tip hooking towards `curl`."""
    d = direction.normalized()
    c = curl.normalized()
    pts = [base + d * (length * t) + c * (length * 0.45 * t * t) for t in [k / (n - 1) for k in range(n)]]
    radii = [max(0.0025, r0 * (1.0 - k / (n - 1)) ** 0.8) for k in range(n)]
    lb.sweep(mb, pts, radii, "claw", segs=6, flat=0.8, caps=(True, True))


def build_screen_face(mats, col, rig):
    """Belly glass with concentric rings: lb.build_screen's single fan dips under the curved belly and
    lets the fur poke through. Same superellipse outline, UV 0..1 and skinning."""
    w, h, zc = P["screen_w"], P["screen_h"], P["screen_z"]
    mb = lb.MeshBuilder("screen_face", mats)
    bm = mb.bm
    mi = mb.slot("screen")
    n = 28
    outline = []
    for k in range(n):
        a = 2.0 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        outline.append((math.copysign(abs(c) ** (1.0 / 3.0), c) * (w * 0.5 - 0.004), math.copysign(abs(s) ** (1.0 / 3.0), s) * (h * 0.5 - 0.004)))
    v0 = mb.begin()
    ctr = bm.verts.new(lb.torso_surface(P, 0.0, zc, out=0.003))
    rings = [[bm.verts.new(lb.torso_surface(P, x * f, zc + y * f, out=0.003)) for x, y in outline] for f in (0.25, 0.5, 0.75, 1.0)]
    for k in range(n):
        kn = (k + 1) % n
        bm.faces.new((ctr, rings[0][k], rings[0][kn])).material_index = mi
        for r in range(3):
            bm.faces.new((rings[r][k], rings[r + 1][k], rings[r + 1][kn], rings[r][kn])).material_index = mi
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            loop[mb.uv].uv = (0.5 + co.x / w, 0.5 + (co.z - zc) / h)
    mb.end(v0, ["hips", "spine"], power=3.0)
    return mb.finish(col, rig, facing=(0.0, -1.0, 0.0))


# ---------------------------------------------------------------------------------------------
# Body
# ---------------------------------------------------------------------------------------------
def _arm_t(co):
    """(t along shoulder->wrist, distance to that line) for the arm on the vertex's side."""
    sg = 1.0 if co.x >= 0 else -1.0
    a = Vector((P["shoulder"][0] * sg, P["shoulder"][1], P["shoulder"][2]))
    b = Vector((P["wrist"][0] * sg, P["wrist"][1], P["wrist"][2]))
    ab = b - a
    t = (co - a).dot(ab) / ab.length_squared
    return t, (co - (a + ab * max(0.0, min(1.0, t)))).length


def fur_mask(co, i, n):
    t, dist = _arm_t(co)
    glove = lb.smoothstep(0.52, 0.66, t) * (1.0 if dist < P["arm_r"] * 2.4 else 0.0)
    boot = lb.smoothstep(0.235, 0.165, co.z) * (1.0 if abs(co.x) > 0.06 else 0.0)
    crev = lb.smoothstep(0.3, 0.2, co.z) * 0.25
    return (max(glove, boot), 0.0, crev)


SPOTS_TORSO = [  # (x, z, front(+1)/back(-1), radius)
    (0.235, 0.33, 1, 0.07), (-0.25, 0.38, 1, 0.075), (0.3, 0.55, 1, 0.05), (-0.19, 0.67, 1, 0.045),
    (0.17, 0.7, 1, 0.032), (-0.09, 0.27, 1, 0.042), (0.11, 0.235, 1, 0.03), (-0.3, 0.52, 1, 0.035),
    (0.12, 0.55, -1, 0.075), (-0.16, 0.4, -1, 0.08), (0.0, 0.7, -1, 0.05), (-0.24, 0.64, -1, 0.05),
    (0.27, 0.36, -1, 0.06),
]
SPOTS_LIMB = [  # (part, t along the part axis, angle from the front towards the outside (deg), radius)
    ("arm", 0.28, 40.0, 0.04), ("arm", 0.5, -30.0, 0.032), ("arm", 0.4, 120.0, 0.035),
    ("thigh", 0.3, 30.0, 0.055), ("thigh", 0.55, -45.0, 0.04), ("thigh", 0.35, 120.0, 0.045),
]


def build_body(mats, col, rig):
    mb = lb.MeshBuilder("body", mats)
    lb.build_base_body(mb, P, fur_mask=fur_mask)
    tree = body_tree(mb)
    # Crisp brown spots (art: big organic patches on belly flanks, back, upper arms and thighs).
    v0 = mb.begin()
    for k, (x, z, fb, r) in enumerate(SPOTS_TORSO):
        p = lb.torso_surface(P, x, z, out=0.01)
        decal(mb, tree, (p.x, p.y * fb, p.z), r, "fur2", 100 + k)
    mb.end(v0, ["hips", "spine", "chest"], power=3.0)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        sh = Vector((P["shoulder"][0] * sign, P["shoulder"][1], P["shoulder"][2]))
        el = Vector((P["elbow"][0] * sign, P["elbow"][1], P["elbow"][2]))
        hip = Vector((P["leg_x"] * sign, 0.0, P["hip_z"] + 0.02))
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
        # Paw claws: 4 thick hooked claws around the front-bottom rim + a thumb claw.
        wr = Vector((P["wrist"][0] * sign, P["wrist"][1], P["wrist"][2]))
        hc = wr + Vector((0.032 * sign, -0.008, -0.05))
        hr = P["hand_r"]
        v0 = mb.begin()
        for k in range(4):
            u = -0.75 + 0.5 * k
            base_dir = Vector((u * 0.55 * sign + 0.25 * sign, -0.55, -0.85)).normalized()
            base = hc + Vector((base_dir.x * hr * 0.92, base_dir.y * hr * 0.82, base_dir.z * hr))
            claw(mb, base, Vector((base_dir.x * 0.6, -0.35, -1.0)), Vector((0.0, -1.0, 0.25)), 0.078 - 0.01 * abs(u), 0.021)
        tb = hc + Vector((-0.07 * sign, -0.06, -0.01))
        claw(mb, tb, Vector((-0.6 * sign, -0.7, -0.3)), Vector((0.3 * sign, -0.2, -1.0)), 0.06, 0.018)
        mb.end(v0, "hand_" + s)
        # Heart pad on the palm (art: red heart on the raised paw).
        pad_n = Vector((0.15 * sign, -1.0, -0.35)).normalized()
        palm = hc + pad_n * hr * 0.84
        side = Vector((0.0, 0.0, 1.0)).cross(pad_n).normalized()
        v0 = mb.begin()
        for dx, dz, rr in ((0.015, 0.012, 0.019), (-0.015, 0.012, 0.019), (0.0, -0.008, 0.02)):
            lb.disc(mb, palm + side * dx + Vector((0.0, 0.0, dz)), pad_n, rr, rr * (1.15 if dz < 0 else 1.0), "pad", segs=10, depth=0.005)
        mb.end(v0, "hand_" + s)
        # Toe claws: 4 big claws curving down to the ground.
        fr = P["foot_r"]
        fc = Vector((P["leg_x"] * sign * 1.07, -0.028, fr[2] * 0.95))
        v0 = mb.begin()
        for k in range(4):
            u = -0.72 + 0.48 * k
            base = fc + Vector((u * fr[0] * 0.95, -fr[1] * 0.86 * math.cos(u * 0.75), -0.01))
            claw(mb, base, Vector((u * 0.4, -1.0, 0.25)), Vector((0.0, -0.2, -1.0)), 0.075, 0.022)
        mb.end(v0, "foot_" + s)
        # Fluffy elbow + cheek tufts for the heavy plush silhouette.
        v0 = mb.begin()
        el = Vector((P["elbow"][0] * sign, P["elbow"][1], P["elbow"][2]))
        for k in range(2):
            p0 = el + Vector((0.03 * sign, 0.05, 0.01 - 0.03 * k))
            lb.sweep(mb, [p0, p0 + Vector((0.05 * sign, 0.04, -0.02)), p0 + Vector((0.08 * sign, 0.05, -0.06))],
                     [0.03, 0.02, 0.004], "fur", segs=6, flat=0.5)
        mb.end(v0, ["arm_" + s, "forearm_" + s], power=4.0)
    v0 = mb.begin()
    for sign in (1.0, -1.0):
        for k in range(2):
            p0 = Vector((0.2 * sign, -0.16 + 0.05 * k, P["head_z"] - 0.1 - 0.03 * k))
            lb.sweep(mb, [p0, p0 + Vector((0.05 * sign, -0.01, -0.03)), p0 + Vector((0.085 * sign, 0.0, -0.075))],
                     [0.032, 0.022, 0.004], "fur", segs=6, flat=0.5)
    mb.end(v0, "head")
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Hair
# ---------------------------------------------------------------------------------------------
def build_hair(mats, col, rig):
    mb = lb.MeshBuilder("hair", mats)
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]

    def keep(c):
        if c.y < -ry * 0.3 and c.z < hz + rz * 0.56 and abs(c.x) < rx * 0.94:
            return False
        return not (c.z < hz - rz * 0.48 and c.y < ry * 0.35)

    v0 = mb.begin()
    shell(mb, (0.0, 0.02, hz + 0.018), (rx * 1.12, ry * 1.12, rz * 1.1), "hair", keep, segs=24, rings=14)
    mb.end(v0, "head")
    front = ["head", "hair_f_1", "hair_f_2"]
    # Chunky bangs under the hat brim, one lock dropping between the eyes.
    for k, (u, low, sw, rad, red) in enumerate((
            (-0.95, 0.0, -0.05, 0.06, False), (-0.6, 0.06, -0.05, 0.068, True), (-0.22, 0.075, -0.03, 0.066, False),
            (0.06, -0.005, 0.0, 0.045, False), (0.3, 0.075, 0.035, 0.066, True), (0.64, 0.06, 0.05, 0.068, False),
            (0.96, 0.0, 0.06, 0.06, False))):
        ang = u * 1.02
        root = Vector((math.sin(ang) * rx * 0.88, -math.cos(ang) * ry * 0.9, hz + rz * 0.84 - abs(u) * 0.045))
        ctrl = [root, root + Vector((sw * 0.45, -0.075, (hz + low - root.z) * 0.42)),
                Vector((root.x + sw, -ry * 1.12 + abs(u) * 0.055, hz + low))]
        strand(mb, ctrl, rad, "hair", front, n=7, flat=0.3, segs=6, red=red)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        chain = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]
        # Face-framing curtains falling in front of the shoulders down to the belly.
        for rxm, rym, drop, rad, wv, ph, red in ((0.86, -0.42, 0.5, 0.072, 0.06, 0.4, False),
                                                 (0.93, -0.22, 0.56, 0.078, 0.075, 1.8, True),
                                                 (0.98, -0.02, 0.6, 0.082, 0.08, 3.1, False)):
            root = Vector((sign * rx * rxm, ry * rym, hz + 0.04))
            ctrl = [root, root + Vector((sign * 0.07, -0.05, -drop * 0.28)), root + Vector((sign * 0.13, -0.04, -drop * 0.58)),
                    root + Vector((sign * 0.18, -0.01, -drop * 0.86)), root + Vector((sign * 0.24, 0.02, -drop))]
            strand(mb, ctrl, rad, "hair", chain, n=8, flat=0.48, wave=wv, phase=ph, red=red)
        # Big wild volume flaring out behind the ears (art: wider than the shoulders).
        for rxm, rym, dz, drop, fx, rad, ph, red in ((0.95, 0.14, 0.05, 0.5, 0.3, 0.092, 0.6, False),
                                                     (0.95, 0.36, 0.03, 0.62, 0.38, 0.096, 2.2, True),
                                                     (0.9, 0.56, 0.0, 0.7, 0.36, 0.09, 3.8, False)):
            root = Vector((sign * rx * rxm, ry * rym, hz + dz))
            ctrl = [root, root + Vector((sign * fx * 0.35, 0.04, -drop * 0.25)), root + Vector((sign * fx * 0.75, 0.07, -drop * 0.56)),
                    root + Vector((sign * fx, 0.06, -drop * 0.84)), root + Vector((sign * (fx + 0.05), 0.03, -drop))]
            strand(mb, ctrl, rad, "hair", chain + ["hair_b_2"], n=8, flat=0.5, wave=0.085, phase=ph, red=red)
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    for k in range(9):
        u = -1.0 + 2.0 * k / 8.0
        ang = math.pi + u * 1.05
        root = Vector((math.sin(ang) * rx * 0.96, -math.cos(ang) * ry * 0.96, hz + 0.08 + 0.04 * math.cos(u * 1.4)))
        spread = u * 0.42
        length = 0.86 - abs(u) * 0.14 + rng.uniform(-0.03, 0.03)
        ctrl = [root, root + Vector((spread * 0.22, 0.14, -length * 0.24)), root + Vector((spread * 0.55, 0.2, -length * 0.54)),
                root + Vector((spread * 0.86, 0.2, -length * 0.84)), root + Vector((spread * 1.05, 0.15, -length))]
        strand(mb, ctrl, 0.104 - abs(u) * 0.012, "hair", back, n=8, flat=0.5, wave=0.07, phase=k * 1.15, red=(k % 3 == 1))
    # Hair tuft on the tail (art: green/red locks hanging between the legs).
    tail = ["hips", "tail_1", "tail_2", "tail_3"]
    for k, (sx, red) in enumerate(((-0.035, False), (0.03, True), (0.0, False))):
        root = Vector(P["tail"][1]) + Vector((sx, 0.0, 0.01))
        ctrl = [root, root + Vector((sx * 1.5, 0.03, -0.1)), root + Vector((sx * 2.2 - 0.02, 0.0, -0.22)),
                root + Vector((sx * 2.5 + 0.02, -0.04, -0.3))]
        strand(mb, ctrl, 0.05, "hair", tail, n=7, flat=0.5, wave=0.03, phase=k * 1.7, red=red)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Cow-print top hat, horns, cross antenna
# ---------------------------------------------------------------------------------------------
def blob_uv(u0, v0, ru, rv, n=11, seed=0, wobble=0.24):
    r = random.Random(seed)
    p = [r.uniform(0.0, math.tau) for _ in range(3)]
    out = []
    for i in range(n):
        a = math.tau * i / n
        w = 1.0 + wobble * math.sin(2 * a + p[0]) + wobble * 0.55 * math.sin(3 * a + p[1]) + wobble * 0.25 * math.sin(4 * a + p[2])
        out.append((u0 + math.cos(a) * ru * w, v0 + math.sin(a) * rv * w))
    return out


def uv_patch(mb, ring, ev_pt, ev_nrm, slot, lift=0.0035, thick=0.005):
    """Raised plaque over a parametric surface (cow spots on the hat)."""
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
    nu, nv = 24, 7

    def crown_r(v):
        return 0.148 - 0.014 * math.sin(v * math.pi * 0.85) + 0.028 * v ** 1.6

    def crown_pt(u, v):
        r = crown_r(v)
        return hat_pt(math.cos(u) * r * 1.04, math.sin(u) * r * 0.96, 0.015 + v * HAT_H)

    def crown_n(u, v):
        return hat_dir(math.cos(u) / 1.04, math.sin(u) / 0.96, 0.0)

    def brim_z(u, v):
        return 0.018 + 0.06 * math.cos(u) ** 2 * v ** 1.35 - 0.02 * max(0.0, -math.sin(u)) * v + 0.024 * max(0.0, math.sin(u)) * v

    def brim_pt(u, v, dz=0.0):
        r = 0.138 + v * 0.14
        return hat_pt(math.cos(u) * r * 1.08, math.sin(u) * r * 0.98, brim_z(u, v) + dz)

    def brim_n(u, v):
        return hat_dir(-0.22 * math.cos(u) * v, 0.08 * math.sin(u) * v, 1.0)

    v0 = mb.begin()
    rings = [[bm.verts.new(crown_pt(math.tau * i / nu, j / (nv - 1))) for i in range(nu)] for j in range(nv)]
    for j in range(nv - 1):
        for i in range(nu):
            k = (i + 1) % nu
            bm.faces.new((rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i])).material_index = mi_w
    # Dark lid (art: black top) with a rounded rim.
    lid = [bm.verts.new(hat_pt(math.cos(math.tau * i / nu) * 0.15, math.sin(math.tau * i / nu) * 0.138, 0.015 + HAT_H + 0.01)) for i in range(nu)]
    top = bm.verts.new(hat_pt(0.0, 0.0, 0.015 + HAT_H + 0.016))
    bot = bm.verts.new(hat_pt(0.0, 0.0, 0.01))
    for i in range(nu):
        k = (i + 1) % nu
        bm.faces.new((rings[-1][i], rings[-1][k], lid[k], lid[i])).material_index = mi_d
        bm.faces.new((lid[i], lid[k], top)).material_index = mi_d
        bm.faces.new((bot, rings[0][k], rings[0][i])).material_index = mi_w
    nr = 4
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
    band = [crown_pt(math.tau * i / 24, 0.06) + crown_n(math.tau * i / 24, 0.06) * 0.004 for i in range(25)]
    lb.sweep(mb, band, 0.011, "dark", segs=5, flat=0.5, caps=(False, False), up=hat_dir(0.0, 0.0, 1.0))
    # Cow print (front = u -pi/2): big black patches over the white crown and brim.
    for k, (u0, sv, ru, rv) in enumerate(((-1.85, 0.72, 0.46, 0.2), (-1.2, 0.42, 0.44, 0.2), (-1.75, 0.27, 0.3, 0.12),
                                          (-1.05, 0.85, 0.3, 0.12), (-0.45, 0.6, 0.45, 0.22), (-2.5, 0.5, 0.42, 0.24),
                                          (0.25, 0.3, 0.42, 0.18), (2.85, 0.72, 0.4, 0.2), (1.15, 0.62, 0.5, 0.24),
                                          (1.95, 0.32, 0.46, 0.2))):
        ring = [(u, max(0.14, min(0.94, v))) for u, v in blob_uv(u0, sv, ru, rv, seed=101 + k)]
        uv_patch(mb, ring, crown_pt, crown_n, "dark")
    for k, (u0, sv, ru, rv) in enumerate(((-1.95, 0.55, 0.36, 0.28), (-1.15, 0.5, 0.34, 0.26), (-0.3, 0.58, 0.34, 0.26),
                                          (-2.75, 0.55, 0.34, 0.26), (1.55, 0.55, 0.44, 0.28))):
        ring = [(u, max(0.12, min(0.9, v))) for u, v in blob_uv(u0, sv, ru, rv, n=9, seed=201 + k)]
        uv_patch(mb, ring, lambda u, v: brim_pt(u, v, 0.0075), brim_n, "dark")
    mb.end(v0, "head")
    # Curved ridged horns from under the brim: out, up and hooking inwards (dark, brown ridges via Col.R).
    for sign in (1.0, -1.0):
        ctrl = [hat_pt(sign * 0.12, 0.0, 0.0), hat_pt(sign * 0.25, -0.02, 0.05), hat_pt(sign * 0.3, -0.035, 0.16),
                hat_pt(sign * 0.27, -0.045, 0.27), hat_pt(sign * 0.2, -0.05, 0.34)]
        pts = catmull(ctrl, 14)
        radii = [max(0.004, 0.052 * (1.0 - i / 13.0) ** 0.75 * (1.0 + 0.09 * math.sin(i * 2.6) * math.sin(math.pi * i / 13.0)))
                 for i in range(14)]

        def horn_mask(co, i, n):
            ring = i // 8
            return (0.35 + 0.65 * (ring % 2), 0.0, 0.0)

        v0 = mb.begin()
        lb.sweep(mb, pts, radii, "dark", segs=8, flat=0.92, caps=(True, True))
        mb.end(v0, "head", mask=horn_mask)
    # Glowing cross antenna: dark stem on the lid, cross with bulbed (botonnee) ends.
    base = hat_pt(0.0, 0.0, HAT_H + 0.02)
    up = Vector((0.0, 0.0, 1.0))
    mid = base + up * 0.115
    v0 = mb.begin()
    lb.sweep(mb, [base - up * 0.01, base + up * 0.03], 0.014, "dark", segs=6)
    lb.sweep(mb, [base + up * 0.02, base + up * 0.07, mid, mid + up * 0.06, mid + up * 0.075],
             [0.017, 0.014, 0.014, 0.016, 0.019], "glow", segs=8, flat=0.7, up=(0.0, -1.0, 0.0))
    side = Vector((1.0, 0.0, 0.0))
    lb.sweep(mb, [mid - side * 0.075, mid - side * 0.06, mid, mid + side * 0.06, mid + side * 0.075],
             [0.019, 0.016, 0.014, 0.016, 0.019], "glow", segs=8, flat=0.7, up=(0.0, -1.0, 0.0))
    mb.end(v0, ["ant_1", "ant_2"], mask=lambda co, i, n: (0.0, 0.8, 0.0), power=3.5)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Torn glowing wings
# ---------------------------------------------------------------------------------------------
W_ENV = [(-32.0, 0.5), (-12.0, 0.62), (10.0, 0.74), (30.0, 0.84), (50.0, 0.92), (66.0, 1.0), (80.0, 0.74)]
W_JAG = [1.1, 0.86, 0.68, 0.9]


def _env(a):
    for (a0, r0), (a1, r1) in zip(W_ENV, W_ENV[1:]):
        if a <= a1:
            t = (a - a0) / (a1 - a0)
            return r0 + (r1 - r0) * t
    return W_ENV[-1][1]


def build_wings(mats, col, rig):
    mb = lb.MeshBuilder("wings", mats)
    na, nr = 25, 9
    wr = random.Random(77)
    jag = [W_JAG[i % 4] * (1.0 + wr.uniform(-0.06, 0.06)) for i in range(na)]
    jag[0] = 0.8
    jag[-1] = 1.0
    black = [0.36 + (0.32 if i % 4 == 2 else 0.08 if i % 4 in (1, 3) else 0.0) for i in range(na)]
    holes = {(5, 6), (9, 5), (14, 6), (18, 5), (21, 6), (11, 7)}
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]

        def ang(i):
            return W_A0 + (W_A1 - W_A0) * i / (na - 1)

        def pos(i, j, sign=sign):
            v = j / (nr - 1)
            r = 0.035 + _env(ang(i)) * (v ** 0.95) * (1.0 + (jag[i] - 1.0) * v ** 2.2)
            return wing_pt(sign, r, ang(i))

        def nrm(i, j, sign=sign):
            a = math.radians(ang(i))
            out = Vector((W_OUT.x * sign, W_OUT.y, 0.0))
            tan_r = out * math.cos(a) + Vector((0.0, 0.0, math.sin(a)))
            tan_a = out * -math.sin(a) + Vector((0.0, 0.0, math.cos(a)))
            return tan_r.cross(tan_a).normalized()

        def keep(i, j):
            return (i, j) not in holes

        def slot_of(i, j):
            v = (j + 0.5) / (nr - 1)
            return "wing" if v < black[i] or v < black[i + 1] * 0.92 else "membrane"

        def mask(co, i, n):
            return (0.0, 0.7 if (i * 2654435761) % 41 < 2 else 0.0, 0.0)

        grid_slab(mb, na, nr, pos, nrm, 0.014, keep, lambda i, j, outer: slot_of(i, j), bones, mask=mask, power=3.0)
        # Dark bony leading edge along the upper rim + root knuckle.
        edge = [pos(na - 1, j) for j in range(nr)]
        v0 = mb.begin()
        lb.sweep(mb, edge, [0.028 - 0.022 * j / (nr - 1) for j in range(nr)], "wing", segs=6, flat=0.8)
        lb.ellipsoid(mb, wing_pt(sign, 0.04, 30.0), (0.045, 0.04, 0.045), "wing", segs=8, rings=6)
        mb.end(v0, bones, power=3.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Tattered cape, collar, clasps, chain
# ---------------------------------------------------------------------------------------------
def build_cape(mats, col, rig):
    mb = lb.MeshBuilder("cape", mats)
    nu, nv = 27, 12
    z_top = 0.81
    cr = random.Random(31)
    hem = []
    for i in range(nu):
        u = i / (nu - 1)
        e = min(u, 1.0 - u)
        if e < 0.1:
            hem.append(0.035 + e * 0.35)
        else:
            tooth = (0.0, 0.07, 0.13, 0.05)[i % 4]
            hem.append(0.08 + tooth + 0.04 * math.sin(u * 17.0) + cr.uniform(-0.015, 0.015))
    holes = {(5, 9), (8, 10), (13, 9), (17, 10), (20, 9), (11, 7)}

    def theta(i, j):
        u = i / (nu - 1)
        v = j / (nv - 1)
        th_max = math.radians(92.0 + 22.0 * v * v)
        return -th_max + 2.0 * th_max * u

    def pos(i, j):
        v = j / (nv - 1)
        th = theta(i, j)
        z = z_top + (hem[i] - z_top) * v
        r = 0.27 + 0.36 * v ** 0.9 + 0.038 * math.sin(th * 7.0 + 0.3) * v ** 1.1 + 0.03 * (1.0 - v) * math.cos(th) ** 2
        cy = 0.04 + 0.1 * v
        return Vector((math.sin(th) * r, cy + math.cos(th) * r, z))

    def nrm(i, j):
        th = theta(i, j)
        return Vector((math.sin(th), math.cos(th), 0.0))

    bones = ["chest", "cape_l_1", "cape_l_2", "cape_l_3", "cape_c_1", "cape_c_2", "cape_c_3", "cape_r_1", "cape_r_2", "cape_r_3"]
    grid_slab(mb, nu, nv, pos, nrm, 0.014, lambda i, j: (i, j) not in holes,
              lambda i, j, outer: "cape" if outer else "cape2", bones, power=4.0)
    v0 = mb.begin()
    for i, sg in ((0, -1.0), (nu - 1, 1.0)):
        edge = [pos(i, j) + nrm(i, j) * 0.004 for j in range(nv)]
        lb.sweep(mb, edge, 0.013, "gold", segs=6, flat=0.55)
        corner = [pos(k, nv - 1) + Vector((0.0, 0.0, 0.01)) for k in (range(0, 4) if i == 0 else range(nu - 4, nu))]
        lb.sweep(mb, corner, 0.012, "gold", segs=6, flat=0.55, up=(0.0, 0.0, 1.0))
    mb.end(v0, bones, power=4.0)
    # High villain collar behind the neck: pointed flares at the sides, gold rim.
    v0 = mb.begin()
    pts, ws = [], []
    for i in range(17):
        u = -1.0 + 2.0 * i / 16
        th = math.radians(u * 122.0)
        flare = 0.08 + 0.07 * math.exp(-((abs(u) - 0.66) / 0.26) ** 2) + 0.025 * math.cos(th) ** 2
        rc = 0.22 + 0.04 * (1.0 - abs(u) * 0.4)
        pts.append(Vector((math.sin(th) * rc, 0.02 + math.cos(th) * rc * 0.92, 0.83 + flare * 0.45)))
        ws.append(flare)
    lb.card(mb, pts, ws, "cape", thick=0.014, side=(0.0, 0.0, 1.0), across=3, bend=-0.18)
    lb.sweep(mb, [p + Vector((0.0, 0.0, w * 0.52)) for p, w in zip(pts, ws)], 0.011, "gold", segs=6)
    # Shoulder mantle joining the collar to the clasps.
    for sign in (1.0, -1.0):
        sp = [Vector((sign * 0.15, -0.17, 0.79)), Vector((sign * 0.24, -0.08, 0.81)), Vector((sign * 0.3, 0.05, 0.79)),
              Vector((sign * 0.27, 0.17, 0.78))]
        lb.card(mb, sp, [0.06, 0.1, 0.11, 0.09], "cape", thick=0.014, side=(0.0, 0.0, 1.0), across=3, bend=0.1)
        lb.sweep(mb, [p + Vector((0.0, 0.0, -0.05)) for p in sp[:3]], 0.0095, "gold", segs=6)
    # Gold ring clasps + double gold chain (bumpy sweep reads as links at game scale).
    clasps = []
    for sign in (1.0, -1.0):
        c = lb.torso_surface(P, 0.14 * sign, 0.765, out=0.022)
        n = Vector((sign * 0.3, -1.0, 0.25)).normalized()
        ring = [c + (Vector((1.0, 0.0, 0.0)) * math.cos(a) + Vector((0.0, 0.0, 1.0)) * math.sin(a)) * 0.032
                for a in [math.tau * k / 16 for k in range(17)]]
        lb.sweep(mb, ring, 0.0085, "gold", segs=6, caps=(False, False), up=n)
        lb.disc(mb, c, n, 0.018, 0.018, "gold", segs=10, depth=0.006)
        clasps.append(c)
    for sag, lift in ((0.07, 0.016), (0.115, 0.02)):
        pts = []
        for k in range(29):
            t = k / 28
            u = t * 2.0 - 1.0
            pts.append(lb.torso_surface(P, -0.14 + 0.28 * t, 0.765 - sag * (1.0 - u * u), out=lift))
        radii = [0.0085 if k % 2 == 0 else 0.0055 for k in range(29)]
        lb.sweep(mb, pts, radii, "gold", segs=6, twist=math.pi * 6.0)
    mb.end(v0, ["chest", "neck"], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
# Heavy titan clips
# ---------------------------------------------------------------------------------------------
def _clip(keys):
    R = lb.rest_pose(P)
    return [(f, lb._rel(R, d)) for f, d in keys]


def clip_idle(P_, _default):
    """Slow heavy breathing crouch: chest heaves, weight shifts, claws flex (72 f, loops)."""
    lean = {"spine": (-2.5, 0, 1.2), "chest": (-3.5, 0, 1.5), "head": (2.5, 3.0, -1.5), "arm_l": (3.0, 0, 4.5),
            "forearm_l": (4.0, 0, 0), "arm_r": (3.0, 0, -4.5), "forearm_r": (4.0, 0, 0), "thigh_l": (2.0, 0, 0),
            "shin_l": (-4.0, 0, 0), "thigh_r": (2.0, 0, 0), "shin_r": (-4.0, 0, 0), "root_loc": (0.0, 0.012, 0.0)}
    mirror_lean = dict(lean, spine=(-2.5, 0, -1.2), chest=(-3.5, 0, -1.5), head=(2.5, -3.0, 1.5))
    sink = {"spine": (3.0, 0, 0), "chest": (2.0, 0, 0), "head": (-3.0, 0, 0), "arm_l": (-2.0, 0, -2.5), "forearm_l": (-3.0, 0, 0),
            "arm_r": (-2.0, 0, 2.5), "forearm_r": (-3.0, 0, 0), "thigh_l": (-3.0, 0, 0), "shin_l": (-5.0, 0, 0),
            "thigh_r": (-3.0, 0, 0), "shin_r": (-5.0, 0, 0), "root_loc": (0.0, -0.014, 0.008)}
    return _clip([(0, {}), (18, lean), (36, sink), (54, mirror_lean), (72, {})])


def clip_attack(P_, _default):
    """Two-handed overhead slam: heavy wind-up, heave, ground impact, shock hold, recover (27 f)."""
    return _clip([
        (0, {}),
        (8, {"spine": (-16, 0, 0), "chest": (-14, 0, 0), "head": (-14, 0, 0), "arm_l": (42, 0, 118), "forearm_l": (48, 0, 0),
             "arm_r": (42, 0, -118), "forearm_r": (48, 0, 0), "thigh_l": (16, 0, 6), "shin_l": (-28, 0, 0),
             "thigh_r": (16, 0, -6), "shin_r": (-28, 0, 0), "root_loc": (0.0, -0.04, -0.04)}),
        (10, {"spine": (-10, 0, 0), "chest": (-8, 0, 0), "head": (-8, 0, 0), "arm_l": (65, 0, 110), "forearm_l": (24, 0, 0),
              "arm_r": (65, 0, -110), "forearm_r": (24, 0, 0), "thigh_l": (8, 0, 4), "shin_l": (-14, 0, 0),
              "thigh_r": (8, 0, -4), "shin_r": (-14, 0, 0), "root_loc": (0.0, 0.055, 0.02)}),
        (13, {"spine": (28, 0, 0), "chest": (18, 0, 0), "head": (-16, 0, 0), "arm_l": (88, 0, -16), "forearm_l": (12, 0, 0),
              "arm_r": (88, 0, 16), "forearm_r": (12, 0, 0), "thigh_l": (26, 0, 8), "shin_l": (-44, 0, 0),
              "thigh_r": (26, 0, -8), "shin_r": (-44, 0, 0), "root_loc": (0.0, -0.085, 0.11)}),
        (18, {"spine": (24, 0, 0), "chest": (15, 0, 0), "head": (-14, 0, 0), "arm_l": (82, 0, -14), "forearm_l": (16, 0, 0),
              "arm_r": (82, 0, 14), "forearm_r": (16, 0, 0), "thigh_l": (22, 0, 6), "shin_l": (-38, 0, 0),
              "thigh_r": (22, 0, -6), "shin_r": (-38, 0, 0), "root_loc": (0.0, -0.07, 0.095)}),
        (27, {}),
    ])


def clip_intro(P_, _default):
    """Drop-stomp and clawed roar entrance (36 f)."""
    return _clip([
        (0, {"spine": (22, 0, 0), "chest": (14, 0, 0), "head": (12, 0, 0), "arm_l": (25, 0, -18), "forearm_l": (45, 0, 0),
             "arm_r": (25, 0, 18), "forearm_r": (45, 0, 0), "thigh_l": (32, 0, 8), "shin_l": (-52, 0, 0),
             "thigh_r": (32, 0, -8), "shin_r": (-52, 0, 0), "root_loc": (0.0, -0.095, 0.0)}),
        (11, {"spine": (-14, 0, 0), "chest": (-12, 0, 0), "head": (-18, 0, 0), "arm_l": (18, 0, 62), "forearm_l": (32, 0, 0),
              "arm_r": (18, 0, -62), "forearm_r": (32, 0, 0), "thigh_l": (4, 0, 4), "shin_l": (-10, 0, 0),
              "thigh_r": (4, 0, -4), "shin_r": (-10, 0, 0), "root_loc": (0.0, 0.04, 0.0)}),
        (19, {"spine": (-6, 0, 0), "chest": (-6, 0, 0), "head": (-8, 0, 0), "arm_l": (24, 0, 42), "forearm_l": (38, 0, 0),
              "arm_r": (24, 0, -42), "forearm_r": (38, 0, 0), "root_loc": (0.0, 0.0, 0.02)}),
        (36, {}),
    ])


def clip_ult_release(P_, _default):
    """Earth-shattering twin-fist quake slam, held (36 f)."""
    return _clip([
        (0, {"spine": (-16, 0, 0), "chest": (-14, 0, 0), "head": (-22, 0, 0), "arm_l": (20, 0, 96), "arm_r": (20, 0, -96),
             "root_loc": (0.0, 0.08, 0.0)}),
        (8, {"spine": (-22, 0, 0), "chest": (-18, 0, 0), "head": (-18, 0, 0), "arm_l": (45, 0, 128), "forearm_l": (38, 0, 0),
             "arm_r": (45, 0, -128), "forearm_r": (38, 0, 0), "root_loc": (0.0, 0.14, -0.04)}),
        (13, {"spine": (32, 0, 0), "chest": (20, 0, 0), "head": (-14, 0, 0), "arm_l": (92, 0, -14), "forearm_l": (10, 0, 0),
              "arm_r": (92, 0, 14), "forearm_r": (10, 0, 0), "thigh_l": (30, 0, 10), "shin_l": (-50, 0, 0),
              "thigh_r": (30, 0, -10), "shin_r": (-50, 0, 0), "root_loc": (0.0, -0.1, 0.14)}),
        (22, {"spine": (24, 0, 0), "chest": (15, 0, 0), "head": (-12, 0, 0), "arm_l": (84, 0, -10), "forearm_l": (14, 0, 0),
              "arm_r": (84, 0, 10), "forearm_r": (14, 0, 0), "thigh_l": (24, 0, 8), "shin_l": (-40, 0, 0),
              "thigh_r": (24, 0, -8), "shin_r": (-40, 0, 0), "root_loc": (0.0, -0.08, 0.12)}),
        (36, {"spine": (18, 0, 0), "chest": (12, 0, 0), "head": (-10, 0, 0), "arm_l": (76, 0, -8), "arm_r": (76, 0, 8),
              "thigh_l": (20, 0, 6), "shin_l": (-34, 0, 0), "thigh_r": (20, 0, -6), "shin_r": (-34, 0, 0),
              "root_loc": (0.0, -0.06, 0.09)}),
    ])


OVERRIDES = {"idle": clip_idle, "attack": clip_attack, "intro": clip_intro, "ult_release": clip_ult_release}
_base_default_clips = lb.default_clips


def _clips_with_overrides(P_):
    """lb.render_previews/set_pose read lb.default_clips: route them to the bespoke clips too."""
    clips = _base_default_clips(P_)
    for name, fn in OVERRIDES.items():
        clips[name] = fn(P_, clips.get(name))
    return clips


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
    old_mesh = glass.data
    bpy.data.objects.remove(glass, do_unlink=True)
    bpy.data.meshes.remove(old_mesh)
    build_screen_face(mats, col, rig)
    # Art: chunky grey metal bezel around the cracked screen instead of the gold rim.
    for i, m in enumerate(frame.data.materials):
        if m == mats["gold"]:
            frame.data.materials[i] = mats["metal"]
    lb.default_clips = _clips_with_overrides
    lb.author_clips(rig, P, overrides=OVERRIDES)
    for obj in col.objects:
        if obj.type == "MESH":
            print("PART %-14s %6d" % (obj.name, sum(len(p.vertices) - 2 for p in obj.data.polygons)))
    print("LEGEND %s tris: %d bones: %d" % (SLUG, lb.tri_count(col), len(rig.data.bones)))
    if renders:
        lb.render_previews("legend_" + SLUG, renders, col, rig, P,
                           art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"))
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
