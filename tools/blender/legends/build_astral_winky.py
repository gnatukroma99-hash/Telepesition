"""Астрал-Винки Затмение (8_9_4) - premium Supreme Legend, the REFERENCE legend for the other builders.

    blender --background --factory-startup --python tools/blender/legends/build_astral_winky.py -- <out.glb> [--renders <dir>]

Canon: assets/art/astral_winky.jpg. Recipe for a premium legend on top of legend_base:
  1. params(): proportions + stance; extra bone chains for bespoke dangling parts (here 4 tentacles).
  2. One MeshBuilder per material family (body / hair / wings / cape): fewer draw calls, clean outlines.
  3. Hair = shell (hood with a face window) + bangs + side locks + back mane: tapered flattened strands
     (lb.sweep with flat < 1, `up` = radial direction) along Catmull-Rom curves with waves; Col.R = tips.
  4. Wings = layered feather cards (primaries / secondaries / coverts) fanning from the wing chain.
  5. Cape = curved sheet with folds around the back (front edges behind the arms), inner side cape2,
     gold trim, collar + clasps; weighted to the cape chains.
  6. Accessories that Godot animates as nodes (halo) are separate objects parented to a bone.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import legend_base as lb  # noqa: E402
from mathutils import Vector  # noqa: E402

SLUG = "astral_winky"
COLORS = {
    "fur": "#6232b8", "fur2": "#2a1e68", "hair": "#a58cff", "hair2": "#5af2ff", "skin": "#f1e9ff",
    "pad": "#c9a8ff", "face": "#f1e9ff", "cape": "#202f7d", "cape2": "#131947", "wing": "#784dff",
    "wing2": "#5cf6ff", "membrane": "#2a1d52", "halo": "#5ef4ff", "gold": "#ffcf4a", "glow": "#5ef4ff",
    "crystal": "#7df6ff",
}
P = lb.params(stance="float", head_z=1.065, head_r=(0.292, 0.264, 0.272), face_rx=0.222, face_rz=0.186,
              ear_base=(0.17, 0.012, 1.245), ear_tip=(0.25, 0.035, 1.47))
HC = Vector((0.0, 0.0, P["head_z"]))
rng = random.Random(894)

TENTACLES = [
    # (name, control points of the left twin (mirrored for the right one), root radius)
    ("tent_1", [(0.1, 0.13, 0.78), (0.22, 0.2, 0.98), (0.36, 0.2, 1.16), (0.44, 0.18, 1.34), (0.38, 0.16, 1.45), (0.3, 0.16, 1.42)], 0.05),
    ("tent_3", [(0.12, 0.14, 0.56), (0.32, 0.18, 0.5), (0.52, 0.18, 0.5), (0.66, 0.16, 0.6), (0.68, 0.12, 0.74), (0.6, 0.1, 0.8)], 0.046),
]
WING = [(0.07, 0.16, 0.76), (0.27, 0.27, 1.0), (0.52, 0.33, 1.24), (0.84, 0.36, 1.42)]

def mirror(p):
    return (-p[0], p[1], p[2])


def catmull(points, n):
    pts = [Vector(p) for p in points]
    out = []
    segs = len(pts) - 1
    for i in range(n):
        u = i / (n - 1) * segs
        k = min(int(u), segs - 1)
        t = u - k
        p0 = pts[max(0, k - 1)]
        p1 = pts[k]
        p2 = pts[k + 1]
        p3 = pts[min(segs, k + 2)]
        t2, t3 = t * t, t * t * t
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return out


def tentacle_chains():
    extra = {}
    for name, pts, _r in TENTACLES:
        for side, f in (("l", lambda p: p), ("r", mirror)):
            ctrl = [f(p) for p in pts]
            curve = catmull(ctrl, 4)
            base = "%s%s" % (name, "" if side == "l" else "r")
            for k in range(3):
                bn = "%s_%d" % (base, k + 1)
                parent = "chest" if k == 0 else "%s_%d" % (base, k)
                extra[bn] = (tuple(curve[k]), tuple(curve[k + 1]), parent, True)
    # Higher, arching wing chain (overrides the base wing bones: same names, new positions).
    for side, f in (("l", lambda p: p), ("r", mirror)):
        for k in range(3):
            extra["wing_%s_%d" % (side, k + 1)] = (f(WING[k]), f(WING[k + 1]), "chest" if k == 0 else "wing_%s_%d" % (side, k), True)
    return extra


# ---------------------------------------------------------------------------------------------
def tip_mask(n_rings, segs):
    """Col.R grows towards the strand tip (ombre); vertices are emitted ring by ring."""
    def fn(co, i, n):
        ring = min(n_rings - 1, i // max(1, segs))
        t = ring / max(1, n_rings - 1)
        return (lb.smoothstep(0.35, 1.0, t), 0.0, 0.0)
    return fn


def strand(mb, ctrl, r0, slot, bones, n=9, flat=0.42, tip=0.004, power=4.0, segs=8, wave=0.0, phase=0.0):
    pts = catmull(ctrl, n)
    if wave:
        a = pts[0]
        b = pts[-1]
        axis = (b - a).normalized()
        side = axis.cross(Vector((0.0, 1.0, 0.0)))
        if side.length < 0.1:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        for i in range(1, n):
            t = i / (n - 1)
            pts[i] = pts[i] + side * (wave * math.sin(phase + t * math.pi * 2.2) * t)
    radii = [max(tip, r0 * (1.0 - (i / (n - 1)) ** 1.35)) for i in range(n)]
    up = (pts[0] - HC).normalized()
    v0 = mb.begin()
    lb.sweep(mb, pts, radii, slot, segs=segs, flat=flat, caps=(True, True), up=up)
    mb.end(v0, bones, mask=tip_mask(n, segs), power=power)


def build_hair(mats, col, rig):
    """Voluminous wavy mane (art: lavender -> cyan, wider than the shoulders)."""
    mb = lb.MeshBuilder("hair", mats)
    hz, (rx, ry, rz) = P["head_z"], P["head_r"]
    bm = mb.bm
    v0 = mb.begin()
    before = set(bm.faces)
    lb.ellipsoid(mb, (0.0, 0.02, hz + 0.02), (rx * 1.12, ry * 1.12, rz * 1.1), "hair", segs=24, rings=14)
    kill = []
    for f in bm.faces:
        if f in before:
            continue
        c = f.calc_center_median()
        if c.y < -ry * 0.3 and c.z < hz + rz * 0.56 and abs(c.x) < rx * 0.94:
            kill.append(f)
        elif c.z < hz - rz * 0.5 and c.y < ry * 0.35:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    mb.end(v0, "head")
    front = ["head", "hair_f_1", "hair_f_2"]
    # Bangs: broad locks over the forehead, swept to the legend's right, stopping above the eyes.
    for k in range(5):
        u = -1.0 + 2.0 * k / 4.0
        ang = u * 1.0
        root = Vector((math.sin(ang) * rx * 0.86, -math.cos(ang) * ry * 0.9, hz + rz * 0.86 - abs(u) * 0.04))
        low = hz + 0.085 - 0.08 * abs(u) ** 1.5 - (0.09 if k == 1 else 0.0)
        sweep_x = -0.045 * (1.0 - abs(u)) + u * 0.05
        ctrl = [root,
                root + Vector((sweep_x * 0.4, -0.07, (low - root.z) * 0.35)),
                Vector((root.x + sweep_x, -ry * 1.12 + abs(u) * 0.06, low))]
        strand(mb, ctrl, 0.08 - 0.014 * abs(u), "hair", front, n=7, flat=0.26, segs=8)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        chain = ["head", "hair_%s_1" % s, "hair_%s_2" % s, "hair_%s_3" % s]
        # Face-framing locks in front of the shoulders.
        for k in range(3):
            root = Vector((sign * rx * (0.82 + 0.06 * k), -ry * (0.42 - 0.15 * k), hz + 0.07 - 0.02 * k))
            drop = hz - (0.52 - 0.05 * k)
            ctrl = [root,
                    root + Vector((sign * 0.05, -0.04, -drop * 0.3)),
                    root + Vector((sign * 0.1, -0.02, -drop * 0.62)),
                    root + Vector((sign * 0.14, 0.0, -drop * 0.9)),
                    root + Vector((sign * 0.19, 0.02, -drop * 0.98))]
            strand(mb, ctrl, 0.072 - 0.008 * k, "hair", chain, n=8, flat=0.48, wave=0.06, phase=k * 1.9, segs=8)
        # Volume behind the ears, curling outwards.
        for k in range(3):
            root = Vector((sign * rx * 0.92, ry * (0.1 + 0.25 * k), hz + 0.06 - 0.04 * k))
            ctrl = [root,
                    root + Vector((sign * 0.08, 0.03, -0.18)),
                    root + Vector((sign * 0.16, 0.06, -0.38)),
                    root + Vector((sign * 0.24, 0.07, -0.55)),
                    root + Vector((sign * 0.3, 0.04, -0.6))]
            strand(mb, ctrl, 0.088 - 0.008 * k, "hair", chain + ["hair_b_2"], n=8, flat=0.5, wave=0.06, phase=k * 1.3 + 0.7, segs=8)
    # Back mane down to the waist, fanning out, tips curling outwards.
    back = ["head", "hair_b_1", "hair_b_2", "hair_b_3", "hair_b_4"]
    for k in range(11):
        u = -1.0 + 2.0 * k / 10.0
        ang = math.pi + u * 1.15
        root = Vector((math.sin(ang) * rx * 0.98, -math.cos(ang) * ry * 0.98, hz + 0.1 + 0.05 * math.cos(u * 1.4)))
        spread = u * 0.4
        length = 0.86 - abs(u) * 0.16 + rng.uniform(-0.04, 0.04)
        ctrl = [root,
                root + Vector((spread * 0.25, 0.1, -length * 0.22)),
                root + Vector((spread * 0.6, 0.15, -length * 0.55)),
                root + Vector((spread * 0.95, 0.14, -length * 0.88)),
                root + Vector((spread * 1.15 + u * 0.05, 0.1, -length))]
        strand(mb, ctrl, 0.1 - abs(u) * 0.015, "hair", back, n=9, flat=0.5, wave=0.065, phase=k * 0.9, segs=8)
    for k in range(5):
        ang = k * 2.0 * math.pi / 5.0 + 0.3
        root = HC + Vector((math.sin(ang) * 0.05, -math.cos(ang) * 0.05, rz * 1.06))
        ctrl = [root, root + Vector((math.sin(ang) * 0.07, -math.cos(ang) * 0.07, 0.035)),
                root + Vector((math.sin(ang) * 0.13, -math.cos(ang) * 0.13, 0.0))]
        strand(mb, ctrl, 0.03, "hair", "head", n=5, flat=0.4, segs=6)
    return mb.finish(col, rig)

# ---------------------------------------------------------------------------------------------
def feather(mb, root, direction, length, width, side_dir, r_mask, bones, curl=0.05):
    """Broad feather card with a rounded tip; Col.R ombre root -> tip, Col.G star specks."""
    d = direction.normalized()
    sd = side_dir.normalized()
    nrm = d.cross(sd).normalized()
    fr = [0.0, 0.3, 0.62, 0.86, 1.0]
    pts = [root + d * length * f + nrm * curl * math.sin(f * math.pi * 0.9) for f in fr]
    widths = [width * 0.5, width, width * 0.95, width * 0.62, width * 0.12]
    spark = [rng.random() < 0.3 for _ in range(len(fr))]

    def mask(co, i, n):
        row = min(len(fr) - 1, i // 6)
        t = fr[row]
        g = 1.0 if spark[row] and (i % 6) in (1, 4) else 0.0
        return (r_mask * lb.smoothstep(0.15, 0.95, t), g, 0.0)

    v0 = mb.begin()
    lb.card(mb, pts, widths, "wing", thick=0.009, side=sd, across=3, bend=0.22)
    mb.end(v0, bones, mask=mask, power=3.0)


def build_wings(mats, col, rig):
    """Arching feathered wings rising above the head: primaries fan out, secondaries hang down."""
    mb = lb.MeshBuilder("wings", mats)
    for sign, s in ((1.0, "l"), (-1.0, "r")):
        arm = catmull([(p[0] * sign, p[1], p[2]) for p in WING], 24)
        bones = ["chest", "wing_%s_1" % s, "wing_%s_2" % s, "wing_%s_3" % s]
        along = (arm[-1] - arm[0]).normalized()

        def at(t):
            return arm[min(len(arm) - 1, int(round(t * (len(arm) - 1))))]

        n_p = 11
        for k in range(n_p):
            f = k / (n_p - 1)
            a = math.radians(28.0 - 88.0 * f)
            d = Vector((math.cos(a) * sign, 0.1 + 0.05 * f, math.sin(a)))
            feather(mb, at(1.0 - 0.52 * f) + Vector((0.0, 0.02, 0.0)), d, 0.66 - 0.16 * f, 0.15, along, 1.0, bones)
        n_s = 9
        for k in range(n_s):
            f = k / (n_s - 1)
            a = math.radians(-72.0 - 26.0 * f)
            d = Vector((math.cos(a) * sign * 0.9, 0.1, math.sin(a)))
            feather(mb, at(0.46 - 0.42 * f) + Vector((0.0, 0.01, 0.0)), d, 0.46 - 0.1 * f, 0.13, along, 0.6, bones)
        for row in range(2):
            n_c = 10
            for k in range(n_c):
                f = k / (n_c - 1)
                a = math.radians(12.0 - 98.0 * f - row * 8.0)
                d = Vector((math.cos(a) * sign * 0.95, -0.02, math.sin(a)))
                feather(mb, at(0.98 - 0.9 * f) + Vector((0.0, -0.014 - 0.012 * row, 0.01)), d, 0.2 + 0.08 * row, 0.12, along,
                        0.12 + 0.22 * row, bones, curl=0.02)
        v0 = mb.begin()
        lb.sweep(mb, arm, [0.034 - 0.018 * i / (len(arm) - 1) for i in range(len(arm))], "wing", segs=8, caps=(True, True))
        mb.end(v0, bones, power=4.0)
    return mb.finish(col, rig)

# ---------------------------------------------------------------------------------------------
def build_cape(mats, col, rig):
    mb = lb.MeshBuilder("cape", mats)
    bm = mb.bm
    mi_out = mb.slot("cape")
    mi_in = mb.slot("cape2")
    mi_gold = mb.slot("gold")
    nu, nv = 21, 11
    th0, th1 = math.radians(-82.0), math.radians(82.0)
    z_top, z_bot = 0.8, 0.0
    outer, inner = [], []

    def pos(i, j, off):
        u = i / (nu - 1)
        v = j / (nv - 1)
        wrap = 1.0 + 0.24 * v ** 1.4
        th = (th0 + (th1 - th0) * u) * wrap
        z = z_top + (z_bot - z_top) * v
        r = 0.15 + 0.42 * v ** 0.9 + 0.035 * math.sin(th * 8.0 + 0.4) * v ** 1.1
        r += 0.03 * (1.0 - v) * math.cos(th) ** 2
        cy = 0.03 + 0.1 * v
        return Vector((math.sin(th) * (r + off), cy + math.cos(th) * (r + off), z))

    v0 = mb.begin()
    for j in range(nv):
        outer.append([bm.verts.new(pos(i, j, 0.006)) for i in range(nu)])
        inner.append([bm.verts.new(pos(i, j, -0.006)) for i in range(nu)])
    for j in range(nv - 1):
        for i in range(nu - 1):
            bm.faces.new((outer[j][i], outer[j + 1][i], outer[j + 1][i + 1], outer[j][i + 1])).material_index = mi_out
            bm.faces.new((inner[j][i], inner[j][i + 1], inner[j + 1][i + 1], inner[j + 1][i])).material_index = mi_in
    for j in range(nv - 1):
        for i in (0, nu - 1):
            q = (outer[j][i], inner[j][i], inner[j + 1][i], outer[j + 1][i])
            bm.faces.new(q if i == 0 else tuple(reversed(q))).material_index = mi_out
    for i in range(nu - 1):
        q = (outer[-1][i], outer[-1][i + 1], inner[-1][i + 1], inner[-1][i])
        bm.faces.new(q).material_index = mi_out
        q = (outer[0][i], inner[0][i], inner[0][i + 1], outer[0][i + 1])
        bm.faces.new(q).material_index = mi_out
    cape_bones = ["chest", "cape_l_1", "cape_l_2", "cape_l_3", "cape_c_1", "cape_c_2", "cape_c_3", "cape_r_1", "cape_r_2", "cape_r_3"]
    mb.end(v0, cape_bones, power=4.0)
    # Gold trim along the hem and both front edges.
    hem = [pos(i, nv - 1, 0.012) + Vector((0.0, 0.0, 0.012)) for i in range(nu)]
    v0 = mb.begin()
    lb.sweep(mb, hem, 0.011, "gold", segs=6, flat=0.55, caps=(True, True), up=(0.0, 0.0, 1.0))
    for i in (0, nu - 1):
        edge = [pos(i, j, 0.008) for j in range(2, nv)]
        lb.sweep(mb, edge, 0.0075, "gold", segs=6, flat=0.55, caps=(True, True))
    mb.end(v0, cape_bones, power=4.0)
    # Collar behind the neck + clasps.
    collar = []
    for i in range(15):
        th = math.radians(-112.0 + 224.0 * i / 14)
        collar.append(Vector((math.sin(th) * 0.15, 0.02 + math.cos(th) * 0.14, 0.82 + 0.05 * math.cos(th) ** 2)))
    v0 = mb.begin()
    lb.card(mb, collar, 0.1, "cape", thick=0.012, side=(0.0, 0.0, 1.0), across=3, bend=-0.15)
    lb.sweep(mb, [c + Vector((0.0, 0.0, 0.05)) for c in collar], 0.01, "gold", segs=6, caps=(True, True))
    for sign in (1.0, -1.0):
        c = Vector((sign * 0.12, -0.11, 0.79))
        lb.disc(mb, c, (sign * 0.3, -1.0, 0.2), 0.03, 0.03, "gold", segs=14, depth=0.008)
        lb.disc(mb, c + Vector((sign * 0.003, -0.012, 0.0)), (sign * 0.3, -1.0, 0.2), 0.013, 0.013, "crystal", segs=10, depth=0.006)
    mb.end(v0, ["chest", "neck"], power=4.0)
    return mb.finish(col, rig)


# ---------------------------------------------------------------------------------------------
def build_body(mats, col, rig):
    mb = lb.MeshBuilder("body", mats)

    def fur_mask(co, i, n):
        r = lb.smoothstep(0.16, 0.03, co.z) * 0.8 + lb.smoothstep(0.5, 0.42, co.z) * lb.smoothstep(0.32, 0.4, abs(co.x)) * 0.7
        g = 1.0 if (i * 2654435761) % 97 < 3 else 0.0
        return (r, g * 0.6, 0.0)

    lb.build_base_body(mb, P, fur_mask=fur_mask)
    # Triangle antenna (Tinky-Winky) on a short stick.
    crown = P["head_z"] + P["head_r"][2]
    v0 = mb.begin()
    lb.sweep(mb, [(0.0, 0.0, crown - 0.03), (0.0, 0.0, crown + 0.04), (0.0, 0.0, crown + 0.085)], [0.016, 0.014, 0.013], "fur", segs=8)
    mb.end(v0, ["ant_1"], power=4.0)
    tri = []
    corners = [(0.0, crown + 0.08), (-0.075, crown + 0.205), (0.075, crown + 0.205)]
    for k in range(3):
        a = corners[k]
        b = corners[(k + 1) % 3]
        for s in range(6):
            t = s / 6.0
            tri.append((a[0] + (b[0] - a[0]) * t, 0.0, a[1] + (b[1] - a[1]) * t))
    tri.append(tri[0])
    v0 = mb.begin()
    lb.sweep(mb, tri, 0.014, "fur", segs=8, caps=(False, False), up=(0.0, -1.0, 0.0))
    mb.end(v0, ["ant_2"], power=4.0)
    # Tentacles (4 chains).
    for name, pts, r0 in TENTACLES:
        for side, f in (("l", lambda p: p), ("r", mirror)):
            ctrl = [f(p) for p in pts]
            curve = catmull(ctrl, 14)
            base = "%s%s" % (name, "" if side == "l" else "r")
            radii = [max(0.007, r0 * 1.2 * (1.0 - (i / 13.0)) ** 0.85) for i in range(14)]

            def tmask(co, i, n):
                return (0.0, 1.0 if (i % 37) == 0 else 0.0, 0.0)

            v0 = mb.begin()
            lb.sweep(mb, curve, radii, "membrane", segs=8, caps=(True, True))
            mb.end(v0, ["chest", base + "_1", base + "_2", base + "_3"], mask=tmask, power=4.0)
    return mb.finish(col, rig)


def build_halo(mats, col, rig):
    mb = lb.MeshBuilder("halo", mats)
    crown = P["head_z"] + P["head_r"][2]
    ring = []
    for k in range(33):
        a = 2.0 * math.pi * k / 32
        ring.append((math.cos(a) * 0.17, math.sin(a) * 0.17 * 0.98, crown + 0.2))
    v0 = mb.begin()
    lb.sweep(mb, ring, 0.011, "halo", segs=6, caps=(False, False), up=(0.0, 0.0, 1.0))
    for k in range(6):
        a = 2.0 * math.pi * (k + 0.3) / 6.0
        c = Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, crown + 0.2 + (0.012 if k % 2 else -0.01)))
        tangent = Vector((-math.sin(a), math.cos(a), 0.0))
        lb.card(mb, [c - tangent * 0.03, c + tangent * 0.03], 0.016, "halo", thick=0.006, side=(0.0, 0.0, 1.0), across=2)
    mb.end(v0, "head")
    obj = mb.finish(col, rig)
    # Godot animates the halo as a node: keep it a separate object bound to the head bone (no skinning).
    obj.modifiers.clear()
    for g in list(obj.vertex_groups):
        obj.vertex_groups.remove(g)
    mw = obj.matrix_world.copy()
    obj.parent = rig
    obj.parent_type = "BONE"
    obj.parent_bone = "head"
    bpy.context.view_layer.update()
    obj.matrix_world = mw
    return obj


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    here = os.path.dirname(os.path.abspath(__file__))
    out = argv[0] if argv else os.path.join(here, "..", "..", "..", "assets", "models", "legends", SLUG + ".glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None
    col = lb.new_scene()
    rig = lb.build_rig(P, col, extra_bones=tentacle_chains())
    mats = lb.make_materials(COLORS)
    build_body(mats, col, rig)
    build_hair(mats, col, rig)
    build_wings(mats, col, rig)
    build_cape(mats, col, rig)
    build_halo(mats, col, rig)
    lb.build_face(P, mats, col, rig)
    lb.build_screen(P, mats, col, rig)
    lb.author_clips(rig, P)
    print("LEGEND %s tris: %d bones: %d" % (SLUG, lb.tri_count(col), len(rig.data.bones)))
    if renders:
        lb.render_previews("legend_" + SLUG, renders, col, rig, P,
                           art=os.path.join(here, "..", "..", "..", "assets", "art", SLUG + ".jpg"))
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
